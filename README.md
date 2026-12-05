# HayChat

Flutter-based, Android-first messaging app with a Turkish-first interface.

## Build locally
Install Flutter stable, then run:
```bash
flutter create . --platforms=android --org com.haychat.app
flutter pub get
flutter run
```

## APK
Push to main or run **Build Android APK** manually in GitHub Actions. The release APK is uploaded as a workflow artifact.

Firebase authentication, messaging, storage, push notifications and WebRTC require separate project configuration. Never commit private keys or service-account files.