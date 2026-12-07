# Encrypted backup envelope v1

## Implementation status

The Flutter client now has a local encrypted file export/import flow:

- The encrypted chat repository exports conversation and message snapshots.
- A versioned logical payload stores conversations, messages, and selected app settings.
- The payload is encrypted before the user saves a `.hcb` file.
- Restore authenticates/decrypts the file, parses and validates its records, shows a replacement preview, and requires explicit confirmation before replacing local chat records.
- The restore path rejects duplicate conversation/message IDs, orphan messages, unsupported schema versions, malformed records, and payloads over 256 MiB.

This is a local file backup, not cloud synchronization. It is not yet a complete device migration archive.

## Envelope format

The envelope is UTF-8 JSON with fixed fields:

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

## Payload scope and limitations

Included:
- Conversation records and metadata
- Message records, text, reply references, edits, reactions, and attachment metadata
- Selected settings currently supplied by the settings screen (theme mode)

Not included yet:
- Actual image, audio, video, and file attachment bytes
- Account credentials, device private identity keys, and active sessions
- Provider tokens or cloud backup integrations
- Incremental/differential backup history

A restored attachment may therefore have metadata without its underlying file.
The UI must not describe this as a complete media backup.

## Security and recovery

- The passphrase is never written into the envelope.
- The same passphrase and salt derive the encryption key during restore.
- Wrong passphrases and modified ciphertext/tag fail authentication.
- The passphrase must contain at least 12 non-whitespace characters.
- Losing the passphrase means the encrypted archive cannot be recovered.
- Import is limited to 256 MiB and restore requires user confirmation.

## Remaining work before production

1. Include attachment blobs in a manifest with per-file hashes and size limits.
2. Add transactional restore/rollback and a restore-to-new-profile option.
3. Add interrupted-write, truncation, corrupted-payload, and device-level round-trip tests.
4. Add OS-backed provider adapters (WebDAV/Nextcloud, Drive, Dropbox, OneDrive) only after local archives are robust.
5. Complete independent cryptographic and mobile security review.
6. Consider a memory-hard KDF such as Argon2id for a future explicitly versioned envelope.
