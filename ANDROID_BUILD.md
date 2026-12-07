# HayChat Android build

The Android app is built with React Native and Gradle (not Flutter).

CI uses Node.js 22.22.3, pnpm 10.33.4 and Java 17. To create a locally installable debug APK:

```bash
pnpm install --frozen-lockfile
cd android
./gradlew assembleDebug
```

The APK is written to `android/app/build/outputs/apk/debug/app-debug.apk`.

CI now provisions pnpm before Node's pnpm cache setup, then builds the Android debug variant.
