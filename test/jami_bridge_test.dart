// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/services/jami_bridge.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('createAccount sends the requested profile to the native Jami host', () async {
    const channel = MethodChannel('chat.haychat/jami');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'accounts.create');
      expect(call.arguments, {
        'alias': 'HayChat Kullanıcısı',
        'username': 'haychat_user',
        'password': 'archive-pass',
      });
      return {
        'id': 'new-account',
        'alias': 'HayChat Kullanıcısı',
        'username': 'haychat_user',
        'isJami': true,
        'isSip': false,
        'enabled': true,
      };
    });

    final account = await JamiBridge.createAccount(
      alias: 'HayChat Kullanıcısı',
      username: 'haychat_user',
      password: 'archive-pass',
    );

    expect(account.id, 'new-account');
    expect(account.isJami, isTrue);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('openConversation requests a direct peer conversation', () async {
    const channel = MethodChannel('chat.haychat/jami');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'conversations.open');
      expect(call.arguments, {
        'accountId': 'account-1',
        'peerUri': 'jami:peer-123',
      });
      return {
        'uri': 'jami:peer-123',
        'accountId': 'account-1',
        'isGroup': false,
        'mode': 'DEFAULT',
        'lastMessage': '',
        'lastMessageAt': 0,
      };
    });

    final conversation = await JamiBridge.openConversation(
      accountId: 'account-1',
      peerUri: 'jami:peer-123',
    );

    expect(conversation.uri, 'jami:peer-123');
    expect(conversation.isGroup, isFalse);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('parses Jami contact identity and request state', () {
    final contact = JamiContact.fromMap({
      'uri': 'jami:peer-123',
      'ringId': 'peer-123',
      'username': 'peer_name',
      'status': 'CONFIRMED',
      'isBlocked': false,
    });

    expect(contact.uri, 'jami:peer-123');
    expect(contact.ringId, 'peer-123');
    expect(contact.username, 'peer_name');
    expect(contact.status, 'CONFIRMED');
    expect(contact.isBlocked, isFalse);
  });

  test('parses live incoming direct and group message events', () {
    final direct = JamiIncomingMessage.fromMap({
      'accountId': 'account-1',
      'conversationUri': 'jami:peer-123',
      'id': 'message-10',
      'author': 'peer-123',
      'text': 'Merhaba HayChat',
      'timestamp': 1730000003,
      'incoming': true,
      'group': false,
    });
    final group = JamiIncomingMessage.fromMap({
      'accountId': 'account-1',
      'conversationUri': 'swarm:group-123',
      'id': 'message-11',
      'author': 'peer-456',
      'text': 'Grup mesajı',
      'timestamp': 1730000004,
      'incoming': true,
      'group': true,
    });

    expect(direct.conversationUri, 'jami:peer-123');
    expect(direct.isGroup, isFalse);
    expect(direct.text, 'Merhaba HayChat');
    expect(group.conversationUri, 'swarm:group-123');
    expect(group.isGroup, isTrue);
    expect(group.text, 'Grup mesajı');
  });

  group('Jami bridge models', () {
    test('parses account identity and capabilities', () {
      final account = JamiAccount.fromMap({
        'id': 'account-1',
        'alias': 'HayChat User',
        'username': 'jami-user',
        'isJami': true,
        'isSip': false,
        'enabled': true,
      });

      expect(account.id, 'account-1');
      expect(account.alias, 'HayChat User');
      expect(account.username, 'jami-user');
      expect(account.isJami, isTrue);
      expect(account.isSip, isFalse);
      expect(account.enabled, isTrue);
    });

    test('parses direct and group conversation metadata', () {
      final conversation = JamiConversation.fromMap({
        'uri': 'jami:peer-id',
        'accountId': 'account-1',
        'isGroup': true,
        'mode': 'SWARM',
        'lastMessage': 'Merhaba',
        'lastMessageAt': 1730000000,
      });

      expect(conversation.uri, 'jami:peer-id');
      expect(conversation.accountId, 'account-1');
      expect(conversation.isGroup, isTrue);
      expect(conversation.mode, 'SWARM');
      expect(conversation.lastMessage, 'Merhaba');
      expect(conversation.lastMessageAt, 1730000000);
    });

    test('parses incoming and outgoing message records', () {
      final incoming = JamiMessage.fromMap({
        'id': 'message-1',
        'author': 'peer-id',
        'text': 'Selam',
        'timestamp': 1730000001,
        'incoming': true,
      });
      final outgoing = JamiMessage.fromMap({
        'id': 'message-2',
        'author': 'self',
        'text': 'Merhaba',
        'timestamp': 1730000002,
        'incoming': false,
      });

      expect(incoming.incoming, isTrue);
      expect(incoming.text, 'Selam');
      expect(outgoing.incoming, isFalse);
      expect(outgoing.text, 'Merhaba');
    });

    test('uses safe defaults for optional native fields', () {
      final account = JamiAccount.fromMap(const {});
      final conversation = JamiConversation.fromMap(const {});
      final message = JamiMessage.fromMap(const {});

      expect(account.id, isEmpty);
      expect(account.enabled, isFalse);
      expect(conversation.uri, isEmpty);
      expect(conversation.lastMessageAt, 0);
      expect(message.id, isEmpty);
      expect(message.timestamp, 0);
      expect(message.incoming, isFalse);
    });
  });
}
