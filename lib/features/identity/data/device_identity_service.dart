import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class VerifiedDeviceInvitation {
  const VerifiedDeviceInvitation({
    required this.deviceId,
    required this.publicKey,
    required this.createdAt,
  });

  final String deviceId;
  final String publicKey;
  final DateTime createdAt;
}

/// Signed QR invitation codec. It verifies identity ownership, but does not
/// itself establish a transport connection or encrypt chat messages.
class DeviceInvitationCodec {
  DeviceInvitationCodec._();

  static const _protocol = 'haychat-device-invite';
  static const _version = 1;
  static final _signer = Ed25519();

  static Future<String> create(SimpleKeyPair keyPair) async {
    final publicKey = await keyPair.extractPublicKey();
    final createdAt = DateTime.now().toUtc();
    final random = Random.secure();
    final nonce = base64UrlEncode(
      List<int>.generate(18, (_) => random.nextInt(256)),
    );
    final publicBytes = base64Encode(publicKey.bytes);
    final digest = await Sha256().hash(publicKey.bytes);
    final deviceId = base64UrlEncode(digest.bytes.take(16).toList());
    final payload = <String, Object>{
      'protocol': _protocol,
      'version': _version,
      'deviceId': deviceId,
      'publicKey': publicBytes,
      'createdAt': createdAt.toIso8601String(),
      'nonce': nonce,
    };
    final canonical = utf8.encode(jsonEncode(payload));
    final signature = await _signer.sign(canonical, keyPair: keyPair);
    return jsonEncode({
      'payload': payload,
      'signature': base64Encode(signature.bytes),
    });
  }

  static Future<VerifiedDeviceInvitation> verify(String encoded) async {
    try {
      final decoded = jsonDecode(encoded);
      if (decoded is! Map<String, dynamic> ||
          decoded['payload'] is! Map ||
          decoded['signature'] is! String) {
        throw const FormatException('Invalid device invitation');
      }
      final payload = Map<String, dynamic>.from(decoded['payload'] as Map);
      if (payload['protocol'] != _protocol || payload['version'] != _version) {
        throw const FormatException('Unsupported invitation version');
      }
      final publicBytes = base64Decode(_string(payload, 'publicKey'));
      final signatureBytes = base64Decode(decoded['signature'] as String);
      final publicKey = SimplePublicKey(
        publicBytes,
        type: KeyPairType.ed25519,
      );
      final digest = await Sha256().hash(publicBytes);
      final expectedId =
          base64UrlEncode(digest.bytes.take(16).toList());
      if (_string(payload, 'deviceId') != expectedId) {
        throw const FormatException('Device identity fingerprint mismatch');
      }
      final signature = Signature(signatureBytes, publicKey: publicKey);
      final canonical = utf8.encode(jsonEncode(payload));
      final valid = await _signer.verify(
        canonical,
        signature: signature,
      );
      if (!valid) throw const FormatException('Invalid invitation signature');
      return VerifiedDeviceInvitation(
        deviceId: expectedId,
        publicKey: base64Encode(publicBytes),
        createdAt: DateTime.parse(_string(payload, 'createdAt')).toUtc(),
      );
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('Malformed or invalid device invitation');
    }
  }

  static String _string(Map<String, dynamic> value, String key) {
    final item = value[key];
    if (item is! String || item.isEmpty) {
      throw const FormatException('Invalid device invitation fields');
    }
    return item;
  }
}

