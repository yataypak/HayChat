package chat.fluffy.fluffychat

import android.app.Activity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.reactivex.rxjava3.schedulers.Schedulers
import net.jami.model.Account
import net.jami.model.Conversation
import net.jami.model.Uri
import cx.ring.application.JamiApplication

class JamiFlutterBridge(private val activity: Activity) {
    companion object {
        private const val CHANNEL = "haychat/jami"
    }

    fun register(engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result -> handle(call, result) }
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        val app = JamiApplication.instance
        if (app == null) {
            replyError(result, "JAMI_NOT_READY", "Jami runtime is not initialized")
            return
        }
        try {
            when (call.method) {
                "runtime.status" -> {
                    val daemonStarted = runCatching { app.daemon.isStarted }.getOrDefault(false)
                    replySuccess(result, mapOf(
                        "available" to true,
                        "runtimeReady" to app.isRuntimeReady,
                        "daemonStarted" to daemonStarted
                    ))
                }
                "accounts.list" -> app.mAccountService.observableAccountList
                    .firstOrError()
                    .subscribeOn(Schedulers.io())
                    .subscribe(
                        { accounts -> replySuccess(result, accounts.map(::accountMap)) },
                        { error -> replyFailure(result, error) }
                    )
                "accounts.template" -> {
                    val type = call.argument<String>("type") ?: "RING"
                    app.mAccountService.getAccountTemplate(type)
                        .subscribeOn(Schedulers.io())
                        .subscribe(
                            { template -> replySuccess(result, template.toMap()) },
                            { error -> replyFailure(result, error) }
                        )
                }
                "accounts.create" -> {
                    val config = call.argument<Map<String, String>>("config")?.toMutableMap()
                        ?: throw IllegalArgumentException("Missing account configuration")
                    config.putIfAbsent("Account.type", "RING")
                    app.mAccountService.addAccount(config)
                        .firstOrError()
                        .subscribeOn(Schedulers.io())
                        .subscribe(
                            { account -> replySuccess(result, accountMap(account)) },
                            { error -> replyFailure(result, error) }
                        )
                }
                "accounts.delete" -> {
                    val accountId = requiredArgument<String>(call, "accountId")
                    app.mAccountService.removeAccount(accountId)
                    replySuccess(result, true)
                }
                "conversations.list" -> {
                    val accountId = requiredArgument<String>(call, "accountId")
                    io.reactivex.rxjava3.core.Single.fromCallable {
                        val account = app.mAccountService.getAccount(accountId)
                            ?: throw IllegalArgumentException("Jami account not found")
                        account.loaded.blockingAwait()
                        account.getConversations().map(::conversationMap)
                    }.subscribeOn(Schedulers.io()).subscribe(
                        { conversations -> replySuccess(result, conversations) },
                        { error -> replyFailure(result, error) }
                    )
                }
                "conversations.create" -> {
                    val accountId = requiredArgument<String>(call, "accountId")
                    val members = call.argument<List<String>>("members") ?: emptyList()
                    app.mAccountService.startConversation(accountId, members)
                        .subscribeOn(Schedulers.io())
                        .subscribe(
                            { conversation -> replySuccess(result, conversationMap(conversation)) },
                            { error -> replyFailure(result, error) }
                        )
                }
                "messages.history" -> {
                    val accountId = requiredArgument<String>(call, "accountId")
                    val conversationUri = requiredArgument<String>(call, "conversationUri")
                    io.reactivex.rxjava3.core.Single.fromCallable {
                        val account = app.mAccountService.getAccount(accountId)
                            ?: throw IllegalArgumentException("Jami account not found")
                        account.loaded.blockingAwait()
                        val conversation = account.getByUri(Uri.fromString(conversationUri))
                            ?: throw IllegalArgumentException("Jami conversation not found")
                        conversation.sortedHistory.blockingGet().map { message ->
                            mapOf(
                                "id" to (message.messageId ?: message.id.toString()),
                                "author" to (message.author ?: ""),
                                "body" to (message.body ?: ""),
                                "timestamp" to message.timestamp,
                                "type" to message.type.name,
                                "incoming" to message.isIncoming
                            )
                        }
                    }.subscribeOn(Schedulers.io()).subscribe(
                        { messages -> replySuccess(result, messages) },
                        { error -> replyFailure(result, error) }
                    )
                }
                "messages.sendText" -> {
                    val accountId = requiredArgument<String>(call, "accountId")
                    val conversationUri = requiredArgument<String>(call, "conversationUri")
                    val body = requiredArgument<String>(call, "body")
                    io.reactivex.rxjava3.core.Completable.fromAction {
                        val account = app.mAccountService.getAccount(accountId)
                            ?: throw IllegalArgumentException("Jami account not found")
                        account.loaded.blockingAwait()
                        val conversation = account.getByUri(Uri.fromString(conversationUri))
                            ?: throw IllegalArgumentException("Jami conversation not found")
                        app.mConversationFacade.sendTextMessage(conversation, conversation.uri, body)
                            .blockingAwait()
                    }.subscribeOn(Schedulers.io()).subscribe(
                        { replySuccess(result, true) },
                        { error -> replyFailure(result, error) }
                    )
                }
                else -> result.notImplemented()
            }
        } catch (error: Throwable) {
            replyFailure(result, error)
        }
    }

    private fun accountMap(account: Account) = mapOf(
        "accountId" to account.accountId,
        "alias" to (account.alias ?: ""),
        "username" to (account.username ?: ""),
        "uri" to (account.uri ?: ""),
        "isJami" to account.isJami,
        "isSip" to account.isSip
    )

    private fun conversationMap(conversation: Conversation) = mapOf(
        "accountId" to conversation.accountId,
        "uri" to conversation.uri.uri,
        "isSwarm" to conversation.isSwarm,
        "isGroup" to conversation.isGroup(),
        "mode" to conversation.mode.blockingFirst().name,
        "participants" to conversation.contacts.map { it.uri.uri }
    )

    private inline fun <reified T> requiredArgument(call: MethodCall, key: String): T =
        call.argument<T>(key) ?: throw IllegalArgumentException("Missing argument: $key")

    private fun replySuccess(result: MethodChannel.Result, value: Any?) {
        activity.runOnUiThread { result.success(value) }
    }

    private fun replyError(result: MethodChannel.Result, code: String, message: String) {
        activity.runOnUiThread { result.error(code, message, null) }
    }

    private fun replyFailure(result: MethodChannel.Result, error: Throwable) {
        replyError(result, "JAMI_OPERATION_FAILED", error.message ?: error.javaClass.simpleName)
    }
}
