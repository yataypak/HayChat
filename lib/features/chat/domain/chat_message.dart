enum MessageKind { text, image, video, audio, file, location, system }

enum MessageDeliveryState { pending, sent, delivered, read, failed }

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.kind,
    required this.createdAt,
    required this.deliveryState,
    this.text,
    this.replyToMessageId,
    this.editedAt,
    this.attachment,
  });

  final String id;
  final String conversationId;
  final String senderId;
  final MessageKind kind;
  final DateTime createdAt;
  final MessageDeliveryState deliveryState;
  final String? text;
  final String? replyToMessageId;
  final DateTime? editedAt;
  final MessageAttachment? attachment;

  bool get isEdited => editedAt != null;

  Map<String, Object?> toJson() => {
        'id': id,
        'conversationId': conversationId,
        'senderId': senderId,
        'kind': kind.name,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'deliveryState': deliveryState.name,
        'text': text,
        'replyToMessageId': replyToMessageId,
        'editedAt': editedAt?.toUtc().toIso8601String(),
        'attachment': attachment?.toJson(),
      };

  factory ChatMessage.fromJson(Map<String, Object?> json) {
    return ChatMessage(
      id: _requiredString(json, 'id'),
      conversationId: _requiredString(json, 'conversationId'),
      senderId: _requiredString(json, 'senderId'),
      kind: MessageKind.values.byName(_requiredString(json, 'kind')),
      createdAt: DateTime.parse(_requiredString(json, 'createdAt')).toUtc(),
      deliveryState: MessageDeliveryState.values.byName(
        _requiredString(json, 'deliveryState'),
      ),
      text: json['text'] as String?,
      replyToMessageId: json['replyToMessageId'] as String?,
      editedAt: (json['editedAt'] as String?) == null
          ? null
          : DateTime.parse(json['editedAt']! as String).toUtc(),
      attachment: json['attachment'] == null
          ? null
          : MessageAttachment.fromJson(
              Map<String, Object?>.from(json['attachment']! as Map),
            ),
    );
  }

  static String _requiredString(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! String || value.isEmpty) {
      throw FormatException('Missing or invalid "$key"');
    }
    return value;
  }
}

class MessageAttachment {
  const MessageAttachment({
    required this.id,
    required this.mimeType,
    required this.fileName,
    required this.byteLength,
    this.remoteUrl,
    this.localPath,
    this.sha256,
  });

  final String id;
  final String mimeType;
  final String fileName;
  final int byteLength;
  final String? remoteUrl;
  final String? localPath;
  final String? sha256;

  Map<String, Object?> toJson() => {
        'id': id,
        'mimeType': mimeType,
        'fileName': fileName,
        'byteLength': byteLength,
        'remoteUrl': remoteUrl,
        'localPath': localPath,
        'sha256': sha256,
      };

  factory MessageAttachment.fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final mimeType = json['mimeType'];
    final fileName = json['fileName'];
    final byteLength = json['byteLength'];
    if (id is! String ||
        mimeType is! String ||
        fileName is! String ||
        byteLength is! int ||
        byteLength < 0) {
      throw const FormatException('Invalid attachment metadata');
    }
    return MessageAttachment(
      id: id,
      mimeType: mimeType,
      fileName: fileName,
      byteLength: byteLength,
      remoteUrl: json['remoteUrl'] as String?,
      localPath: json['localPath'] as String?,
      sha256: json['sha256'] as String?,
    );
  }
}
