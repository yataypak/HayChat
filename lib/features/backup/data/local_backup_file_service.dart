import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import 'encrypted_backup_envelope.dart';

/// User-mediated local archive import/export. No network/cloud access.
class LocalBackupFileService {
  LocalBackupFileService({FilePicker? picker}) : _picker = picker ?? FilePicker.platform;

  final FilePicker _picker;

  Future<bool> exportEncrypted({
    required List<int> payload,
    required String passphrase,
  }) async {
    final encrypted = await EncryptedBackupEnvelope.seal(
      plaintext: payload,
      passphrase: passphrase,
    );
    final path = await _picker.saveFile(
      dialogTitle: 'HayChat yedeğini kaydet',
      fileName: 'haychat-backup.hcb',
      type: FileType.custom,
      allowedExtensions: const ['hcb'],
      bytes: Uint8List.fromList(encrypted),
    );
    return path != null;
  }

  Future<List<int>?> importEncrypted({
    required String passphrase,
  }) async {
    final result = await _picker.pickFiles(
      dialogTitle: 'HayChat yedeğini seç',
      type: FileType.custom,
      allowedExtensions: const ['hcb'],
      withData: true,
      allowMultiple: false,
    );
    if (result == null || result.files.isEmpty) return null;
    if (result.files.single.size > 256 * 1024 * 1024) {
      throw const FormatException('Yedek dosyası 256 MB sınırını aşıyor');
    }
    final bytes = result.files.single.bytes;
    if (bytes == null) {
      throw const FormatException('Yedek dosyası okunamadı');
    }
    return EncryptedBackupEnvelope.open(
      envelopeBytes: bytes,
      passphrase: passphrase,
    );
  }
}
