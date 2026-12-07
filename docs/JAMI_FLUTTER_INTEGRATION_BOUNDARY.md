# HayChat ↔ Jami Android Integration Boundary

Status: engineering audit; no Jami runtime is wired into the HayChat UI yet.

## Verified current state

- HayChat's Android host is a Flutter `FlutterFragmentActivity` in `android/app/src/main/kotlin/chat/fluffy/fluffychat/MainActivity.kt`.
- The host creates and retains a Flutter engine, but currently registers no Jami platform channels or native Jami runtime.
- `lib/main.dart` initializes Matrix clients through `ClientManager.getClients()` before rendering `FluffyChatApp`.
- `lib/utils/client_manager.dart` constructs Matrix `Client` instances, configures the Matrix SDK database, encryption, login methods, and related services.
- `pubspec.yaml` still depends on `matrix: ^18.0.0`.
- The imported upstream Jami Android project is a full Android application with a daemon/JNI-backed runtime and app-level services. Its `libjamiclient` module is not a self-contained Flutter plugin.
- The Jami native baseline CI workflow is a build-compatibility check for upstream Jami. A successful baseline APK would not be a HayChat APK and would not prove Flutter integration.

## Integration rule

Do not remove Matrix or redirect existing chat screens until the Jami runtime can start from HayChat's Android host and return a real runtime status to Dart. Do not use a placeholder MethodChannel response as evidence of integration.

## Recommended first integration milestone

1. Build the pinned upstream Jami Android baseline in CI for ARM64 and record the exact source revisions and build result.
2. Select and document the Android host strategy:
   - port the required Jami Android application runtime/services into HayChat's existing host; or
   - host the upstream Jami Android runtime and embed the existing Flutter UI using Flutter add-to-app.
3. Implement native lifecycle ownership for daemon startup, shutdown, foreground/background transitions, and error reporting.
4. Expose a versioned Flutter platform interface with real operations:
   - `getRuntimeStatus`
   - `startRuntime`
   - `stopRuntime`
5. Add an Android instrumentation/smoke test proving the daemon is initialized and the Dart bridge returns the real state.
6. Only after that test passes, add account creation/import, identity export, contact lookup, direct text messaging, group conversations, and file transfer.
7. Replace Matrix-backed repositories incrementally behind app-facing interfaces. Keep migration/backup and rollback paths until feature parity is demonstrated.

## Non-negotiable acceptance criteria

- A HayChat-built APK, not the standalone upstream Jami APK.
- Flutter UI starts without initializing a Matrix client.
- The Jami daemon starts successfully on a supported Android device and its real state is visible in Flutter.
- Process death/restart and Android background restrictions are handled explicitly.
- Direct messages, group conversations, attachments, and encrypted identity recovery are tested before Matrix dependencies are removed.
- License notices and distribution obligations for both AGPL-3.0-or-later and GPL-3.0-or-later components are reviewed before publishing.

## Device scope

The initial verified target is Android phones/tablets on API 26+. A single universal APK can package multiple Android ABIs, but it does not by itself establish usable Android TV or Wear OS experiences. TV focus navigation and Wear OS layout/input must be tested separately; Jami's published Android TV feature support is more limited than its phone/tablet support.
