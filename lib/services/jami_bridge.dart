import 'package:flutter/services.dart';

/// Flutter-facing API for the Jami engine embedded in HayChat's Android app.
class JamiBridge {
  JamiBridge._();

  static const MethodChannel _channel = MethodChannel('haychat/jami');

  static Future<Map<String, dynamic>> runtimeStatus() async =>
      _map(await _channel.invokeMapMethod<String, dynamic>('runtime.status'));

  static Future<List<Map<String, dynamic>>> accounts() async =>
      _list(await _channel.invokeListMethod<dynamic>('accounts.list'));

  static Future<Map<String, String>> accountTemplate({
    String type = 'RING',
  }) async {
    final value = await _channel.invokeMapMethod<String, dynamic>(
      'accounts.template',
      {'type': type},
    );
    return value?.map((key, value) => MapEntry(key, value.toString())) ?? {};
  }

  static Future<Map<String, dynamic>> createAccount(
    Map<String, String> config,
  ) async => _map(
    await _channel.invokeMapMethod<String, dynamic>(
      'accounts.create',
      {'config': config},
    ),
  );

  static Future<void> deleteAccount(String accountId) =>
      _channel.invokeMethod<void>('accounts.delete', {'accountId': accountId});

  static Future<List<Map<String, dynamic>>> conversations(
    String accountId,
  ) async => _list(
    await _channel.invokeListMethod<dynamic>(
      'conversations.list',
      {'accountId': accountId},
    ),
  );

  static Future<Map<String, dynamic>> createConversation({
    required String accountId,
    required List<String> members,
  }) async => _map(
    await _channel.invokeMapMethod<String, dynamic>(
      'conversations.create',
      {'accountId': accountId, 'members': members},
    ),
  );

  static Future<List<Map<String, dynamic>>> messageHistory({
    required String accountId,
    required String conversationUri,
  }) async => _list(
    await _channel.invokeListMethod<dynamic>(
      'messages.history',
      {'accountId': accountId, 'conversationUri': conversationUri},
    ),
  );

  static Future<void> sendText({
    required String accountId,
    required String conversationUri,
    required String body,
  }) => _channel.invokeMethod<void>(
    'messages.sendText',
    {
      'accountId': accountId,
      'conversationUri': conversationUri,
      'body': body,
    },
  );

  static Map<String, dynamic> _map(Map<String, dynamic>? value) =>
      value ?? <String, dynamic>{};

  static List<Map<String, dynamic>> _list(List<dynamic>? value) =>
      value
          ?.whereType<Map>()
          .map((item) => item.map(
                (key, value) => MapEntry(key.toString(), value),
              ))
          .toList() ??
      <Map<String, dynamic>>[];
}
