# Encrypted backup envelope v1

## Status

Implemented as a cryptographic format primitive in the Flutter client. It is not
yet wired to the app's message database, attachment store, export/import screen,
or cloud-provider adapters. Do not describe the app as having a complete backup
and restore feature until those integrations and device-level tests exist.

## Format

The envelope is UTF-8 JSON with the following fixed fields:

- format: `haychat-encrypted-backup`
- version: `1`
- KDF: PBKDF2-HMAC-SHA256, 310,000 iterations, 256-bit output
- cipher: AES-256-GCM
- salt: 16 random bytes from the platform secure random generator
- nonce: 12 random bytes
- ciphertext and 128-bit authentication tag: Base64

A fixed format-specific associated-data value is authenticated by AES-GCM.
The KDF parameters are fixed by the version; readers reject unknown values
rather than trusting attacker-controlled iteration counts.

## Security and recovery

- The passphrase is never written into the envelope.
- The same passphrase and salt derive the encryption key during restore.
- Wrong passphrases and modified ciphertext/tag fail authentication.
- The passphrase must contain at least 12 non-whitespace characters.
- Losing the passphrase means the encrypted archive cannot be recovered.

## Important remaining work

1. Define a complete portable payload manifest and schema migrations.
2. Export messages, conversations, settings and attachment blobs consistently.
3. Add a user-visible local export/import flow with restore preview.
4. Add integrity, truncation, oversized-file and interrupted-export tests.
5. Add provider adapters only after local export/restore is reliable.
6. Complete an independent cryptographic and mobile security review before
   production use. PBKDF2 is the v1 compatibility choice; evaluate a memory-hard
   KDF such as Argon2id for a future version with explicit format versioning.
