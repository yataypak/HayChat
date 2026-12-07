import 'dart:async';

import '../domain/chat_message.dart';
import '../domain/chat_repository.dart';
import '../domain/conversation.dart';

/// Preview-only data source. It deliberately does not pretend to deliver
/// messages to another device or persist production conversations.
class DemoChatRepository implements ChatRepository {
  DemoChatRepository() {
    final now = DateTime.now().toUtc();
    _conversations = [
      Conversation(
        id: 'demo-team',
        kind: ConversationKind.group,
        title: 'HayChat Ekibi',
        memberIds: const ['demo-user', 'demo-team'],
        updatedAt: now,
        unreadCount: 3,
        lastMessage: ChatMessage(
          id: 'demo-message-team',
          conversationId: 'demo-team',
          senderId: 'demo-team',
          kind: MessageKind.text,
          text: 'Yeni özellikler yakında burada!',
          createdAt: now,
          deliveryState: MessageDeliveryState.sent,
        ),
      ),
      Conversation(
        id: 'demo-ayse',
        kind: ConversationKind.direct,
        title: 'Ayşe',
        memberIds: const ['demo-user', 'demo-ayse'],
        updatedAt: now.subtract(const Duration(minutes: 46)),
        lastMessage: ChatMessage(
          id: 'demo-message-ayse',
          conversationId: 'demo-ayse',
          senderId: 'demo-ayse',
          kind: MessageKind.text,
          text: 'Fotoğrafları gönderdim 🙂',
          createdAt: now.subtract(const Duration(minutes: 46)),
          deliveryState: MessageDeliveryState.delivered,
        ),
      ),
      Conversation(
        id: 'demo-mehmet',
        kind: ConversationKind.direct,
        title: 'Mehmet',
        memberIds: const ['demo-user', 'demo-mehmet'],
        updatedAt: now.subtract(const Duration(days: 1)),
        lastMessage: ChatMessage(
          id: 'demo-message-mehmet',
          conversationId: 'demo-mehmet',
          senderId: 'demo-mehmet',
          kind: MessageKind.text,
          text: 'Tamamdır, görüşürüz.',
          createdAt: now.subtract(const Duration(days: 1)),
          deliveryState: MessageDeliveryState.read,
        ),
      ),
    ];
    _messages = {
      for (final conversation in _conversations)
        conversation.id: [
          if (conversation.lastMessage != null) conversation.lastMessage!,
        ],
    };
    _publishConversations();
  }

  late List<Conversation> _conversations;
  late final Map<String, List<ChatMessage>> _messages;
  final _conversationController =
      StreamController<List<Conversation>>.broadcast();
  final _messageControllers =
      <String, StreamController<List<ChatMessage>>>{};

  void _publishConversations() {
    final sorted = [..._conversations]
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    _conversationController.add(List.unmodifiable(sorted));
  }

  @override
  Stream<List<Conversation>> watchConversations() async* {
    yield await getConversations();
    yield* _conversationController.stream;
  }

  @override
  Stream<List<ChatMessage>> watchMessages(String conversationId) async* {
    yield await getMessages(conversationId);
    final controller = _messageControllers.putIfAbsent(
      conversationId,
      () => StreamController<List<ChatMessage>>.broadcast(),
    );
    yield* controller.stream;
  }

  @override
  Future<List<Conversation>> getConversations() async {
    final sorted = [..._conversations]
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return List.unmodifiable(sorted);
  }

  @override
  Future<List<ChatMessage>> getMessages(
    String conversationId, {
    int limit = 50,
    String? beforeMessageId,
  }) async {
    final items = _messages[conversationId] ?? const <ChatMessage>[];
    final endIndex = beforeMessageId == null
        ? items.length
        : items.indexWhere((message) => message.id == beforeMessageId);
    final safeEnd = endIndex < 0 ? items.length : endIndex;
    final start = (safeEnd - limit).clamp(0, safeEnd).toInt();
    return List.unmodifiable(items.sublist(start, safeEnd));
  }

  @override
  Future<ChatMessage> sendText({
    required String conversationId,
    required String text,
    String? replyToMessageId,
  }) async {
    final normalized = text.trim();
    if (normalized.isEmpty) {
      throw ArgumentError.value(text, 'text', 'Message cannot be empty');
    }
    final index =
        _conversations.indexWhere((item) => item.id == conversationId);
    if (index < 0) throw StateError('Conversation not found');
    final now = DateTime.now().toUtc();
    final message = ChatMessage(
      id: 'local-demo-${now.microsecondsSinceEpoch}',
      conversationId: conversationId,
      senderId: 'demo-user',
      kind: MessageKind.text,
      text: normalized,
      createdAt: now,
      deliveryState: MessageDeliveryState.pending,
      replyToMessageId: replyToMessageId,
    );
    final messages = _messages.putIfAbsent(conversationId, () => []);
    messages.add(message);
    final old = _conversations[index];
    _conversations[index] = Conversation(
      id: old.id,
      kind: old.kind,
      title: old.title,
      memberIds: old.memberIds,
      updatedAt: now,
      avatarUrl: old.avatarUrl,
      lastMessage: message,
      unreadCount: old.unreadCount,
      isMuted: old.isMuted,
      isPinned: old.isPinned,
    );
    _messageControllers[conversationId]?.add(List.unmodifiable(messages));
    _publishConversations();
    return message;
  }

  @override
  Future<void> retryMessage(String messageId) async {
    throw UnsupportedError('Retry is unavailable in preview mode');
  }

  @override
  Future<void> markConversationRead(String conversationId) async {
    final index =
        _conversations.indexWhere((item) => item.id == conversationId);
    if (index < 0) throw StateError('Conversation not found');
    final old = _conversations[index];
    _conversations[index] = Conversation(
      id: old.id,
      kind: old.kind,
      title: old.title,
      memberIds: old.memberIds,
      updatedAt: old.updatedAt,
      avatarUrl: old.avatarUrl,
      lastMessage: old.lastMessage,
      unreadCount: 0,
      isMuted: old.isMuted,
      isPinned: old.isPinned,
    );
    _publishConversations();
  }

  @override
  Future<void> editText(String messageId, String newText) async =>
      throw UnsupportedError('Preview repository is read-only for edits');

  @override
  Future<void> deleteMessageForMe(String messageId) async =>
      throw UnsupportedError('Preview repository does not support deletion');

  @override
  Future<void> toggleReaction(String messageId, String emoji, String userId) async =>
      throw UnsupportedError('Preview repository does not support reactions');

  Future<void> dispose() async {
    await _conversationController.close();
    for (final controller in _messageControllers.values) {
      await controller.close();
    }
  }
}
