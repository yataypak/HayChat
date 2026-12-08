import 'dart:async';

import 'package:flutter/foundation.dart';

import 'jami_bridge.dart';

/// Owns the active embedded-Jami session for HayChat.
///
/// This is deliberately independent from Matrix widgets: existing screens can
/// migrate to this session incrementally without deleting the Matrix fallback.
class JamiSession extends ChangeNotifier {
  JamiSession();

  JamiRuntimeStatus? _runtime;
  List<JamiAccount> _accounts = const [];
  List<JamiConversation> _conversations = const [];
  List<JamiContact> _contacts = const [];
  final Map<String, List<JamiMessage>> _messages = {};
  String? _activeAccountId;
  String? _activeConversationUri;
  StreamSubscription<JamiIncomingMessage>? _incomingSubscription;
  bool _loading = false;
  Object? _lastError;
  bool _disposed = false;
  int _refreshGeneration = 0;
  int _messageLoadGeneration = 0;

  JamiRuntimeStatus? get runtime => _runtime;
  List<JamiAccount> get accounts => List.unmodifiable(_accounts);
  List<JamiConversation> get conversations => List.unmodifiable(_conversations);
  List<JamiContact> get contacts => List.unmodifiable(_contacts);
  String? get activeAccountId => _activeAccountId;
  String? get activeConversationUri => _activeConversationUri;
  bool get isLoading => _loading;
  Object? get lastError => _lastError;

  List<JamiMessage> messagesFor(String conversationUri) =>
      List.unmodifiable(_messages[conversationUri] ?? const <JamiMessage>[]);

  JamiAccount? get activeAccount {
    for (final account in _accounts) {
      if (account.id == _activeAccountId) return account;
    }
    return null;
  }

  Future<void> start() async {
    await _incomingSubscription?.cancel();
    _incomingSubscription = JamiBridge.incomingMessages.listen(
      _onIncomingMessage,
      onError: (Object error) {
        _lastError = error;
        _notifyIfAlive();
      },
    );
    await refresh();
  }

