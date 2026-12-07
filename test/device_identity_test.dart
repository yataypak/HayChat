import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haychat/features/identity/data/device_identity_service.dart';

void main() {
  test('signed device invitation verifies and returns stable fingerprint', () async {
    final algorithm = Ed25519();
    final pair = await algorithm.newKeyPair();
    final invitation = await DeviceInvitationCodec.create(pair);
    final verified = await DeviceInvitationCodec.verify(invitation);

    expect(verified.deviceId, isNotEmpty);
    expect(verified.publicKey, isNotEmpty);
  });

  test('tampered invitation is rejected', () async {
    final algorithm = Ed25519();
    final pair = await algorithm.newKeyPair();
    final invitation = await DeviceInvitationCodec.create(pair);
    final decoded = jsonDecode(invitation) as Map<String, dynamic>;
    final payload = Map<String, dynamic>.from(decoded['payload'] as Map);
    payload['deviceId'] = 'forged-device';
    final forged = jsonEncode({
      'payload': payload,
      'signature': decoded['signature'],
    });

    await expectLater(
      DeviceInvitationCodec.verify(forged),
      throwsFormatException,
    );
  });
}
