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

  test('signed WebRTC signaling verifies only for the expected device', () async {
    final algorithm = Ed25519();
    final pair = await algorithm.newKeyPair();
    final publicKey = await pair.extractPublicKey();
    final digest = await Sha256().hash(publicKey.bytes);
    final deviceId = base64UrlEncode(digest.bytes.take(16).toList());
    final signal = await SignedWebRtcSignalCodec.create(
      keyPair: pair,
      role: 'offer',
      sdp: 'v=0\\r\\no=test',
    );

    final verified = await SignedWebRtcSignalCodec.verify(
      signal,
      expectedDeviceId: deviceId,
      expectedRole: 'offer',
    );
    expect(verified.deviceId, deviceId);
    expect(verified.sdp, 'v=0\\r\\no=test');

    await expectLater(
      SignedWebRtcSignalCodec.verify(
        signal,
        expectedDeviceId: 'another-device',
        expectedRole: 'offer',
      ),
      throwsFormatException,
    );
  });

  test('tampered WebRTC signaling is rejected', () async {
    final pair = await Ed25519().newKeyPair();
    final publicKey = await pair.extractPublicKey();
    final digest = await Sha256().hash(publicKey.bytes);
    final deviceId = base64UrlEncode(digest.bytes.take(16).toList());
    final signal = await SignedWebRtcSignalCodec.create(
      keyPair: pair,
      role: 'answer',
      sdp: 'v=0\\r\\no=original',
    );
    final decoded = jsonDecode(signal) as Map<String, dynamic>;
    final payload = Map<String, dynamic>.from(decoded['payload'] as Map);
    payload['sdp'] = 'v=0\\r\\no=modified';
    final forged = jsonEncode({
      'payload': payload,
      'signature': decoded['signature'],
    });

    await expectLater(
      SignedWebRtcSignalCodec.verify(
        forged,
        expectedDeviceId: deviceId,
        expectedRole: 'answer',
      ),
      throwsFormatException,
    );
  });

}
