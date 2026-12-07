# HayChat

HayChat is an Android-first Flutter messaging application with a Turkish-first interface. The product direction is **P2P-first and offline-first**: direct encrypted device-to-device messaging is the preferred path, while discovery, NAT traversal, relay, push and backup services remain optional helpers.

## Architecture and product requirements

- [P2P-first architecture](docs/P2P_FIRST_ARCHITECTURE.md): direct communication, honest infrastructure limits, security, Android lifecycle and migration plan.
- [Privacy, backup and UX specification](docs/PRODUCT_PRIVACY_BACKUP_UX_SPEC.md): user-controlled encrypted backups, cloud/local provider choices, privacy baseline, messaging, channels, communities and experience requirements.

The design does not claim that a global messenger can guarantee username discovery, delivery while all recipient devices are offline, and instant Android background notifications with literally zero infrastructure. Core direct chats should work without the HayChat Go server or PostgreSQL when peers can establish a direct connection. Optional relays/mailboxes may carry ciphertext only and must be clearly identified.

Backups are designed to be portable and user-controlled: local encrypted archive, Google Drive, OneDrive, Dropbox, WebDAV/Nextcloud and future adapters. These are product targets, not claims that every connector is already implemented. Local encrypted export/import comes first; cloud integrations are added after provider OAuth, security and restore tests.

## Current repository state

- Responsive Flutter navigation and local prototype chat UI.
- Chat domain models and an in-memory preview repository; preview messages are not delivered to another device.
- Existing Go/PostgreSQL backend foundations and Oracle deployment preparation are experimental/optional and are not prerequisites for the P2P core.
- Local conversations and messages are persisted as authenticated ciphertext; the data key is held in Android secure storage. This is at-rest protection, not end-to-end encryption.
- Manual local backup/export and restore are connected to the encrypted chat repository. The archive uses a versioned AES-256-GCM envelope and a user recovery passphrase. Attachments and most app settings are not yet included.
- Ed25519 device identities and signed QR invitations are implemented with signature/fingerprint verification. The QR flow does not yet establish a peer connection; users must compare fingerprints out-of-band.
- A diagnostic direct WebRTC data-channel prototype supports manual SDP offer/answer exchange and test text. It is not connected to chat delivery and must not carry private content until identity-bound app-level E2EE is implemented.
- QR invitations and WebRTC sessions are not yet cryptographically bound to one another. Peer discovery, TURN fallback, store-and-forward, calls and reliable background notifications are **not yet implemented**.
- Local backup export uses the Android system document picker; a cloud storage app can be selected if it exposes a document provider on that device. Dedicated Google Drive, OneDrive, Dropbox and WebDAV/Nextcloud API adapters and scheduled sync are **not yet implemented**.

## Open-source license

HayChat's own source code is released under the **Apache License 2.0**. Third-party dependencies retain their own licences; review compatibility and preserve required notices before adoption.

## Build locally

Install Flutter stable and run:

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

## Security and configuration

Never commit private keys, signing keys, tokens or service credentials. Android background execution and silent APK installation are constrained by the platform; updates must use a user-approved, platform-supported flow.
