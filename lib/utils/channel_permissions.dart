// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/utils/matrix_live_kit_calls/matrix_live_kit_call_member.dart';

/// Returns the Matrix power-level overrides for a newly created channel.
Map<String, dynamic>? channelPowerLevelOverride({
  required bool announcement,
  required bool publicChannel,
}) {
  if (announcement) {
    return {
      // Ordinary members can read and react, but cannot publish messages.
      'events_default': 50,
      'state_default': 50,
      'events': {
        'm.room.message': 50,
        'm.room.encrypted': 50,
        'm.reaction': 0,
      },
    };
  }

  if (publicChannel) return null;

  return {
    'events': {MatrixRtcCallMember.eventType: 0},
  };
}
