import 'dart:async';
import 'dart:convert';
import 'dart:math';

import '../../../core/storage/encrypted_local_vault.dart';
import '../../backup/data/backup_document.dart';
import '../domain/chat_message.dart';
import '../domain/chat_repository.dart';
import '../domain/conversation.dart';

/// Encrypted on-device chat repository.
///
/// Messages remain local and pending until a real peer transport is connected.
/// This repository never marks a message delivered merely because it was saved.
class EncryptedChatRepository implements ChatRepository {
  EncryptedChatRepository({EncryptedLocalVault? vault})
      : _vault = vault ?? EncryptedLocalVault();

  static const _recordName = 'chat-data';
  final EncryptedLocalVault _vault;
  final _conversationChanges =
      StreamController<List<Conversation>>.broadcast();
  final _messageChanges =
      <String, StreamController<List<ChatMessage>>>{};

  final Map<String, Conversation> _conversations = {};
  final Map<String, List<ChatMessage>> _messages = {};
  Future<void>? _loadFuture;
  bool _disposed = false;

  Future<void> _ensureLoaded() => _loadFuture ??= _load();

  Future<void> _load() async {
    final bytes = await _vault.read(_recordName);
    if (bytes == null) return;
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map<String, dynamic> ||
        decoded['format'] != 'haychat-local-chat-store' ||
        decoded['version'] != 1 ||
        decoded['conversations'] is! List ||
        decoded['messages'] is! List) {
      throw const FormatException('Unsupported encrypted chat store');
    }
    for (final raw in decoded['conversations'] as List) {
      final conversation =
          Conversation.fromJson(Map<String, Object?>.from(raw as Map));
      _conversations[conversation.id] = conversation;
    }
    for (final raw in decoded['messages'] as List) {
      final message = ChatMessage.fromJson(
        Map<String, Object?>.from(raw as Map),
      );
      _messages.putIfAbsent(message.conversationId, () => []).add(message);
    }
    for (final list in _messages.values) {
      list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    }
  }

  Future<void> _persist() async {
    final payload = jsonEncode({
      'format': 'haychat-local-chat-store',
      'version': 1,
      'conversations': _conversations.values.map((item) => item.toJson()).toList(),
      'messages': _messages.values
          .expand((items) => items)
          .map((item) => item.toJson())
          .toList(),
    });
    await _vault.write(_recordName, utf8.encode(payload));
  }

  List<Conversation> _sortedConversations() {
    final result = _conversations.values.toList()
      ..sort((a, b) {
        if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
        return b.updatedAt.compareTo(a.updatedAt);
      });
    return List.unmodifiable(result);
  }

  void _publish() {
    if (!_disposed) _conversationChanges.add(_sortedConversations());
  }

  @override
  Stream<List<Conversation>> watchConversations() async* {
    await _ensureLoaded();
    yield _sortedConversations();
    yield* _conversationChanges.stream;
  }

  @override
  Stream<List<ChatMessage>> watchMessages(String conversationId) async* {
    await _ensureLoaded();
    yield await getMessages(conversationId);
    final controller = _messageChanges.putIfAbsent(
      conversationId,
      () => StreamController<List<ChatMessage>>.broadcast(),
    );
    yield* controller.stream;
  }

  @override
  Future<List<Conversation>> getConversations() async {
    await _ensureLoaded();
    return _sortedConversations();
  }

  @override
  Future<List<ChatMessage>> getMessages(
    String conversationId, {
    int limit = 50,
    String? beforeMessageId,
  }) async {
    await _ensureLoaded();
    final items = _messages[conversationId] ?? const <ChatMessage>[];
    final end = beforeMessageId == null
        ? items.length
        : items.indexWhere((item) => item.id == beforeMessageId);
    final safeEnd = end < 0 ? items.length : end;
    final start = (safeEnd - limit).clamp(0, safeEnd).toInt();
    return List.unmodifiable(items.sublist(start, safeEnd));
  }

  @override
  Future<ChatMessage> sendText({
    required String conversationId,
    required String text,
    String? replyToMessageId,
  }) async {
    await _ensureLoaded();
    final normalized = text.trim();
    if (normalized.isEmpty) {
      throw ArgumentError.value(text, 'text', 'Message cannot be empty');
    }
    final conversation = _conversations[conversationId];
    if (conversation == null) throw StateError('Conversation not found');
    final now = DateTime.now().toUtc();
    final random = Random.secure();
    final id = 'local-${now.microsecondsSinceEpoch}-${random.nextInt(1 << 32)}';
    final message = ChatMessage(
      id: id,
      conversationId: conversationId,
      senderId: 'local-user',
      kind: MessageKind.text,
      text: normalized,
      createdAt: now,
      deliveryState: MessageDeliveryState.pending,
      replyToMessageId: replyToMessageId,
    );
    _messages.putIfAbsent(conversationId, () => []).add(message);
    _conversations[conversationId] = Conversation(
      id: conversation.id,
      kind: conversation.kind,
      title: conversation.title,
      memberIds: conversation.memberIds,
      updatedAt: now,
      avatarUrl: conversation.avatarUrl,
      lastMessage: message,
      unreadCount: conversation.unreadCount,
      isMuted: conversation.isMuted,
      isPinned: conversation.isPinned,
    );
    await _persist();
    _messageChanges[conversationId]?.add(await getMessages(conversationId));
    _publish();
    return message;
  }

  @override
  Future<void> retryMessage(String messageId) async {
    await _ensureLoaded();
    throw UnsupportedError(
      'Peer transport is not connected; local messages cannot be retried yet.',
    );
  }

  @override
  Future<void> markConversationRead(String conversationId) async {
    await _ensureLoaded();
    final conversation = _conversations[conversationId];
    if (conversation == null) throw StateError('Conversation not found');
    _conversations[conversationId] = Conversation(
      id: conversation.id,
      kind: conversation.kind,
      title: conversation.title,
      memberIds: conversation.memberIds,
      updatedAt: conversation.updatedAt,
      avatarUrl: conversation.avatarUrl,
      lastMessage: conversation.lastMessage,
      unreadCount: 0,
      isMuted: conversation.isMuted,
      isPinned: conversation.isPinned,
    );
    await _persist();
    _publish();
  }

  /// Adds a conversation after a user-approved contact/device invitation.
  /// Discovery and cryptographic peer verification are intentionally separate.
  Future<void> addConversation({
    required String id,
    required ConversationKind kind,
    required String title,
    required List<String> memberIds,
  }) async {
    await _ensureLoaded();
    if (id.trim().isEmpty || title.trim().isEmpty || memberIds.isEmpty) {
      throw ArgumentError('Conversation identity, title and members are required');
    }
    if (_conversations.containsKey(id)) {
      throw StateError('Conversation already exists');
    }
    _conversations[id] = Conversation(
      id: id,
      kind: kind,
      title: title.trim(),
      memberIds: List.unmodifiable(memberIds),
      updatedAt: DateTime.now().toUtc(),
    );
    _messages[id] = [];
    await _persist();
    _publish();
  }

  /// Snapshot for the backup layer. Returned records are immutable copies.
  Future<({List<Conversation> conversations, List<ChatMessage> messages})>
      exportSnapshot() async {
    await _ensureLoaded();
    return (
      conversations: _sortedConversations(),
      messages: List<ChatMessage>.unmodifiable(
        _messages.values.expand<ChatMessage>((items) => items).toList(),
      ),
    );
  }

  Future<void> restoreSnapshot(HayChatBackupDocument document) async {
    await _ensureLoaded();

    // Re-encode/decode to run the same strict validation used for imported files,
    // even when a caller constructs a document directly in memory.
    final validated = HayChatBackupDocument.decode(document.encode());
    final nextConversations = <String, Conversation>{};
    for (final item in validated.conversations) {
      nextConversations[item.id] = item;
    }
    final nextMessages = <String, List<ChatMessage>>{};
    for (final message in validated.messages) {
      nextMessages.putIfAbsent(message.conversationId, () => []).add(message);
    }
    for (final items in nextMessages.values) {
      items.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    }

    // Keep an in-memory rollback copy until the encrypted vault's atomic write
    // succeeds. A failed write must not leave the live repository half-restored.
    final previousConversations = Map<String, Conversation>.from(_conversations);
    final previousMessages = <String, List<ChatMessage>>{
      for (final entry in _messages.entries)
        entry.key: List<ChatMessage>.from(entry.value),
    };
    _conversations
      ..clear()
      ..addAll(nextConversations);
    _messages
      ..clear()
      ..addAll(nextMessages);
    try {
      await _persist();
    } catch (_) {
      _conversations
        ..clear()
        ..addAll(previousConversations);
      _messages
        ..clear()
        ..addAll(previousMessages);
      rethrow;
    }

    for (final entry in _messageChanges.entries) {
      entry.value.add(await getMessages(entry.key));
    }
    _publish();
  }

  ({String conversationId, int index, ChatMessage message}) _locateMessage(
    String messageId,
  ) {
    for (final entry in _messages.entries) {
      final index = entry.value.indexWhere((item) => item.id == messageId);
      if (index >= 0) {
        return (
          conversationId: entry.key,
          index: index,
          message: entry.value[index],
        );
      }
    }
    throw StateError('Message not found');
  }

  Future<void> _saveMessageUpdate(
    String conversationId,
    int index,
    ChatMessage message,
  ) async {
    _messages[conversationId]![index] = message;
    final conversation = _conversations[conversationId];
    if (conversation != null && conversation.lastMessage?.id == message.id) {
      _conversations[conversationId] = Conversation(
        id: conversation.id,
        kind: conversation.kind,
        title: conversation.title,
        memberIds: conversation.memberIds,
        updatedAt: conversation.updatedAt,
        avatarUrl: conversation.avatarUrl,
        lastMessage: message,
        unreadCount: conversation.unreadCount,
        isMuted: conversation.isMuted,
        isPinned: conversation.isPinned,
      );
    }
    await _persist();
    _messageChanges[conversationId]?.add(await getMessages(conversationId));
    _publish();
  }

  @override
  Future<void> editText(String messageId, String newText) async {
    await _ensureLoaded();
    final normalized = newText.trim();
    if (normalized.isEmpty) throw ArgumentError('Message cannot be empty');
    final located = _locateMessage(messageId);
    if (located.message.senderId != 'local-user' ||
        located.message.kind != MessageKind.text) {
      throw StateError('Only your own text messages can be edited');
    }
    await _saveMessageUpdate(
      located.conversationId,
      located.index,
      located.message.copyWith(
        text: normalized,
        editedAt: DateTime.now().toUtc(),
      ),
    );
  }

  @override
  Future<void> deleteMessageForMe(String messageId) async {
    await _ensureLoaded();
    final located = _locateMessage(messageId);
    _messages[located.conversationId]!.removeAt(located.index);
    final conversation = _conversations[located.conversationId];
    if (conversation != null && conversation.lastMessage?.id == messageId) {
      final remaining = _messages[located.conversationId]!;
      final last = remaining.isEmpty ? null : remaining.last;
      _conversations[located.conversationId] = Conversation(
        id: conversation.id,
        kind: conversation.kind,
        title: conversation.title,
        memberIds: conversation.memberIds,
        updatedAt: last?.createdAt ?? conversation.updatedAt,
        avatarUrl: conversation.avatarUrl,
        lastMessage: last,
        unreadCount: conversation.unreadCount,
        isMuted: conversation.isMuted,
        isPinned: conversation.isPinned,
      );
    }
    await _persist();
    _messageChanges[located.conversationId]?.add(
      await getMessages(located.conversationId),
    );
    _publish();
  }

  @override
  Future<void> toggleReaction(
    String messageId,
    String emoji,
    String userId,
  ) async {
    await _ensureLoaded();
    if (emoji.trim().isEmpty || emoji.runes.length > 8 ||
        userId.trim().isEmpty || userId.length > 128) {
      throw ArgumentError('Invalid reaction or user identity');
    }
    final located = _locateMessage(messageId);
    final reactions = <String, List<String>>{
      for (final entry in located.message.reactions.entries)
        entry.key: List<String>.from(entry.value),
    };
    final users = reactions.putIfAbsent(emoji, () => <String>[]);
    if (users.contains(userId)) {
      users.remove(userId);
      if (users.isEmpty) reactions.remove(emoji);
    } else {
      users.add(userId);
    }
    await _saveMessageUpdate(
      located.conversationId,
      located.index,
      located.message.copyWith(reactions: reactions),
    );
  }

  Future<void> dispose() async {
    _disposed = true;
    await _conversationChanges.close();
    for (final controller in _messageChanges.values) {
      await controller.close();
    }
  }
}
