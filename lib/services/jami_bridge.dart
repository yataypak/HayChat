import 'package:flutter/services.dart';

/// Flutter-facing API for the Jami daemon embedded in the HayChat Android host.
/// The bridge never launches the standalone Jami application.
class JamiBridge {
  JamiBridge._();

  static const MethodChannel _channel = MethodChannel('chat.haychat/jami');
  static const EventChannel _events = EventChannel('chat.haychat/jami/events');

  /// Live stream of incoming direct and group messages from the embedded daemon.
  static Stream<JamiIncomingMessage> get incomingMessages =>
      _events.receiveBroadcastStream().where((event) => event is Map).map(
            (event) => JamiIncomingMessage.fromMap(
              Map<dynamic, dynamic>.from(event as Map),
            ),
          );

  static Future<JamiRuntimeStatus> runtimeStatus() async {
    final value = await _channel.invokeMapMethod<String, dynamic>('runtime.status');
    return JamiRuntimeStatus(
      ready: value?['ready'] == true,
      daemonRunning: value?['daemonRunning'] == true,
    );
  }

  /// Creates a local Jami identity inside the HayChat process.
  /// A username is optional; when supplied, Jami attempts to register it.
  static Future<JamiAccount> createAccount({
    required String alias,
    String username = '',
    String password = '',
  }) async {
    final value = await _channel.invokeMapMethod<String, dynamic>(
      'accounts.create',
      <String, Object?>{
        'alias': alias,
        'username': username,
        'password': password,
      },
    );
    if (value == null || (value['id'] as String? ?? '').isEmpty) {
      throw StateError('Jami did not return the created account');
    }
    return JamiAccount.fromMap(value);
  }

  static Future<List<JamiAccount>> listAccounts() async {
    final values = await _channel.invokeListMethod<dynamic>('accounts.list');
    return (values ?? const <dynamic>[])
        .whereType<Map<dynamic, dynamic>>()
        .map(JamiAccount.fromMap)
        .toList(growable: false);
  }

  /// Opens or creates a direct conversation with a Jami peer.
  static Future<JamiConversation> openConversation({
    required String accountId,
    required String peerUri,
  }) async {
    final value = await _channel.invokeMapMethod<String, dynamic>(
      'conversations.open',
      <String, Object?>{
        'accountId': accountId,
        'peerUri': peerUri,
      },
    );
    if (value == null || (value['uri'] as String? ?? '').isEmpty) {
      throw StateError('Jami did not return the conversation');
    }
    return JamiConversation.fromMap(value);
  }

  static Future<List<JamiConversation>> listConversations({
    required String accountId,
  }) async {
    final values = await _channel.invokeListMethod<dynamic>(
      'conversations.list',
      <String, Object?>{'accountId': accountId},
    );
    return (values ?? const <dynamic>[])
        .whereType<Map<dynamic, dynamic>>()
        .map(JamiConversation.fromMap)
        .toList(growable: false);
  }

  static Future<void> sendMessage({
    required String accountId,
    required String conversationUri,
    required String text,
  }) async {
    await _channel.invokeMethod<bool>(
      'messages.send',
      <String, Object?>{
        'accountId': accountId,
        'conversationUri': conversationUri,
        'text': text,
      },
    );
  }

  static Future<List<JamiMessage>> listMessages({
    required String accountId,
    required String conversationUri,
  }) async {
    final values = await _channel.invokeListMethod<dynamic>(
      'messages.list',
      <String, Object?>{
        'accountId': accountId,
        'conversationUri': conversationUri,
      },
    );
    return (values ?? const <dynamic>[])
        .whereType<Map<dynamic, dynamic>>()
        .map(JamiMessage.fromMap)
        .toList(growable: false);
  }

  static Future<JamiConversation> createGroup({
    required String accountId,
    required List<String> memberUris,
    required String title,
    String description = '',
  }) async {
    final value = await _channel.invokeMapMethod<String, dynamic>(
      'groups.create',
      <String, Object?>{
        'accountId': accountId,
        'members': memberUris,
        'title': title,
        'description': description,
      },
    );
    if (value == null) throw StateError('Jami did not return the new group');
    return JamiConversation.fromMap(value);
  }

  static Future<void> updateGroupProfile({
    required String accountId,
    required String conversationUri,
    required String title,
    required String description,
  }) async {
    await _channel.invokeMethod<bool>(
      'groups.updateProfile',
      <String, Object?>{
        'accountId': accountId,
        'conversationUri': conversationUri,
        'title': title,
        'description': description,
      },
    );
  }

  static Future<void> addGroupMembers({
    required String accountId,
    required String conversationUri,
    required List<String> memberUris,
  }) async {
    await _channel.invokeMethod<bool>(
      'groups.addMembers',
      <String, Object?>{
        'accountId': accountId,
        'conversationUri': conversationUri,
        'members': memberUris,
      },
    );
  }