  Future<void> refresh() async {
    final generation = ++_refreshGeneration;
    _loading = true;
    _lastError = null;
    _notifyIfAlive();
    try {
      final runtime = await JamiBridge.runtimeStatus();
      final accounts = await JamiBridge.listAccounts();
      if (generation != _refreshGeneration || _disposed) return;

      _runtime = runtime;
      _accounts = accounts;
      if (!_accounts.any((a) => a.id == _activeAccountId && a.enabled)) {
        final enabledAccounts = _accounts.where((a) => a.enabled).toList();
        _activeAccountId = enabledAccounts.isEmpty ? null : enabledAccounts.first.id;
      }
      await _refreshAccountData(generation);
    } catch (error) {
      if (generation == _refreshGeneration && !_disposed) {
        _lastError = error;
      }
    } finally {
      if (generation == _refreshGeneration && !_disposed) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> _refreshAccountData(int generation) async {
    final accountId = _activeAccountId;
    if (accountId == null) {
      _conversations = const [];
      _contacts = const [];
      return;
    }
    final results = await Future.wait([
      JamiBridge.listConversations(accountId: accountId),
      JamiBridge.listContacts(accountId: accountId),
    ]);
    if (generation != _refreshGeneration || _disposed ||
        accountId != _activeAccountId) {
      return;
    }
    _conversations = results[0] as List<JamiConversation>;
    _contacts = results[1] as List<JamiContact>;
  }

  Future<void> selectAccount(String accountId) async {
    if (!_accounts.any((account) => account.id == accountId && account.enabled)) {
      throw ArgumentError.value(accountId, 'accountId', 'Enabled Jami account not found');
    }
    _activeAccountId = accountId;
    _activeConversationUri = null;
    _messages.clear();
    _messageLoadGeneration++;
    final generation = ++_refreshGeneration;
    _loading = true;
    _notifyIfAlive();
    try {
      await _refreshAccountData(generation);
    } catch (error) {
      _lastError = error;
    } finally {
      if (generation == _refreshGeneration && !_disposed) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<JamiConversation> openDirectConversation(String peerUri) async {
    final accountId = _requireAccount();
    final conversation = await JamiBridge.openConversation(
      accountId: accountId,
      peerUri: peerUri,
    );
    _activeConversationUri = conversation.uri;
    await refreshConversations();
    await loadMessages(conversation.uri);
    _notifyIfAlive();
    return conversation;
  }

  Future<void> refreshConversations() async {
    final accountId = _requireAccount();
    _conversations = await JamiBridge.listConversations(accountId: accountId);
    _notifyIfAlive();
  }

  Future<void> loadMessages(String conversationUri) async {
    final accountId = _requireAccount();
    final generation = ++_messageLoadGeneration;
    final messages = await JamiBridge.listMessages(
      accountId: accountId,
      conversationUri: conversationUri,
    );
    // Account switches and newer conversation selections invalidate this
    // response. Without this guard, a slow request can restore messages from
    // the previous account or reopen a conversation the user already left.
    if (_disposed ||
        generation != _messageLoadGeneration ||
        accountId != _activeAccountId) {
      return;
    }
    _messages[conversationUri] = messages;
    _activeConversationUri = conversationUri;
    _notifyIfAlive();
  }

  Future<void> sendText(String conversationUri, String text) async {
    final body = text.trim();
    if (body.isEmpty) return;
    final accountId = _requireAccount();
    await JamiBridge.sendMessage(
      accountId: accountId,
      conversationUri: conversationUri,
      text: body,
    );
    await loadMessages(conversationUri);
    await refreshConversations();
  }

  Future<void> addContact(String uri) async {
    await JamiBridge.addContact(accountId: _requireAccount(), uri: uri);
    _contacts = await JamiBridge.listContacts(accountId: _activeAccountId!);
    _notifyIfAlive();
  }

  Future<JamiConversation> createGroup({
    required List<String> memberUris,
    required String title,
    String description = '',
  }) async {
    final members = memberUris.map((uri) => uri.trim()).where((uri) => uri.isNotEmpty).toSet().toList();
    if (members.isEmpty) {
      throw ArgumentError('At least one channel member is required');
    }
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      throw ArgumentError('Channel name is required');
    }
    final conversation = await JamiBridge.createGroup(
      accountId: _requireAccount(),
      memberUris: members,
      title: cleanTitle,
      description: description.trim(),
    );
    await refreshConversations();
    await loadMessages(conversation.uri);
    return conversation;
  }

  Future<void> updateChannelProfile({
    required String conversationUri,
    required String title,
    String description = '',
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      throw ArgumentError('Channel name is required');
    }
    final accountId = _requireAccount();
    _requireChannel(conversationUri);
    await JamiBridge.updateGroupProfile(
      accountId: accountId,
      conversationUri: conversationUri,
      title: cleanTitle,
      description: description.trim(),
    );
    await refreshConversations();
  }

  Future<void> addChannelMembers({
    required String conversationUri,
    required List<String> memberUris,
  }) async {
    final members = memberUris
        .map((uri) => uri.trim())
        .where((uri) => uri.isNotEmpty)
        .toSet()
        .toList(growable: false);
    if (members.isEmpty) {
      throw ArgumentError('At least one channel member is required');
    }
    final accountId = _requireAccount();
    _requireChannel(conversationUri);
    await JamiBridge.addGroupMembers(
      accountId: accountId,
      conversationUri: conversationUri,
      memberUris: members,
    );
    await refreshConversations();
  }

  void _onIncomingMessage(JamiIncomingMessage event) {
    if (event.accountId != _activeAccountId) return;
    // Refresh the selected conversation's authoritative history. The event
    // itself remains available to consumers through the bridge stream.
    if (event.conversationUri == _activeConversationUri) {
      unawaited(loadMessages(event.conversationUri));
    }
    unawaited(refreshConversations());
  }

  void _requireChannel(String conversationUri) {
    final exists = _conversations.any(
      (conversation) =>
          conversation.uri == conversationUri &&
          conversation.accountId == _activeAccountId &&
          conversation.isGroup,
    );
    if (!exists) {
      throw ArgumentError.value(
        conversationUri,
        'conversationUri',
        'An active Jami channel is required',
      );
    }
  }

  String _requireAccount() {
    final id = _activeAccountId;
    if (id == null) {
      throw StateError('HayChat has no active Jami account');
    }
    return id;
  }

  void _notifyIfAlive() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _refreshGeneration++;
    _messageLoadGeneration++;
    _incomingSubscription?.cancel();
    super.dispose();
  }
}
