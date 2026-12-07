import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:haychat/features/backup/data/backup_document.dart';
import 'package:haychat/features/chat/domain/chat_message.dart';
import 'package:haychat/features/chat/domain/conversation.dart';

void main() {
  test('backup document round trips conversations, messages and settings', () {
    final time = DateTime.utc(2026, 12, 7);
    final message = ChatMessage(
      id: 'm1',
      conversationId: 'c1',
      senderId: 'u1',
      kind: MessageKind.text,
      text: 'Merhaba',
      createdAt: time,
      deliveryState: MessageDeliveryState.sent,
    );
    final conversation = Conversation(
      id: 'c1',
      kind: ConversationKind.direct,
      title: 'Test',
      memberIds: const ['u1', 'u2'],
      updatedAt: time,
      lastMessage: message,
    );
    final document = HayChatBackupDocument(
      exportedAt: time,
      conversations: [conversation],
      messages: [message],
      settings: const {'theme': 'dark'},
    );

    final restored = HayChatBackupDocument.decode(document.encode());

    expect(restored.conversations.single.title, 'Test');
    expect(restored.messages.single.text, 'Merhaba');
    expect(restored.settings['theme'], 'dark');
  });

  test('rejects duplicate conversation and message identifiers', () {
    final time = DateTime.utc(2026, 12, 7);
    final message = ChatMessage(
      id: 'm1', conversationId: 'c1', senderId: 'u1',
      kind: MessageKind.text, text: 'Hello', createdAt: time,
      deliveryState: MessageDeliveryState.pending,
    );
    final conversation = Conversation(
      id: 'c1', kind: ConversationKind.direct, title: 'Test',
      memberIds: const ['u1'], updatedAt: time,
    );
    expect(
      () => HayChatBackupDocument(
        exportedAt: time,
        conversations: [conversation, conversation],
        messages: [message],
      ).encode(),
      throwsFormatException,
    );
    expect(
      () => HayChatBackupDocument(
        exportedAt: time,
        conversations: [conversation],
        messages: [message, message],
      ).encode(),
      throwsFormatException,
    );
  });

  test('rejects messages that reference a missing conversation', () {
    final time = DateTime.utc(2026, 12, 7);
    final message = ChatMessage(
      id: 'm1', conversationId: 'missing', senderId: 'u1',
      kind: MessageKind.text, text: 'Hello', createdAt: time,
      deliveryState: MessageDeliveryState.pending,
    );
    expect(
      () => HayChatBackupDocument(
        exportedAt: time, conversations: const [], messages: [message],
      ).encode(),
      throwsFormatException,
    );
  });

  test('rejects unsupported payload version', () {
    final payload = utf8.encode(jsonEncode({
      'format': 'haychat-backup-payload',
      'schemaVersion': 99,
    }));
    expect(() => HayChatBackupDocument.decode(payload), throwsFormatException);
  });
}
