# HayChat

HayChat is an Android-first Flutter messaging application with a Turkish-first interface. The product direction is **P2P-first and offline-first**: direct encrypted device-to-device messaging is the preferred path, while discovery, NAT traversal, relay, push and backup services remain optional helpers.

## Architecture decision

See [docs/P2P_FIRST_ARCHITECTURE.md](docs/P2P_FIRST_ARCHITECTURE.md) for the accepted target architecture, its honest infrastructure limitations, security model, migration plan and acceptance criteria.

The design does not claim that a global messenger can guarantee username discovery, delivery while all recipient devices are offline, and instant Android background notifications with literally zero infrastructure. Core direct chats should work without the HayChat Go server or PostgreSQL when peers can establish a direct connection. Optional relays/mailboxes may carry ciphertext only and must be clearly identified.

## Current repository state

- Responsive Flutter navigation and local prototype chat UI.
- Chat domain models and an in-memory preview repository; preview messages are not delivered to another device.
- Existing Go/PostgreSQL backend foundations and Oracle deployment preparation are experimental/optional and are not prerequisites for the P2P core.
- Direct peer-to-peer transport, production E2EE, persistent encrypted storage, peer discovery, calls and reliable background notifications are **not yet implemented**.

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