/// Keeps the Ed25519 signing key in OS-protected secure storage.
class DeviceIdentityService {
  DeviceIdentityService({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const _privateKeyKey = 'haychat.identity.ed25519.private.v1';
  static const _publicKeyKey = 'haychat.identity.ed25519.public.v1';
  final FlutterSecureStorage _storage;
  final Ed25519 _algorithm = Ed25519();

  Future<SimpleKeyPair> _loadOrCreateKeyPair() async {
    final privateEncoded = await _storage.read(key: _privateKeyKey);
    final publicEncoded = await _storage.read(key: _publicKeyKey);
    if (privateEncoded != null && publicEncoded != null) {
      final privateBytes = base64Decode(privateEncoded);
      final publicBytes = base64Decode(publicEncoded);
      return SimpleKeyPairData(
        privateBytes,
        publicKey: SimplePublicKey(publicBytes, type: KeyPairType.ed25519),
        type: KeyPairType.ed25519,
      );
    }
    final pair = await _algorithm.newKeyPair();
    final privateBytes = await pair.extractPrivateKeyBytes();
    final publicKey = await pair.extractPublicKey();
    await _storage.write(
      key: _privateKeyKey,
      value: base64Encode(privateBytes),
    );
    await _storage.write(
      key: _publicKeyKey,
      value: base64Encode(publicKey.bytes),
    );
    return pair;
  }

  Future<String> createQrInvitation() async {
    final pair = await _loadOrCreateKeyPair();
    return DeviceInvitationCodec.create(pair);
  }

  static const _trustedDevicesKey = 'haychat.identity.trusted_devices.v1';

  Future<List<TrustedDeviceIdentity>> getTrustedDevices() async {
    final encoded = await _storage.read(key: _trustedDevicesKey);
    if (encoded == null || encoded.isEmpty) {
      return const <TrustedDeviceIdentity>[];
    }
    final decoded = jsonDecode(encoded);
    if (decoded is! List) {
      throw const FormatException('Invalid trusted device store');
    }
    return List<TrustedDeviceIdentity>.unmodifiable(
      decoded.map((item) => TrustedDeviceIdentity.fromJson(
        Map<String, Object?>.from(item as Map),
      )),
    );
  }

  Future<void> trustDevice(VerifiedDeviceInvitation invitation) async {
    final publicBytes = base64Decode(invitation.publicKey);
    final digest = await Sha256().hash(publicBytes);
    final calculatedId = base64UrlEncode(digest.bytes.take(16).toList());
    if (calculatedId != invitation.deviceId) {
      throw const FormatException('Trusted device fingerprint mismatch');
    }
    final devices = (await getTrustedDevices()).toList();
    final existingIndex = devices.indexWhere(
      (item) => item.deviceId == invitation.deviceId,
    );
    final record = TrustedDeviceIdentity(
      deviceId: invitation.deviceId,
      publicKey: invitation.publicKey,
      trustedAt: DateTime.now().toUtc(),
    );
    if (existingIndex >= 0) {
      if (devices[existingIndex].publicKey != invitation.publicKey) {
        throw const FormatException('Device identity key changed');
      }
      devices[existingIndex] = record;
    } else {
      devices.add(record);
    }
    await _storage.write(
      key: _trustedDevicesKey,
      value: jsonEncode(devices.map((item) => item.toJson()).toList()),
    );
  }

  Future<void> revokeTrustedDevice(String deviceId) async {
    final devices = (await getTrustedDevices())
        .where((item) => item.deviceId != deviceId)
        .toList();
    await _storage.write(
      key: _trustedDevicesKey,
      value: jsonEncode(devices.map((item) => item.toJson()).toList()),
    );
  }

  Future<String> createSignedWebRtcSignal({
    required String role,
    required String sdp,
  }) async {
    final pair = await _loadOrCreateKeyPair();
    return SignedWebRtcSignalCodec.create(
      keyPair: pair,
      role: role,
      sdp: sdp,
    );
  }

  Future<VerifiedWebRtcSignal> verifyTrustedWebRtcSignal(
    String encoded, {
    required String expectedRole,
  }) async {
    try {
      if (encoded.length > 100000) {
        throw const FormatException('WebRTC signaling is too large');
      }
      final decoded = jsonDecode(encoded);
      if (decoded is! Map<String, dynamic> || decoded['payload'] is! Map) {
        throw const FormatException('Invalid WebRTC signaling envelope');
      }
      final payload = Map<String, dynamic>.from(decoded['payload'] as Map);
      final deviceId = payload['deviceId'];
      if (deviceId is! String || deviceId.isEmpty) {
        throw const FormatException('Missing remote device identity');
      }
      final trusted = await getTrustedDevices();
      final peer = trusted.where((item) => item.deviceId == deviceId);
      if (peer.length != 1) {
        throw const FormatException('Remote device is not trusted on this device');
      }
      final verified = await SignedWebRtcSignalCodec.verify(
        encoded,
        expectedDeviceId: peer.single.deviceId,
        expectedRole: expectedRole,
      );
      if (verified.publicKey != peer.single.publicKey) {
        throw const FormatException('Trusted device public key changed');
      }
      return verified;
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('Unable to verify trusted WebRTC peer');
    }
  }
}


class VerifiedWebRtcSignal {
  const VerifiedWebRtcSignal({
    required this.deviceId,
    required this.publicKey,
    required this.role,
    required this.sdp,
  });

  final String deviceId;
  final String publicKey;
  final String role;
  final String sdp;
}

/// Signs manual WebRTC signaling with the device's Ed25519 identity.
/// Verification also requires the fingerprint obtained from a separately
/// verified QR invitation; a valid signature alone does not establish trust.
class SignedWebRtcSignalCodec {
  SignedWebRtcSignalCodec._();

  static const _protocol = 'haychat-webrtc-signal';
  static const _version = 1;
  static final _signer = Ed25519();

  static Future<String> create({
    required SimpleKeyPair keyPair,
    required String role,
    required String sdp,
  }) async {
    if ((role != 'offer' && role != 'answer') ||
        sdp.isEmpty ||
        sdp.length > 65536) {
      throw const FormatException('Invalid WebRTC signaling data');
    }
    final publicKey = await keyPair.extractPublicKey();
    final digest = await Sha256().hash(publicKey.bytes);
    final deviceId = base64UrlEncode(digest.bytes.take(16).toList());
    final nonce = base64UrlEncode(
      List<int>.generate(18, (_) => Random.secure().nextInt(256)),
    );
    final payload = <String, Object>{
      'protocol': _protocol,
      'version': _version,
      'role': role,
      'deviceId': deviceId,
      'publicKey': base64Encode(publicKey.bytes),
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'nonce': nonce,
      'sdp': sdp,
    };
    final signature = await _signer.sign(
      utf8.encode(jsonEncode(payload)),
      keyPair: keyPair,
    );
    return jsonEncode({
      'payload': payload,
      'signature': base64Encode(signature.bytes),
    });
  }

  static Future<VerifiedWebRtcSignal> verify(
    String encoded, {
    required String expectedDeviceId,
    required String expectedRole,
  }) async {
    try {
      if (encoded.length > 100000 ||
          (expectedRole != 'offer' && expectedRole != 'answer') ||
          expectedDeviceId.isEmpty) {
        throw const FormatException('Invalid WebRTC signaling data');
      }
      final decoded = jsonDecode(encoded);
      if (decoded is! Map<String, dynamic> ||
          decoded['payload'] is! Map ||
          decoded['signature'] is! String) {
        throw const FormatException('Invalid WebRTC signaling envelope');
      }
      final payload = Map<String, dynamic>.from(decoded['payload'] as Map);
      if (payload['protocol'] != _protocol ||
          payload['version'] != _version ||
          payload['role'] != expectedRole ||
          payload['sdp'] is! String ||
          (payload['sdp'] as String).isEmpty ||
          (payload['sdp'] as String).length > 65536) {
        throw const FormatException('Unsupported or invalid signaling payload');
      }
      final publicBytes = base64Decode(_readString(payload, 'publicKey'));
      final publicKey = SimplePublicKey(
        publicBytes,
        type: KeyPairType.ed25519,
      );
      final digest = await Sha256().hash(publicBytes);
      final actualDeviceId =
          base64UrlEncode(digest.bytes.take(16).toList());
      if (actualDeviceId != expectedDeviceId ||
          _readString(payload, 'deviceId') != actualDeviceId) {
        throw const FormatException('Remote device fingerprint mismatch');
      }
      final createdAt = DateTime.parse(_readString(payload, 'createdAt')).toUtc();
      final age = DateTime.now().toUtc().difference(createdAt);
      if (age > const Duration(minutes: 10) ||
          age < const Duration(minutes: -2)) {
        throw const FormatException('WebRTC signaling has expired');
      }
      _readString(payload, 'nonce');
      final signature = Signature(
        base64Decode(decoded['signature'] as String),
        publicKey: publicKey,
      );
      final valid = await _signer.verify(
        utf8.encode(jsonEncode(payload)),
        signature: signature,
      );
      if (!valid) throw const FormatException('Invalid signaling signature');
      return VerifiedWebRtcSignal(
        deviceId: actualDeviceId,
        publicKey: base64Encode(publicBytes),
        role: expectedRole,
        sdp: payload['sdp'] as String,
      );
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('Malformed or invalid WebRTC signaling');
    }
  }

  static String _readString(Map<String, dynamic> map, String key) {
    final value = map[key];
    if (value is! String || value.isEmpty) {
      throw const FormatException('Missing signaling field');
    }
    return value;
  }
}


class TrustedDeviceIdentity {
  const TrustedDeviceIdentity({
    required this.deviceId,
    required this.publicKey,
    required this.trustedAt,
  });

  final String deviceId;
  final String publicKey;
  final DateTime trustedAt;

  Map<String, Object?> toJson() => {
    'deviceId': deviceId,
    'publicKey': publicKey,
    'trustedAt': trustedAt.toUtc().toIso8601String(),
  };

  factory TrustedDeviceIdentity.fromJson(Map<String, Object?> json) {
    final deviceId = json['deviceId'];
    final publicKey = json['publicKey'];
    final trustedAt = json['trustedAt'];
    if (deviceId is! String || deviceId.isEmpty ||
        publicKey is! String || publicKey.isEmpty ||
        trustedAt is! String) {
      throw const FormatException('Invalid trusted device record');
    }
    return TrustedDeviceIdentity(
      deviceId: deviceId,
      publicKey: publicKey,
      trustedAt: DateTime.parse(trustedAt).toUtc(),
    );
  }
}