  static Future<List<JamiContact>> listContacts({
    required String accountId,
  }) async {
    final values = await _channel.invokeListMethod<dynamic>(
      'contacts.list',
      <String, Object?>{'accountId': accountId},
    );
    return (values ?? const <dynamic>[])
        .whereType<Map<dynamic, dynamic>>()
        .map(JamiContact.fromMap)
        .toList(growable: false);
  }

  static Future<void> addContact({
    required String accountId,
    required String uri,
  }) async {
    await _channel.invokeMethod<bool>(
      'contacts.add',
      <String, Object?>{'accountId': accountId, 'uri': uri},
    );
  }
}

class JamiContact {
  const JamiContact({
    required this.uri,
    required this.ringId,
    required this.username,
    required this.status,
    required this.isBlocked,
  });

  final String uri;
  final String ringId;
  final String username;
  final String status;
  final bool isBlocked;

  factory JamiContact.fromMap(Map<dynamic, dynamic> map) => JamiContact(
        uri: map['uri'] as String? ?? '',
        ringId: map['ringId'] as String? ?? '',
        username: map['username'] as String? ?? '',
        status: map['status'] as String? ?? 'NO_REQUEST',
        isBlocked: map['isBlocked'] == true,
      );
}

class JamiIncomingMessage {
  const JamiIncomingMessage({
    required this.accountId,
    required this.conversationUri,
    required this.id,
    required this.author,
    required this.text,
    required this.timestamp,
    required this.incoming,
    required this.isGroup,
  });

  final String accountId;
  final String conversationUri;
  final String id;
  final String author;
  final String text;
  final int timestamp;
  final bool incoming;
  final bool isGroup;

  factory JamiIncomingMessage.fromMap(Map<dynamic, dynamic> map) =>
      JamiIncomingMessage(
        accountId: map['accountId'] as String? ?? '',
        conversationUri: map['conversationUri'] as String? ?? '',
        id: map['id'] as String? ?? '',
        author: map['author'] as String? ?? '',
        text: map['text'] as String? ?? '',
        timestamp: (map['timestamp'] as num?)?.toInt() ?? 0,
        incoming: map['incoming'] == true,
        isGroup: map['group'] == true,
      );
}

class JamiRuntimeStatus {
  const JamiRuntimeStatus({
    required this.ready,
    required this.daemonRunning,
  });

  final bool ready;
  final bool daemonRunning;
}

class JamiAccount {
  const JamiAccount({
    required this.id,
    required this.alias,
    required this.username,
    required this.isJami,
    required this.isSip,
    required this.enabled,
  });

  final String id;
  final String alias;
  final String username;
  final bool isJami;
  final bool isSip;
  final bool enabled;

  factory JamiAccount.fromMap(Map<dynamic, dynamic> map) => JamiAccount(
        id: map['id'] as String? ?? '',
        alias: map['alias'] as String? ?? '',
        username: map['username'] as String? ?? '',
        isJami: map['isJami'] == true,
        isSip: map['isSip'] == true,
        enabled: map['enabled'] == true,
      );
}

class JamiConversation {
  const JamiConversation({
    required this.uri,
    required this.accountId,
    required this.isGroup,
    required this.title,
    required this.description,
    required this.mode,
    required this.lastMessage,
    required this.lastMessageAt,
  });

  final String uri;
  final String accountId;
  final bool isGroup;
  final String title;
  final String description;
  final String mode;
  final String lastMessage;
  final int lastMessageAt;

  factory JamiConversation.fromMap(Map<dynamic, dynamic> map) =>
      JamiConversation(
        uri: map['uri'] as String? ?? '',
        accountId: map['accountId'] as String? ?? '',
        isGroup: map['isGroup'] == true,
        title: map['title'] as String? ?? '',
        description: map['description'] as String? ?? '',
        mode: map['mode'] as String? ?? '',
        lastMessage: map['lastMessage'] as String? ?? '',
        lastMessageAt: (map['lastMessageAt'] as num?)?.toInt() ?? 0,
      );
}

class JamiMessage {
  const JamiMessage({
    required this.id,
    required this.author,
    required this.text,
    required this.timestamp,
    required this.incoming,
  });

  final String id;
  final String author;
  final String text;
  final int timestamp;
  final bool incoming;

  factory JamiMessage.fromMap(Map<dynamic, dynamic> map) => JamiMessage(
        id: map['id'] as String? ?? '',
        author: map['author'] as String? ?? '',
        text: map['text'] as String? ?? '',
        timestamp: (map['timestamp'] as num?)?.toInt() ?? 0,
        incoming: map['incoming'] == true,
      );
}
