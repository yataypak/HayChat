# Jami host integration decision

Status: source-level architecture audit; implementation has not started.

## Decision

Keep HayChat's existing Flutter Android application as the single installable app and integrate the minimum required Jami native runtime into its Android host. Do not include the upstream Jami Android `:app` module as a second application, and do not replace HayChat's approved Flutter UI with the upstream Jami UI.

This is the selected direction for the first integration spike. It is not a claim that the integration is complete or that the current build can already link Jami.

## Evidence from the pinned upstream revision

Pinned source: `savoirfairelinux/jami-client-android` at `ba43c96e4ee52d3cd41153b9674c375beef23240`.

- Upstream `:app` is a full Android application (namespace `cx.ring`, its own application class, manifest, activities, resources, product flavors, Hilt graph, and native CMake build).
- Upstream `:app` depends on `:libjamiclient`, but that module alone is not the daemon runtime.
- The native daemon is built through the upstream app's CMake configuration, which points to `../../daemon/CMakeLists.txt` and packages generated JNI bindings.
- `:libjamiclient` is a Kotlin/JVM library with its own dependency-injection and service layer. The app-level runtime also supplies Android implementations and lifecycle orchestration.
- `JamiApplication` owns daemon bootstrap and coordinates account, notification, call, hardware, device-runtime, contact, conversation, peer-service, shared-service, network-monitor, and backup services.
- Upstream build uses API 26 minimum, compile/NDK/CMake versions pinned in its Gradle files, Java/Kotlin 17, and multiple push product flavors.

Consequently, adding only `:libjamiclient`, copying a MethodChannel stub, or packaging the standalone upstream APK would not integrate Jami into HayChat.

## First integration spike — bounded scope

1. Pin and verify the exact Jami daemon and Android submodule revisions used by the current native baseline workflow.
2. Import the daemon source and required JNI generation/build steps into the existing HayChat Android build without introducing a second applicationId or launcher activity.
3. Build the Jami native libraries for HayChat's supported ABIs, starting with ARM64. Confirm symbol packaging and APK size before enabling additional ABIs.
4. Port only the runtime classes needed for daemon lifecycle and account initialization. Preserve upstream copyright/license notices and keep the source changes auditable.
5. Implement a real native runtime owner in the HayChat Android process. It must report daemon state and startup errors from the actual Jami service.
6. Expose a versioned Flutter platform interface for status/start/stop and add Android instrumentation coverage for startup, duplicate-start protection, shutdown, and process recreation.
7. Do not add account creation, chat screens, or switch the production chat repository in this first spike.

## Android host constraints

- Keep HayChat's existing `MainActivity`, Flutter engine retention, launcher intents, notification integration, and existing Matrix fallback intact during the spike.
- Reconcile the upstream and HayChat manifests deliberately. Do not blindly merge upstream activities, providers, permissions, backup agents, or services.
- Reconcile the CMake/NDK/Gradle toolchain versions and dependency repositories before changing the production workflow.
- The daemon requires callbacks and Android services; it must not be started on the UI thread.
- Define one owner for daemon start/stop so Flutter engine recreation cannot start duplicate daemons.
- Handle foreground/background transitions and Android 8+ background execution restrictions explicitly.
- Decide the push strategy only after measuring which Jami notification paths are required. Peer-to-peer transport does not imply guaranteed background delivery without a reachable peer or push mechanism.
- Keep the API 26 minimum unless a verified upstream or plugin requirement forces a documented change.
- Android TV/Mi Box remains a separate UI/focus/lifecycle validation target; native daemon compilation does not prove TV usability.

## Acceptance gates before merge

- CI builds the HayChat application with the Jami runtime linked; a standalone Jami APK does not count.
- The final APK retains HayChat's package ID, launcher identity, and approved flat 2D branding.
- Instrumentation proves a real daemon startup and returns real runtime state to Flutter.
- Repeated start requests do not create duplicate daemon instances.
- Shutdown/restart and app process recreation do not corrupt account state.
- ARM64 device smoke test passes; other ABIs are enabled only after their native artifacts are verified.
- APK size and native library inventory are recorded and reviewed.
- Matrix remains available until Jami account, direct-message, group, attachment, backup/recovery, and two-device network tests pass.
- License compatibility and required GPL/AGPL notices are reviewed before distribution.

## Explicit non-goals for this spike

- No fake "connected" status or placeholder Jami bridge.
- No deletion of Matrix code or user sessions.
- No claim of universal serverless reachability or guaranteed background delivery.
- No claim of Android TV support based only on a successful phone build.
