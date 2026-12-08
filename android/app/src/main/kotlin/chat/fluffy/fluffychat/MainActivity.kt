package chat.fluffy.fluffychat

import android.content.Context
import android.os.Bundle
import chat.fluffy.fluffychat.HayChatApplication
import cx.ring.application.JamiApplication
import io.flutter.embedding.android.FlutterFragment
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor.DartEntrypoint
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import io.reactivex.rxjava3.disposables.CompositeDisposable
import net.jami.model.Uri as JamiUri

class MainActivity : FlutterFragmentActivity() {
    override fun attachBaseContext(base: Context) {
        super.attachBaseContext(base)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Start the embedded Jami daemon inside the HayChat process.
        JamiApplication.instance?.startDaemon(this)
    }

    override fun provideFlutterEngine(context: Context): FlutterEngine? =
        provideEngine(applicationContext)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "chat.haychat/jami/events")
            .setStreamHandler(object : EventChannel.StreamHandler {
                private var subscriptions: CompositeDisposable? = null

                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    val app = JamiApplication.instance ?: return
                    val bag = CompositeDisposable()
                    subscriptions = bag

                    bag.add(app.mAccountService.incomingSwarmMessages.subscribe({ message ->
                        val payload = mapOf(
                            "accountId" to (message.account ?: ""),
                            "conversationUri" to (message.conversation?.participant ?: ""),
                            "id" to (message.messageId ?: message.daemonId?.toString().orEmpty()),
                            "author" to (message.author ?: ""),
                            "text" to (message.body ?: ""),
                            "timestamp" to message.timestamp,
                            "incoming" to message.isIncoming,
                            "group" to runCatching {
                                val account = app.mAccountService.getAccount(message.account ?: "")
                                val participant = message.conversation?.participant.orEmpty()
                                val conversation = account?.getConversations()?.firstOrNull {
                                    it.uri.rawRingId == participant || it.uri.uri == participant
                                }
                                conversation?.mode?.blockingFirst()?.name?.let { it != "OneToOne" } ?: false
                            }.getOrDefault(false)
                        )
                        runOnUiThread { events.success(payload) }
                    }, { error ->
                        runOnUiThread { events.error("JAMI_INCOMING_GROUP_MESSAGE", error.message, null) }
                    }))
                }

                override fun onCancel(arguments: Any?) {
                    subscriptions?.dispose()
                    subscriptions = null
                }
            })

        // Flutter calls the Jami runtime embedded in this same HayChat process.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "chat.haychat/jami")
            .setMethodCallHandler { call, result ->
                val app = JamiApplication.instance
                if (app == null) {
                    result.error("JAMI_NOT_READY", "Jami application is not initialized", null)
                    return@setMethodCallHandler
                }
                Thread {
                    try {
                        val value: Any? = when (call.method) {
                            "runtime.status" -> mapOf(
                                "ready" to app.isRuntimeReady,
                                "daemonRunning" to app.daemon.isStarted
                            )
                            "accounts.create" -> {
                                val alias = call.argument<String>("alias")?.trim().orEmpty()
                                val username = call.argument<String>("username")?.trim().orEmpty()
                                val password = call.argument<String>("password").orEmpty()
                                require(alias.isNotBlank()) { "Display name is required" }
                                require(username.isBlank() || password.isNotBlank()) {
                                    "A password is required when registering a Jami username"
                                }

                                val accountDetails = app.mAccountService
                                    .getAccountTemplate(net.jami.model.AccountConfig.ACCOUNT_TYPE_JAMI)
                                    .map { details ->
                                        details[net.jami.model.ConfigKey.ACCOUNT_ALIAS.key] = alias
                                        if (username.isNotBlank()) {
                                            details[net.jami.model.ConfigKey.ACCOUNT_REGISTERED_NAME.key] = username
                                        }
                                        if (password.isNotEmpty()) {
                                            details[net.jami.model.ConfigKey.ARCHIVE_PASSWORD.key] = password
                                        }
                                        details
                                    }
                                    .blockingGet()

                                val account = app.mAccountService.addAccount(accountDetails)
                                    .filter { it.registrationState != net.jami.model.AccountConfig.RegistrationState.INITIALIZING }
                                    .firstOrError()
                                    .blockingGet()

                                if (username.isNotBlank()) {
                                    app.mAccountService.registerName(
                                        account,
                                        username,
                                        net.jami.services.AccountService.ACCOUNT_SCHEME_PASSWORD,
                                        password
                                    )
                                }
                                mapOf(
                                    "id" to account.accountId,
                                    "alias" to (account.alias ?: alias),
                                    "username" to (account.username ?: username),
                                    "isJami" to account.isJami,
                                    "isSip" to account.isSip,
                                    "enabled" to account.isEnabled
                                )
                            }
                            "accounts.list" -> app.mAccountService.observableAccountList
                                .firstOrError().blockingGet().map { account ->
                                    mapOf(
                                        "id" to account.accountId,
                                        "alias" to (account.alias ?: ""),
                                        "username" to (account.username ?: ""),
                                        "isJami" to account.isJami,
                                        "isSip" to account.isSip,
                                        "enabled" to account.isEnabled
                                    )
                                }
                            "conversations.open" -> {
                                val accountId = call.argument<String>("accountId")
                                    ?: throw IllegalArgumentException("accountId is required")
                                val peerUri = call.argument<String>("peerUri")
                                    ?: throw IllegalArgumentException("peerUri is required")
                                val peer = JamiUri.fromString(peerUri)
                                val conversation = app.mAccountService
                                    .startConversation(accountId, listOf(peer))
                                    .blockingGet()
                                mapOf(
                                    "uri" to conversation.uri.uri,
                                    "accountId" to conversation.accountId,
                                    "isGroup" to conversation.isSwarmGroup(),
                                    "title" to (conversation.profile.blockingFirst().displayName ?: ""),
                                    "description" to (conversation.profile.blockingFirst().description ?: ""),
                                    "mode" to conversation.mode.blockingFirst().name,
                                    "lastMessage" to (conversation.lastEvent?.body ?: ""),
                                    "lastMessageAt" to (conversation.lastEvent?.timestamp ?: 0L)
                                )
                            }
                            "conversations.list" -> {
                                val accountId = call.argument<String>("accountId")
                                    ?: throw IllegalArgumentException("accountId is required")
                                val account = app.mAccountService.getAccount(accountId)
                                    ?: throw IllegalArgumentException("Jami account not found")
                                account.getConversations().map { conversation ->
                                    mapOf(
                                        "uri" to conversation.uri.uri,
                                        "accountId" to conversation.accountId,
                                        "isGroup" to conversation.isSwarmGroup(),
                                        "title" to (conversation.profile.blockingFirst().displayName ?: ""),
                                        "description" to (conversation.profile.blockingFirst().description ?: ""),
                                        "mode" to conversation.mode.blockingFirst().name,
                                        "lastMessage" to (conversation.lastEvent?.body ?: ""),
                                        "lastMessageAt" to (conversation.lastEvent?.timestamp ?: 0L)
                                    )
                                }
                            }
                            "messages.send" -> {
                                val accountId = call.argument<String>("accountId")
                                    ?: throw IllegalArgumentException("accountId is required")
                                val conversationUri = call.argument<String>("conversationUri")
                                    ?: throw IllegalArgumentException("conversationUri is required")
                                val message = call.argument<String>("text")
                                    ?: throw IllegalArgumentException("text is required")
                                require(message.isNotBlank()) { "Message cannot be empty" }
                                val uri = JamiUri.fromString(conversationUri)
                                val conversation = app.mConversationFacade.getConversation(accountId, uri)
                                    ?: throw IllegalArgumentException("Conversation not found")
                                app.mConversationFacade.sendTextMessage(conversation, uri, message).blockingAwait()
                                true
                            }
                            "messages.list" -> {
                                val accountId = call.argument<String>("accountId")
                                    ?: throw IllegalArgumentException("accountId is required")
                                val conversationUri = call.argument<String>("conversationUri")
                                    ?: throw IllegalArgumentException("conversationUri is required")
                                val uri = JamiUri.fromString(conversationUri)
                                val conversation = app.mConversationFacade.getConversation(accountId, uri)
                                    ?: throw IllegalArgumentException("Conversation not found")
                                app.mConversationFacade.loadConversationHistory(conversation).blockingGet()
                                conversation.readMessages().map { message ->
                                    mapOf(
                                        "id" to (message.messageId ?: message.daemonId?.toString().orEmpty()),
                                        "author" to (message.author ?: ""),
                                        "text" to (message.body ?: ""),
                                        "timestamp" to message.timestamp,
                                        "incoming" to message.isIncoming
                                    )
                                }
                            }
                            "groups.create" -> {
                                val accountId = call.argument<String>("accountId")
                                    ?: throw IllegalArgumentException("accountId is required")
                                val members = call.argument<List<String>>("members") ?: emptyList()
                                val title = call.argument<String>("title")?.trim().orEmpty()
                                val description = call.argument<String>("description")?.trim().orEmpty()
                                require(members.isNotEmpty()) { "At least one member is required" }
                                require(title.isNotBlank()) { "Channel name is required" }
                                val conversation = app.mAccountService.startConversation(accountId, members).blockingGet()
                                app.mAccountService.updateConversationInfo(
                                    accountId,
                                    conversation.uri.rawRingId,
                                    mapOf("title" to title, "description" to description)
                                ).blockingAwait()
                                val profile = conversation.profile.blockingFirst()
                                mapOf(
                                    "uri" to conversation.uri.uri,
                                    "accountId" to conversation.accountId,
                                    "isGroup" to conversation.isSwarmGroup(),
                                    "title" to (profile.displayName ?: title),
                                    "description" to (profile.description ?: description)
                                )
                            }
                            "groups.updateProfile" -> {
                                val accountId = call.argument<String>("accountId")
                                    ?: throw IllegalArgumentException("accountId is required")
                                val conversationUri = call.argument<String>("conversationUri")
                                    ?: throw IllegalArgumentException("conversationUri is required")
                                val title = call.argument<String>("title")?.trim().orEmpty()
                                val description = call.argument<String>("description")?.trim().orEmpty()
                                require(title.isNotBlank()) { "Channel name is required" }
                                val conversationId = JamiUri.fromString(conversationUri).rawRingId
                                app.mAccountService.updateConversationInfo(
                                    accountId,
                                    conversationId,
                                    mapOf("title" to title, "description" to description)
                                ).blockingAwait()
                                true
                            }
                            "groups.addMembers" -> {
                                val accountId = call.argument<String>("accountId")
                                    ?: throw IllegalArgumentException("accountId is required")
                                val conversationUri = call.argument<String>("conversationUri")
                                    ?: throw IllegalArgumentException("conversationUri is required")
                                val members = call.argument<List<String>>("members") ?: emptyList()
                                require(members.isNotEmpty()) { "At least one member is required" }
                                val conversationId = JamiUri.fromString(conversationUri).rawRingId
                                val uris = members.map { JamiUri.fromString(it) }
                                app.mAccountService.addConversationMembers(accountId, conversationId, uris).blockingAwait()
                                true
                            }
                            "contacts.list" -> {
                                val accountId = call.argument<String>("accountId")
                                    ?: throw IllegalArgumentException("accountId is required")
                                val account = app.mAccountService.getAccount(accountId)
                                    ?: throw IllegalArgumentException("Jami account not found")
                                account.contacts.values
                                    .filterNot { it.isBlocked || it.isUser }
                                    .map { contact ->
                                        mapOf(
                                            "uri" to contact.uri.uri,
                                            "ringId" to contact.uri.rawRingId,
                                            "username" to runCatching {
                                                contact.username?.blockingGet().orEmpty()
                                            }.getOrDefault(""),
                                            "status" to contact.status.name,
                                            "isBlocked" to contact.isBlocked
                                        )
                                    }
                            }
                            "contacts.add" -> {
                                val accountId = call.argument<String>("accountId")
                                    ?: throw IllegalArgumentException("accountId is required")
                                val contactUri = call.argument<String>("uri")
                                    ?: throw IllegalArgumentException("uri is required")
                                app.mAccountService.addContact(accountId, contactUri)
                                true
                            }
                            else -> throw NotImplementedError("Unknown Jami method: " + call.method)
                        }
                        runOnUiThread { result.success(value) }
                    } catch (error: Throwable) {
                        runOnUiThread {
                            result.error("JAMI_OPERATION_FAILED", error.message ?: error.javaClass.simpleName, null)
                        }
                    }
                }.start()
            }
    }

    override fun createFlutterFragment(): FlutterFragment =
        super.createFlutterFragment().apply {
            arguments?.putBoolean("destroy_engine_with_fragment", false)
        }

    companion object {
        var engine: FlutterEngine? = null
        fun provideEngine(context: Context): FlutterEngine {
            val eng = engine ?: FlutterEngine(context, emptyArray(), true, false)
            engine = eng
            return eng
        }

        fun provideRunningEngine(context: Context): FlutterEngine {
            var eng = engine
            if (eng == null) {
                eng = provideEngine(context)
                eng.getLocalizationPlugin().sendLocalesToFlutter(context.resources.configuration)
                eng.dartExecutor.executeDartEntrypoint(DartEntrypoint.createDefault())
            }
            return eng
        }
    }
}
