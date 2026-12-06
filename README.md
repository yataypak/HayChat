# HayChat

HayChat is an Android-first Flutter messaging application prototype with a Turkish-first interface. The repository is being expanded in staged, testable releases.

## Current repository state

- Responsive Flutter navigation for Chats, Communities, Discover and Settings.
- Interactive local settings foundation: theme mode, privacy preferences, notifications, data usage and accessibility.
- Sample conversations are local demonstration data only.
- Real authentication, message delivery, end-to-end encryption, push notifications, media storage and WebRTC calling are **not yet connected**.

## Product model and licensing

HayChat is intended to be a **proprietary, closed-source commercial product**. Third-party dependencies must pass a license review before adoption. AGPL/GPL dependencies are not accepted by default; Apache-2.0/MIT/BSD components may be used subject to their notices and other terms. See the licensing policy in [docs/PRODUCT_ROADMAP.md](docs/PRODUCT_ROADMAP.md). The repository is currently public; this product decision does not automatically change GitHub repository visibility. Repository visibility must be changed to Private in GitHub settings before treating source access as restricted.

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

Every push to `main` triggers the **Build Android APK** GitHub Actions workflow. The release APK is uploaded as the `haychat-android-release` workflow artifact.

## Security and configuration

Firebase/push credentials, backend secrets, TURN credentials, signing keys and production endpoints must be configured through secure CI secrets or a protected environment. Never commit private keys or service-account files.

Android does not permit an ordinary app to silently replace its own APK. Updates will use Google Play In-App Updates or a signature-verified, user-approved Android Package Installer flow. Silent installation is limited to appropriately managed Device Owner/MDM deployments.
