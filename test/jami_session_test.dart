// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/services/jami_session.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('session selects enabled Jami account and loads its data', () async {
    const channel = MethodChannel('chat.haychat/jami');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'runtime.status':
          return {'ready': true, 'daemonRunning': true};
        case 'accounts.list':
          return [
            {
              'id': 'disabled-account',
              'alias': 'Kapalı',
              'username': '',
              'isJami': true,
              'isSip': false,
              'enabled': false,
            },
            {
              'id': 'active-account',
              'alias': 'HayChat',
              'username': 'haychat',
              'isJami': true,
              'isSip': false,
              'enabled': true,
            },
          ];
        case 'conversations.list':
          expect(call.arguments, {'accountId': 'active-account'});
          return [
            {
              'uri': 'jami:peer-1',
              'accountId': 'active-account',
              'isGroup': false,
              'mode': 'OneToOne',
              'lastMessage': 'Merhaba',
              'lastMessageAt': 1730000000,
            },
          ];
        case 'contacts.list':
          expect(call.arguments, {'accountId': 'active-account'});
          return [
            {
              'uri': 'jami:peer-1',
              'ringId': 'peer-1',
              'username': 'peer',
              'status': 'CONFIRMED',
              'isBlocked': false,
            },
          ];
        default:
          fail('Unexpected Jami method: ${call.method}');
      }
    });

    final session = JamiSession();
    await session.refresh();

    expect(session.runtime?.ready, isTrue);
    expect(session.activeAccountId, 'active-account');
    expect(session.conversations.single.uri, 'jami:peer-1');
    expect(session.contacts.single.username, 'peer');
    expect(session.isLoading, isFalse);

    session.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('channel creation syncs title and description through Jami', () async {
    const channel = MethodChannel('chat.haychat/jami');
    const created = {
      'uri': 'swarm:channel-123',
      'accountId': 'active-account',
      'isGroup': true,
      'title': 'HayChat Duyurular',
      'description': 'Topluluk duyuruları ve sohbet',
      'mode': 'INVITES_ONLY',
      'lastMessage': '',
      'lastMessageAt': 0,
    };
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'runtime.status':
          return {'ready': true, 'daemonRunning': true};
        case 'accounts.list':
          return [
            {
              'id': 'active-account',
              'alias': 'HayChat',
              'username': '',
              'isJami': true,
              'isSip': false,
              'enabled': true,
            },
          ];
        case 'conversations.list':
          return [created];
        case 'contacts.list':
        case 'messages.list':
          return <dynamic>[];
        case 'groups.create':
          expect(call.arguments, {
            'accountId': 'active-account',
            'members': ['jami:member-1', 'jami:member-2'],
            'title': 'HayChat Duyurular',
            'description': 'Topluluk duyuruları ve sohbet',
          });
          return created;
        default:
          fail('Unexpected Jami method: ${call.method}');
      }
    });

    final session = JamiSession();
    await session.refresh();
    final conversation = await session.createGroup(
      memberUris: ['jami:member-1', 'jami:member-2'],
      title: 'HayChat Duyurular',
      description: 'Topluluk duyuruları ve sohbet',
    );

    expect(conversation.isGroup, isTrue);
    expect(conversation.title, 'HayChat Duyurular');
    expect(conversation.description, 'Topluluk duyuruları ve sohbet');
    expect(session.conversations.single.title, 'HayChat Duyurular');

    session.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('session rejects a disabled or unknown account', () async {
    const channel = MethodChannel('chat.haychat/jami');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'runtime.status') {
        return {'ready': true, 'daemonRunning': true};
      }
      if (call.method == 'accounts.list') {
        return [
          {
            'id': 'disabled',
            'alias': 'Disabled',
            'username': '',
            'isJami': true,
            'isSip': false,
            'enabled': false,
          },
        ];
      }
      return <dynamic>[];
    });

    final session = JamiSession();
    await session.refresh();
    await expectLater(session.selectAccount('disabled'), throwsArgumentError);
    await expectLater(session.selectAccount('missing'), throwsArgumentError);
    session.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });
}
