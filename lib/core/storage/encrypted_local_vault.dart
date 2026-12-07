import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

/// Device-local encrypted storage.
///
/// The AES key is kept in Android Keystore-backed secure storage; only
/// authenticated ciphertext is written to the app documents directory.
class EncryptedLocalVault {
  EncryptedLocalVault({
    FlutterSecureStorage? secureStorage,
    Directory? directory,
  })  : _secureStorage = secureStorage ?? const FlutterSecureStorage(),
        _directoryOverride = directory;

  static const _keyName = 'haychat.local_vault.key.v1';
  static const _format = 'haychat-local-vault';
  static const _version = 1;
  static const List<int> _aad = [0x48, 0x43, 0x4C, 0x56, 0x01];

  final FlutterSecureStorage _secureStorage;
  final Directory? _directoryOverride;
  final AesGcm _cipher = AesGcm.with256bits();

  Future<Directory> _directory() async {
    final directory = _directoryOverride ?? await getApplicationSupportDirectory();
    await directory.create(recursive: true);
    return directory;
  }

  Future<SecretKey> _key({bool create = true}) async {
    final encoded = await _secureStorage.read(key: _keyName);
    if (encoded != null) {
      final bytes = base64Decode(encoded);
      if (bytes.length != 32) {
        throw const FormatException('Invalid local vault key');
      }
      return SecretKey(bytes);
    }
    if (!create) throw StateError('Local vault has not been initialized');
    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    await _secureStorage.write(key: _keyName, value: base64Encode(bytes));
    return SecretKey(bytes);
  }

  Future<File> _file(String name) async {
    if (!RegExp(r'^[a-zA-Z0-9_-]{1,64}$').hasMatch(name)) {
      throw ArgumentError.value(name, 'name', 'Invalid vault record name');
    }
    return File('${(await _directory()).path}/$name.hcv');
  }

  Future<void> write(String name, List<int> plaintext) async {
    final random = Random.secure();
    final nonce = List<int>.generate(12, (_) => random.nextInt(256));
    final box = await _cipher.encrypt(
      plaintext,
      secretKey: await _key(),
      nonce: nonce,
      aad: _aad,
    );
    final envelope = utf8.encode(jsonEncode({
      'format': _format,
      'version': _version,
      'nonce': base64Encode(nonce),
      'ciphertext': base64Encode(box.cipherText),
      'mac': base64Encode(box.mac.bytes),
    }));
    final target = await _file(name);
    final temporary = File('${target.path}.tmp');
    await temporary.writeAsBytes(envelope, flush: true);
    if (await target.exists()) await target.delete();
    await temporary.rename(target.path);
  }

  Future<List<int>?> read(String name) async {
    final target = await _file(name);
    if (!await target.exists()) return null;
    final Map<String, dynamic> envelope;
    try {
      final decoded = jsonDecode(await target.readAsString());
      if (decoded is! Map<String, dynamic> ||
          decoded['format'] != _format ||
          decoded['version'] != _version) {
        throw const FormatException('Unsupported local vault format');
      }
      envelope = decoded;
      final nonce = base64Decode(_required(envelope, 'nonce'));
      final ciphertext = base64Decode(_required(envelope, 'ciphertext'));
      final mac = base64Decode(_required(envelope, 'mac'));
      if (nonce.length != 12 || mac.length != 16) {
        throw const FormatException('Invalid local vault envelope');
      }
      return await _cipher.decrypt(
        SecretBox(ciphertext, nonce: nonce, mac: Mac(mac)),
        secretKey: await _key(create: false),
        aad: _aad,
      );
    } on SecretBoxAuthenticationError {
      throw const FormatException('Local vault authentication failed');
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('Local vault record is corrupt');
    }
  }

  Future<void> delete(String name) async {
    final target = await _file(name);
    if (await target.exists()) await target.delete();
  }

  static String _required(Map<String, dynamic> map, String key) {
    final value = map[key];
    if (value is! String || value.isEmpty) {
      throw const FormatException('Invalid local vault envelope');
    }
    return value;
  }
}
