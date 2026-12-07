# HayChat native Jami source import

## What is included

The official Jami Android client is linked at `vendor/jami-client-android` as a Git submodule, pinned to upstream commit `ba43c96e4ee52d3cd41153b9674c375beef23240`.

Upstream: https://github.com/savoirfairelinux/jami-client-android

The Jami Android repository contains the native Android client, the `libjamiclient` module, and a daemon Git submodule. Clone HayChat with recursive submodules so both source layers are present:

```bash
git clone --recurse-submodules https://github.com/yataypak/HayChat.git
```

## Why this is a separate native base

HayChat's current Flutter app is FluffyChat/Matrix based. Jami is not a drop-in Dart dependency. Its Android client builds the Jami daemon through CMake/JNI and links the native `libjamiclient` module. The official Android app module is the verified reference implementation for this integration.

The Jami Android project currently declares:
- Android minSdk 26
- compileSdk 37
- Android NDK 30.0.16248370
- CMake 4.1.2
- Java/Kotlin 17

Its root README also requires recursive submodules and native build tools. See the upstream README and `jami-android/app/build.gradle.kts`.

## Migration rules

1. Keep the existing Flutter/Matrix app intact while the native Jami baseline is evaluated. Do not remove Matrix code before replacement behavior is implemented and tested.
2. Treat the upstream Jami Android app as the native communication-engine and Android lifecycle reference. HayChat branding and the family-first product UI are applied in a controlled fork/migration, not by pretending the Flutter Matrix SDK now talks Jami.
3. Preserve upstream copyright and GPL-3.0-or-later notices. Complete a license compatibility and distribution review before publishing combined binaries or source.
4. Do not add a hosted JAMS account service, Matrix fallback, or HayChat-operated server.
5. Do not describe this source import as a working HayChat P2P app or a completed APK. No build or device test is implied by adding this submodule.

## Next implementation gates

- Build the pinned upstream Jami Android app in CI with recursive submodules.
- Confirm debug APK output and ARM64 runtime startup.
- Rebrand the native launcher, splash, package ID, and core screens to HayChat.
- Implement family invitation/approval and the HayChat channel permission model over verified Jami APIs.
- Test 3–10 real Android devices, offline/reconnect behavior, group history, file transfer, and Android TV/Mi Box navigation.
- Only then migrate or retire the Flutter/Matrix client.
