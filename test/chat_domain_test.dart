import 'package:flutter_test/flutter_test.dart';
import 'package:haychat/features/chat/data/demo_chat_repository.dart';
import 'package:haychat/features/chat/domain/chat_message.dart';
import 'package:haychat/features/chat/domain/conversation.dart';

void main() {
  group('ChatMessage serialization', () {
    test('round trips message and attachment metadata', () {
      final message = ChatMessage(
        id: 'm-1',
        conversationId: 'c-1',
        senderId: 'u-1',
        kind: MessageKind.file,
        text: 'Rapor',
        createdAt: DateTime.utc(2026, 12, 6, 10),
        deliveryState: MessageDeliveryState.sent,
        attachment: const MessageAttachment(
          id: 'a-1',
          mimeType: 'application/pdf',
          fileName: 'report.pdf',
          byteLength: 2048,
          sha256: 'abc123',
        ),
      );

      final restored = ChatMessage.fromJson(message.toJson());

      expect(restored.id, message.id);
      expect(restored.createdAt, message.createdAt);
      expect(restored.attachment?.fileName, 'report.pdf');
      expect(restored.attachment?.byteLength, 2048);
    });

    test('round trips emoji reactions', () {
      final message = ChatMessage(
        id: 'm-react', conversationId: 'c-1', senderId: 'u-1',
        kind: MessageKind.text, text: 'Merhaba',
        createdAt: DateTime.utc(2026, 12, 7),
        deliveryState: MessageDeliveryState.pending,
        reactions: const {'👍': ['u-2', 'u-3'], '❤️': ['u-4']},
      );
      final restored = ChatMessage.fromJson(message.toJson());
      expect(restored.reactions['👍'], ['u-2', 'u-3']);
      expect(restored.reactions['❤️'], ['u-4']);
    });

    test('round trips reply-to-message reference', () {
      final message = ChatMessage(
        id: 'm-reply', conversationId: 'c-1', senderId: 'u-1',
        kind: MessageKind.text, text: 'Buna yanıt',
        createdAt: DateTime.utc(2026, 12, 7),
        deliveryState: MessageDeliveryState.pending,
        replyToMessageId: 'm-original',
      );
      final restored = ChatMessage.fromJson(message.toJson());
      expect(restored.replyToMessageId, 'm-original');
    });

    test('rejects invalid required fields', () {
      expect(
        () => ChatMessage.fromJson({'id': 'm-1'}),
        throwsFormatException,
      );
    });
  });

  group('Conversation serialization', () {
    test('round trips member and last message data', () {
      final conversation = Conversation(
        id: 'c-1',
        kind: ConversationKind.direct,
        title: 'Ayşe',
        memberIds: const ['u-1', 'u-2'],
        updatedAt: DateTime.utc(2026, 12, 6),
        unreadCount: 2,
      );

      final restored = Conversation.fromJson(conversation.toJson());

      expect(restored.memberIds, ['u-1', 'u-2']);
      expect(restored.unreadCount, 2);
      expect(restored.isGroup, isFalse);
    });
  });

  group('DemoChatRepository', () {
    late DemoChatRepository repository;

    setUp(() => repository = DemoChatRepository());
    tearDown(() => repository.dispose());

    test('returns preview conversations ordered by activity', () async {
      final conversations = await repository.getConversations();

      expect(conversations, isNotEmpty);
      expect(conversations.first.id, 'demo-team');
    });

    test('creates a local preview message and updates conversation', () async {
      final message = await repository.sendText(
        conversationId: 'demo-ayse',
        text: '  Merhaba  ',
      );

      expect(message.text, 'Merhaba');
      expect(message.deliveryState, MessageDeliveryState.pending);
      expect((await repository.getMessages('demo-ayse')).last.id, message.id);
      expect((await repository.getConversations()).first.id, 'demo-ayse');
    });

    test('does not accept an empty message', () async {
      expect(
        () => repository.sendText(conversationId: 'demo-ayse', text: '  '),
        throwsArgumentError,
      );
    });
  });
}
