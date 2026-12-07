# HayChat

HayChat is an Android-first Flutter messaging application prototype with a Turkish-first interface. The repository is being expanded in staged, testable releases.

## Current repository state

- Responsive Flutter navigation for Chats, Communities, Discover and Settings.
- Interactive local settings foundation: theme mode, privacy preferences, notifications, data usage and accessibility.
- Sample conversations now open an interactive local preview thread; messages remain in memory for the current app session and are not delivered to another device.
- Chat domain models, serialization, repository contract and a preview repository are implemented under `lib/features/chat/`.
- A draft WebSocket/API contract is documented in [docs/REALTIME_API.md](docs/REALTIME_API.md).
- A dependency-free Go API foundation now lives in `server/`, with liveness, explicit not-ready status until storage exists, graceful shutdown, HTTP hardening headers and unit tests. See [docs/BACKEND_STATUS.md](docs/BACKEND_STATUS.md).
- An initial PostgreSQL schema now defines accounts, devices, conversations, membership, ciphertext-only message records, per-device durable outbox rows and hashed refresh sessions. Local PostgreSQL setup is documented in [server/migrations/README.md](server/migrations/README.md); the API is not connected to this database yet.
- Argon2id password hashing primitives are implemented and tested; registration/login endpoints are **not yet connected**.
- Real authentication, server-side message delivery, encrypted persistent storage, end-to-end encryption, push notifications, media storage and WebRTC calling are **not yet connected**.
- Product direction: core messaging must not require paid third-party APIs, SMS or hosted chat services; see the free-first architecture guide.

## Feature parity implementation

See [docs/FEATURE_PARITY_PLAN.md](docs/FEATURE_PARITY_PLAN.md) for the staged implementation plan. [docs/FREE_FIRST_ARCHITECTURE.md](docs/FREE_FIRST_ARCHITECTURE.md) defines the default API-independent, self-hosted and free-first policy.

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
