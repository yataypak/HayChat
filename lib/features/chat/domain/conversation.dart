import 'chat_message.dart';

enum ConversationKind { direct, group, channel }

class Conversation {
  const Conversation({
    required this.id,
    required this.kind,
    required this.title,
    required this.memberIds,
    required this.updatedAt,
    this.avatarUrl,
    this.lastMessage,
    this.unreadCount = 0,
    this.isMuted = false,
    this.isPinned = false,
  });

  final String id;
  final ConversationKind kind;
  final String title;
  final List<String> memberIds;
  final DateTime updatedAt;
  final String? avatarUrl;
  final ChatMessage? lastMessage;
  final int unreadCount;
  final bool isMuted;
  final bool isPinned;

  bool get isGroup => kind != ConversationKind.direct;

  Map<String, Object?> toJson() => {
        'id': id,
        'kind': kind.name,
        'title': title,
        'memberIds': memberIds,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'avatarUrl': avatarUrl,
        'lastMessage': lastMessage?.toJson(),
        'unreadCount': unreadCount,
        'isMuted': isMuted,
        'isPinned': isPinned,
      };

  factory Conversation.fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final kind = json['kind'];
    final title = json['title'];
    final memberIds = json['memberIds'];
    final updatedAt = json['updatedAt'];
    final unreadCount = json['unreadCount'] ?? 0;
    if (id is! String ||
        kind is! String ||
        title is! String ||
        memberIds is! List ||
        updatedAt is! String ||
        unreadCount is! int ||
        unreadCount < 0) {
      throw const FormatException('Invalid conversation data');
    }
    final rawMessage = json['lastMessage'];
    return Conversation(
      id: id,
      kind: ConversationKind.values.byName(kind),
      title: title,
      memberIds: memberIds.cast<String>(),
      updatedAt: DateTime.parse(updatedAt).toUtc(),
      avatarUrl: json['avatarUrl'] as String?,
      lastMessage: rawMessage == null
          ? null
          : ChatMessage.fromJson(Map<String, Object?>.from(rawMessage as Map)),
      unreadCount: unreadCount,
      isMuted: json['isMuted'] as bool? ?? false,
      isPinned: json['isPinned'] as bool? ?? false,
    );
  }
}
