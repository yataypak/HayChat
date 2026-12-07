import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

/// Versioned, password-encrypted backup envelope.
///
/// This is a format/cryptography primitive only. It does not yet export the
/// app database, attachments, cloud-provider tokens, or device identity keys.
class EncryptedBackupEnvelope {
  EncryptedBackupEnvelope._();

  static const formatName = 'haychat-encrypted-backup';
  static const formatVersion = 1;
  static const _kdfName = 'PBKDF2-HMAC-SHA256';
  static const _cipherName = 'AES-256-GCM';
  static const _iterations = 310000;
  static const _saltLength = 16;
  static const _nonceLength = 12;
  static const _keyLength = 256;
  static const _minimumPassphraseLength = 12;
  static const List<int> _aad = [0x48, 0x41, 0x59, 0x43, 0x48, 0x41, 0x54, 0x01];

  static final _cipher = AesGcm.with256bits();
  static final _kdf = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: _iterations,
    bits: _keyLength,
  );

  /// Encrypts arbitrary backup bytes into a portable UTF-8 JSON envelope.
  ///
  /// Callers should pass a complete, versioned backup payload, not raw
  /// individual message fragments.
  static Future<List<int>> seal({
    required List<int> plaintext,
    required String passphrase,
  }) async {
    _validatePassphrase(passphrase);
    final random = Random.secure();
    final salt = List<int>.generate(_saltLength, (_) => random.nextInt(256));
    final nonce = List<int>.generate(_nonceLength, (_) => random.nextInt(256));
    final key = await _deriveKey(passphrase, salt);
    final box = await _cipher.encrypt(
      plaintext,
      secretKey: key,
      nonce: nonce,
      aad: _aad,
    );

    final envelope = <String, Object>{
      'format': formatName,
      'version': formatVersion,
      'kdf': _kdfName,
      'iterations': _iterations,
      'cipher': _cipherName,
      'salt': base64Encode(salt),
      'nonce': base64Encode(nonce),
      'ciphertext': base64Encode(box.cipherText),
      'mac': base64Encode(box.mac.bytes),
    };
    return utf8.encode(jsonEncode(envelope));
  }

  /// Authenticates and decrypts a backup envelope.
  ///
  /// Unsupported versions/algorithms and authentication failures are rejected.
  static Future<List<int>> open({
    required List<int> envelopeBytes,
    required String passphrase,
  }) async {
    _validatePassphrase(passphrase);

    final Map<String, dynamic> envelope;
    try {
      final decoded = jsonDecode(utf8.decode(envelopeBytes));
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Invalid backup envelope');
      }
      envelope = decoded;
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('Invalid backup envelope');
    }

    if (envelope['format'] != formatName ||
        envelope['version'] != formatVersion ||
        envelope['kdf'] != _kdfName ||
        envelope['iterations'] != _iterations ||
        envelope['cipher'] != _cipherName) {
      throw const FormatException('Unsupported backup format or algorithm');
    }

    try {
      final salt = base64Decode(_requiredString(envelope, 'salt'));
      final nonce = base64Decode(_requiredString(envelope, 'nonce'));
      final ciphertext = base64Decode(_requiredString(envelope, 'ciphertext'));
      final mac = base64Decode(_requiredString(envelope, 'mac'));
      if (salt.length != _saltLength ||
          nonce.length != _nonceLength ||
          mac.length != 16) {
        throw const FormatException('Invalid backup envelope fields');
      }

      final key = await _deriveKey(passphrase, salt);
      final cleartext = await _cipher.decrypt(
        SecretBox(ciphertext, nonce: nonce, mac: Mac(mac)),
        secretKey: key,
        aad: _aad,
      );
      return cleartext;
    } on SecretBoxAuthenticationError {
      throw const FormatException(
        'Backup authentication failed: incorrect passphrase or modified file',
      );
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('Invalid or corrupted backup envelope');
    }
  }

  static Future<SecretKey> _deriveKey(String passphrase, List<int> salt) {
    return _kdf.deriveKey(
      secretKey: SecretKey(utf8.encode(passphrase)),
      nonce: salt,
    );
  }

  static String _requiredString(Map<String, dynamic> map, String key) {
    final value = map[key];
    if (value is! String || value.isEmpty) {
      throw const FormatException('Invalid backup envelope fields');
    }
    return value;
  }

  static void _validatePassphrase(String passphrase) {
    if (passphrase.trim().length < _minimumPassphraseLength) {
      throw ArgumentError.value(
        passphrase,
        'passphrase',
        'Recovery passphrase must contain at least 12 characters',
      );
    }
  }
}
