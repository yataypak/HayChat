# HayChat native Jami source import

## What is included

The official Jami Android client is linked at `vendor/jami-client-android` as a Git submodule, pinned to upstream commit `ba43c96e4ee52d3cd41153b9674c375beef23240`.

Upstream: https://github.com/savoirfairelinux/jami-client-android

The Jami Android repository contains the native Android client, the `libjamiclient` module, and a daemon Git submodule. Clone HayChat with recursive submodules:

```bash
git clone --recurse-submodules https://github.com/yataypak/HayChat.git
```

## Native architecture

HayChat's current app is a Flutter/FluffyChat client using Matrix. Jami is not a Dart dependency that can be enabled by adding a package. The official Android client initializes and owns the daemon/JNI runtime and supporting Android services for accounts, networking, calls, notifications, and lifecycle.

The upstream Android project declares Android minSdk 26, compileSdk 37, NDK 30.0.16248370, CMake 4.1.2, and Java/Kotlin 17 at the pinned revision. Verify these values against the pinned source whenever upgrading it.

## Migration and rollback rules

1. Keep the existing Flutter/Matrix app as the temporary working baseline while Jami is integrated and tested. Matrix is a rollback/compatibility path, not the intended final transport.
2. Do not route Matrix SDK calls through a fake Jami bridge or return hard-coded runtime status. The bridge must invoke the real daemon and surface its actual state and errors.
3. Use the upstream Jami Android app as the reference for daemon startup, Android services, permissions, and lifecycle. Do not assume `libjamiclient` is a self-contained Flutter plugin.
4. Port only the required native runtime/services into the HayChat Android host, or document and validate a different host strategy before implementation.
5. Preserve upstream copyright and GPL-3.0-or-later notices. Review combined distribution obligations alongside the AGPL-3.0-or-later Flutter-derived code.
6. Never commit account secrets, private keys, account archives, or family data.
7. Do not call the standalone Jami baseline APK a HayChat build or a completed integration.

## Integration gates

- Build the pinned upstream Jami Android source in CI with recursive submodules.
- Confirm native ARM64 compilation and daemon startup.
- Implement real daemon lifecycle ownership: start, stop, process restart, foreground/background, and recoverable error reporting.
- Add a versioned Flutter/native API for runtime status and real operations.
- Build a HayChat-branded APK that starts the Jami runtime from the HayChat app.
- Test account creation/import, contact pairing, encrypted direct messaging, groups, attachments, reconnect, and backup on physical Android devices.
- Test Android TV/Mi Box focus and remote-control behavior independently.
- Only retire Matrix after the complete Jami acceptance suite passes and a rollback/recovery path is verified.
