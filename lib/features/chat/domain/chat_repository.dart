import 'dart:async';

import 'chat_message.dart';
import 'conversation.dart';

/// Contract implemented by the local cache and the authenticated sync layer.
///
/// Implementations must not persist plaintext message bodies in an unencrypted
/// store. The production implementation will encrypt payloads before local
/// persistence and will only send ciphertext through the transport.
abstract interface class ChatRepository {
  Stream<List<Conversation>> watchConversations();

  Stream<List<ChatMessage>> watchMessages(String conversationId);

  Future<List<Conversation>> getConversations();

  Future<List<ChatMessage>> getMessages(
    String conversationId, {
    int limit = 50,
    String? beforeMessageId,
  });

  Future<ChatMessage> sendText({
    required String conversationId,
    required String text,
    String? replyToMessageId,
  });

  Future<void> retryMessage(String messageId);

  Future<void> markConversationRead(String conversationId);

  Future<void> editText(String messageId, String newText);

  Future<void> deleteMessageForMe(String messageId);

  Future<void> toggleReaction(String messageId, String emoji, String userId);
}
