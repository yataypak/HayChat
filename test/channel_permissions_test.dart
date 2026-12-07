// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/utils/channel_permissions.dart';
import 'package:fluffychat/utils/matrix_live_kit_calls/matrix_live_kit_call_member.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Channel permission presets', () {
    test('announcement channels allow reactions but restrict publishing', () {
      final permissions = channelPowerLevelOverride(
        announcement: true,
        publicChannel: false,
      );

      expect(permissions?['events_default'], 50);
      expect(permissions?['state_default'], 50);
      expect(
        permissions?['events'],
        {
          'm.room.message': 50,
          'm.room.encrypted': 50,
          'm.reaction': 0,
        },
      );
    });

    test('public discussion channels use the normal public preset', () {
      expect(
        channelPowerLevelOverride(
          announcement: false,
          publicChannel: true,
        ),
        isNull,
      );
    });

    test('private discussion channels retain call-event restriction', () {
      final permissions = channelPowerLevelOverride(
        announcement: false,
        publicChannel: false,
      );

      expect(
        permissions?['events'],
        {MatrixRtcCallMember.eventType: 0},
      );
    });
  });
}
