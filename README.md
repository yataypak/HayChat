# HayChat

HayChat is an Android-first Flutter messaging application prototype with a Turkish-first interface. The repository is being expanded in staged, testable releases.

## Current repository state

- Responsive Flutter navigation for Chats, Communities, Discover and Settings.
- Interactive local settings foundation: theme mode, privacy preferences, notifications, data usage and accessibility.
- Sample conversations now open an interactive local preview thread; messages remain in memory for the current app session and are not delivered to another device.
- Chat domain models, serialization, repository contract and a preview repository are implemented under `lib/features/chat/`.
- A draft WebSocket/API contract is documented in [docs/REALTIME_API.md](docs/REALTIME_API.md).
- A Go API in `server/` now connects to PostgreSQL and provides phone OTP, account authentication, refresh-token rotation, device revocation, authenticated conversation listing, encrypted-message history and idempotent message submission with transactional per-device outbox rows. See [docs/BACKEND_STATUS.md](docs/BACKEND_STATUS.md).
- Message records store ciphertext and encrypted headers rather than plaintext bodies. The Flutter client still uses a preview-only chat repository; WebSocket delivery, the outbox worker and client-side E2EE are not yet integrated.
- Real authentication and encrypted-message REST persistence are implemented in the backend. The Flutter client is not yet connected to them; real-time WebSocket delivery, client-side end-to-end encryption, push notifications, media storage and WebRTC calling remain **not yet implemented**.

## Open-source license

HayChat is released under the **Apache License 2.0**. You may use, modify, distribute and commercially use the project under the terms of that license. See [LICENSE](LICENSE).

Third-party packages and assets retain their own licenses. Their required copyright, attribution and NOTICE information must be preserved. Review each dependency before adding it; the project's license does not automatically relicense third-party components.

## Contributions

Contributions are welcome. Please open an issue before large architectural changes. Pull requests should include tests where practical, explain security implications, and document new third-party dependencies and their licenses.

## Product and engineering roadmap

See [docs/PRODUCT_ROADMAP.md](docs/PRODUCT_ROADMAP.md) for the planned full feature set, security principles, architecture and release milestones.

## Build locally

Install Flutter stable and run:

```bash
flutter create . --platforms=android --org com.haychat.app
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

## Android APK

Every push to `main` triggers the **Build Android APK** GitHub Actions workflow. The release APK is uploaded as the `haychat-android-release` workflow artifact. Changes under `server/` also trigger the Go API CI workflow (tests, vet and build).

## Security and configuration

Firebase/push credentials, backend secrets, TURN credentials, signing keys and production endpoints must be configured through secure CI secrets or a protected environment. Never commit private keys or service-account files.

Android does not permit an ordinary app to silently replace its own APK. Updates will use Google Play In-App Updates or a signature-verified, user-approved Android Package Installer flow. Silent installation is limited to appropriately managed Device Owner/MDM deployments.
