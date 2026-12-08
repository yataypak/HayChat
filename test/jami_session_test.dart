import 'dart:async';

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


  test('adding channel members trims and deduplicates Jami identities', () async {
    const channel = MethodChannel('chat.haychat/jami');
    var conversationRefreshes = 0;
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
          conversationRefreshes++;
          return [
            {
              'uri': 'swarm:channel-123',
              'accountId': 'active-account',
              'isGroup': true,
              'title': 'HayChat Duyurular',
              'description': '',
              'mode': 'INVITES_ONLY',
              'lastMessage': '',
              'lastMessageAt': 0,
            },
          ];
        case 'contacts.list':
          return <dynamic>[];
        case 'groups.addMembers':
          expect(call.arguments, {
            'accountId': 'active-account',
            'conversationUri': 'swarm:channel-123',
            'members': ['jami:member-1', 'jami:member-2'],
          });
          return true;
        default:
          fail('Unexpected Jami method: ${call.method}');
      }
    });

    final session = JamiSession();
    await session.refresh();
    await session.addChannelMembers(
      conversationUri: 'swarm:channel-123',
      memberUris: [
        ' jami:member-1 ',
        'jami:member-2',
        'jami:member-1',
        '',
      ],
    );

    expect(conversationRefreshes, 2);
    expect(session.conversations.single.title, 'HayChat Duyurular');

    session.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });


  test('channel profile edits are validated and synced through Jami', () async {
    const channel = MethodChannel('chat.haychat/jami');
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
          return [
            {
              'uri': 'swarm:channel-123',
              'accountId': 'active-account',
              'isGroup': true,
              'title': 'Yeni Kanal Adı',
              'description': 'Yeni açıklama',
              'mode': 'INVITES_ONLY',
              'lastMessage': '',
              'lastMessageAt': 0,
            },
          ];
        case 'contacts.list':
          return <dynamic>[];
        case 'groups.updateProfile':
          expect(call.arguments, {
            'accountId': 'active-account',
            'conversationUri': 'swarm:channel-123',
            'title': 'Yeni Kanal Adı',
            'description': 'Yeni açıklama',
          });
          return true;
        default:
          fail('Unexpected Jami method: ${call.method}');
      }
    });

    final session = JamiSession();
    await session.refresh();
    await expectLater(
      session.updateChannelProfile(
        conversationUri: 'swarm:channel-123',
        title: '   ',
      ),
      throwsArgumentError,
    );
    await session.updateChannelProfile(
      conversationUri: 'swarm:channel-123',
      title: ' Yeni Kanal Adı ',
      description: ' Yeni açıklama ',
    );

    expect(session.conversations.single.title, 'Yeni Kanal Adı');
    expect(session.conversations.single.description, 'Yeni açıklama');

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
  test('older conversation history cannot replace a newer selection', () async {
    const channel = MethodChannel('chat.haychat/jami');
    final firstHistory = Completer<List<dynamic>>();
    final secondHistory = Completer<List<dynamic>>();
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
        case 'contacts.list':
          return <dynamic>[];
        case 'messages.list':
          final uri = (call.arguments as Map)['conversationUri'];
          if (uri == 'jami:first') return firstHistory.future;
          if (uri == 'jami:second') return secondHistory.future;
          fail('Unexpected conversation: $uri');
        default:
          fail('Unexpected Jami method: ${call.method}');
      }
    });

    final session = JamiSession();
    await session.refresh();
    final firstLoad = session.loadMessages('jami:first');
    final secondLoad = session.loadMessages('jami:second');

    secondHistory.complete([
      {
        'id': 'second-message',
        'author': 'peer-2',
        'text': 'Yeni konuşma',
        'timestamp': 1730000002,
        'incoming': true,
      },
    ]);
    await secondLoad;
    firstHistory.complete([
      {
        'id': 'first-message',
        'author': 'peer-1',
        'text': 'Eski konuşma',
        'timestamp': 1730000001,
        'incoming': true,
      },
    ]);
    await firstLoad;

    expect(session.activeConversationUri, 'jami:second');
    expect(session.messagesFor('jami:second').single.text, 'Yeni konuşma');
    expect(session.messagesFor('jami:first'), isEmpty);

    session.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

}
