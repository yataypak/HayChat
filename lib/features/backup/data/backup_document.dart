import 'dart:convert';

import '../../chat/domain/chat_message.dart';
import '../../chat/domain/conversation.dart';

/// Portable logical backup payload. Binary attachment data is not included yet.
class HayChatBackupDocument {
  const HayChatBackupDocument({
    required this.exportedAt,
    required this.conversations,
    required this.messages,
    this.settings = const {},
  });

  static const schemaVersion = 1;
  static const maxPayloadBytes = 256 * 1024 * 1024;

  final DateTime exportedAt;
  final List<Conversation> conversations;
  final List<ChatMessage> messages;
  final Map<String, Object?> settings;

  Map<String, Object?> toJson() => {
        'format': 'haychat-backup-payload',
        'schemaVersion': schemaVersion,
        'exportedAt': exportedAt.toUtc().toIso8601String(),
        'conversations': conversations.map((item) => item.toJson()).toList(),
        'messages': messages.map((item) => item.toJson()).toList(),
        'settings': settings,
      };

  List<int> encode() {
    _validateRecords(conversations, messages);
    final bytes = utf8.encode(jsonEncode(toJson()));
    if (bytes.length > maxPayloadBytes) {
      throw const FormatException('Backup payload exceeds 256 MB');
    }
    return bytes;
  }

  factory HayChatBackupDocument.decode(List<int> bytes) {
    if (bytes.length > maxPayloadBytes) {
      throw const FormatException('Backup payload exceeds 256 MB');
    }
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map<String, dynamic> ||
        decoded['format'] != 'haychat-backup-payload' ||
        decoded['schemaVersion'] != schemaVersion) {
      throw const FormatException('Unsupported HayChat backup payload');
    }
    final rawConversations = decoded['conversations'];
    final rawMessages = decoded['messages'];
    final rawSettings = decoded['settings'] ?? const <String, dynamic>{};
    final exportedAt = decoded['exportedAt'];
    if (rawConversations is! List ||
        rawMessages is! List ||
        rawSettings is! Map ||
        exportedAt is! String) {
      throw const FormatException('Invalid HayChat backup payload');
    }

    try {
      final conversations = rawConversations
          .map((item) => Conversation.fromJson(
                Map<String, Object?>.from(item as Map),
              ))
          .toList(growable: false);
      final messages = rawMessages
          .map((item) => ChatMessage.fromJson(
                Map<String, Object?>.from(item as Map),
              ))
          .toList(growable: false);
      _validateRecords(conversations, messages);
      return HayChatBackupDocument(
        exportedAt: DateTime.parse(exportedAt).toUtc(),
        conversations: conversations,
        messages: messages,
        settings: Map<String, Object?>.from(rawSettings),
      );
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('Invalid HayChat backup records');
    }
  }

  static void _validateRecords(
    List<Conversation> conversations,
    List<ChatMessage> messages,
  ) {
    final conversationIds = <String>{};
    for (final conversation in conversations) {
      if (conversation.id.trim().isEmpty ||
          !conversationIds.add(conversation.id)) {
        throw const FormatException('Duplicate or empty conversation ID');
      }
    }
    final messageIds = <String>{};
    for (final message in messages) {
      if (message.id.trim().isEmpty || !messageIds.add(message.id)) {
        throw const FormatException('Duplicate or empty message ID');
      }
      if (!conversationIds.contains(message.conversationId)) {
        throw const FormatException('Backup contains an orphan message');
      }
    }
  }
}
