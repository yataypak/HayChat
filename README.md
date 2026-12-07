# HayChat

HayChat is an Android-first Flutter messaging application prototype with a Turkish-first interface. The repository is being expanded in staged, testable releases.

## Current repository state

- Responsive Flutter navigation for Chats, Communities, Discover and Settings.
- Interactive local settings foundation: theme mode, privacy preferences, notifications, data usage and accessibility.
- Sample conversations now open an interactive local preview thread; messages remain in memory for the current app session and are not delivered to another device.
- Chat domain models, serialization, repository contract and a preview repository are implemented under `lib/features/chat/`.
- A draft WebSocket/API contract is documented in [docs/REALTIME_API.md](docs/REALTIME_API.md).
- A dependency-free Go API foundation now lives in `server/`, with liveness, explicit not-ready status until storage exists, graceful shutdown, HTTP hardening headers and unit tests. See [docs/BACKEND_STATUS.md](docs/BACKEND_STATUS.md).
- PostgreSQL schema now supports username-first accounts with optional phone numbers, devices, conversations, memberships, ciphertext-only message records, per-device durable outbox rows and hashed refresh sessions.
- Username/password registration and login, short-lived HS256 access tokens, rotating opaque refresh tokens, and refresh-token logout endpoints are implemented on the Go API. They require PostgreSQL plus a server-only `HAYCHAT_ACCESS_TOKEN_KEY` of at least 32 bytes.
- HS256 access-token validation and a protected `GET /v1/auth/me` profile endpoint are implemented. The middleware checks token validity and live account/device/session status in PostgreSQL.
- Protected `GET /v1/auth/sessions` lists active sessions and device metadata; `POST /v1/auth/sessions/revoke` revokes one other session or all other sessions while preserving the current session.
- Password recovery, rate limiting, Flutter session-management UI, server-side message delivery, end-to-end encryption, push notifications, media storage and WebRTC calling are **not yet connected**.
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

For local backend deployments, set `HAYCHAT_ACCESS_TOKEN_KEY` to a random secret of at least 32 bytes (for example, generate one with `openssl rand -base64 48`). Keep it private and identical across API instances; never commit it. Configure it in the API container environment, not the migration container.

Firebase/push credentials, backend secrets, TURN credentials, signing keys and production endpoints must be configured through secure CI secrets or a protected environment. Never commit private keys or service-account files.

Android does not permit an ordinary app to silently replace its own APK. Updates will use Google Play In-App Updates or a signature-verified, user-approved Android Package Installer flow. Silent installation is limited to appropriately managed Device Owner/MDM deployments.
