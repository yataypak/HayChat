import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:haychat/features/backup/data/encrypted_backup_envelope.dart';

void main() {
  const passphrase = 'correct horse battery staple';

  group('EncryptedBackupEnvelope', () {
    test('encrypts and restores bytes without exposing plaintext', () async {
      final payload = utf8.encode('HayChat backup payload v1');

      final sealed = await EncryptedBackupEnvelope.seal(
        plaintext: payload,
        passphrase: passphrase,
      );

      expect(utf8.decode(sealed), isNot(contains('HayChat backup payload v1')));
      final restored = await EncryptedBackupEnvelope.open(
        envelopeBytes: sealed,
        passphrase: passphrase,
      );
      expect(restored, payload);
    });

    test('rejects an incorrect recovery passphrase', () async {
      final sealed = await EncryptedBackupEnvelope.seal(
        plaintext: utf8.encode('private messages'),
        passphrase: passphrase,
      );

      await expectLater(
        EncryptedBackupEnvelope.open(
          envelopeBytes: sealed,
          passphrase: 'this is another passphrase',
        ),
        throwsFormatException,
      );
    });

    test('rejects a modified authentication tag', () async {
      final sealed = await EncryptedBackupEnvelope.seal(
        plaintext: utf8.encode('private messages'),
        passphrase: passphrase,
      );
      final envelope = jsonDecode(utf8.decode(sealed)) as Map<String, dynamic>;
      envelope['mac'] = base64Encode(List<int>.filled(16, 0));

      await expectLater(
        EncryptedBackupEnvelope.open(
          envelopeBytes: utf8.encode(jsonEncode(envelope)),
          passphrase: passphrase,
        ),
        throwsFormatException,
      );
    });

    test('requires a strong recovery passphrase', () async {
      await expectLater(
        EncryptedBackupEnvelope.seal(
          plaintext: const [],
          passphrase: 'short',
        ),
        throwsArgumentError,
      );
    });
  });
}
