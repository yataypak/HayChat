import 'dart:convert';

import '../../chat/domain/chat_message.dart';
import '../../chat/domain/conversation.dart';

/// Portable logical backup payload. Attachments are represented by metadata
/// here; the binary attachment archive is a separate integration step.
class HayChatBackupDocument {
  const HayChatBackupDocument({
    required this.exportedAt,
    required this.conversations,
    required this.messages,
    this.settings = const {},
  });

  static const schemaVersion = 1;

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

  List<int> encode() => utf8.encode(jsonEncode(toJson()));

  factory HayChatBackupDocument.decode(List<int> bytes) {
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map<String, dynamic> ||
        decoded['format'] != 'haychat-backup-payload' ||
        decoded['schemaVersion'] != schemaVersion) {
      throw const FormatException('Unsupported HayChat backup payload');
    }
    final rawConversations = decoded['conversations'];
    final rawMessages = decoded['messages'];
    final rawSettings = decoded['settings'] ?? const <String, dynamic>{};
    if (rawConversations is! List ||
        rawMessages is! List ||
        rawSettings is! Map) {
      throw const FormatException('Invalid HayChat backup payload');
    }
    return HayChatBackupDocument(
      exportedAt: DateTime.parse(decoded['exportedAt'] as String).toUtc(),
      conversations: rawConversations
          .map((item) => Conversation.fromJson(
                Map<String, Object?>.from(item as Map),
              ))
          .toList(growable: false),
      messages: rawMessages
          .map((item) => ChatMessage.fromJson(
                Map<String, Object?>.from(item as Map),
              ))
          .toList(growable: false),
      settings: Map<String, Object?>.from(rawSettings),
    );
  }
}
