# HayChat project baseline

## Product identity
- Product name: HayChat
- Tagline: Özgürce konuş. Güvende kal.
- Brand system: flat 2D HC speech mark; navy #00102B, cyan #00BFEF, white #FFFFFF.
- Visual direction: friendly, calm, professional. No 3D, bevel, metallic treatment, glow or drop shadow.

## Initial deployment target
- HayChat is initially for one private family of approximately 3–10 Android devices.
- No mandatory VPS, domain, rented server, Matrix homeserver, database, or owner-maintained backend.
- Android phones/tablets first. Android TV / Mi Box and other platforms are later targets.
- Main product areas remain Messages; Channels & Communities; Discover; My Files; Profile & Settings.
- Family membership is invite-only, with QR-based device pairing and administrator approval.

## Serverless architecture decision
- The target architecture is peer-to-peer (P2P), with encrypted local storage and device-to-device delivery.
- Local Wi-Fi discovery and direct secure connections are the first MVP target.
- Remote internet P2P may use STUN for connection discovery. STUN does not relay messages. Some NAT/firewall combinations will block direct connections; without a relay/server those peers cannot connect remotely.
- No central push service means no guaranteed instant notifications while Android has stopped the app or the device is offline.
- Messages queued on the sender are delivered when a peer reconnects; guaranteed delivery while every device is offline is not promised.
- Family roster and channel membership changes must be authenticated and rotate relevant encryption keys.

## Selected existing P2P software foundation: Jami
- Adopt the existing Jami/libjami communication engine instead of inventing a new transport or deploying a Matrix homeserver.
- Jami provides distributed peer discovery, encrypted peer connections, group conversations (swarms), file transfer, and Android/Android TV clients.
- The official Jami Android client is now imported as the Git submodule `vendor/jami-client-android`, pinned to upstream commit `ba43c96e4ee52d3cd41153b9674c375beef23240`; its own daemon submodule is included through recursive checkout.
- The preferred implementation route is to adapt this maintained native Android client and its libjami/JNI layer as the communication foundation. Keep HayChat branding and build the family-focused interface on top.
- This is a source import only: the existing Flutter app still uses Matrix, no Jami runtime is wired into it yet, and no HayChat APK has been built from the Jami source. See `docs/JAMI_NATIVE_SOURCE_IMPORT.md`.
- Do not assume the current Flutter/FluffyChat Matrix SDK can simply be switched to Jami. The Matrix login/rooms/sync path must be replaced; the Jami daemon is a separate native subsystem.
- Do not use JAMS or any hosted account-management service for the family MVP. Do not silently fall back to a public Matrix homeserver.
- Jami's group conversations are the starting point for family groups. HayChat announcement/discussion channel roles and family-admin controls must be implemented and tested at the UI and authorization layer; do not claim these exist natively in Jami.
- Review Jami GPL-3.0-or-later obligations and compatibility with the existing AGPL-3.0-or-later-derived code before distributing a combined build.

## Channels and communities product behavior
- Preserve the existing family community and channel UX.
- Announcement channels: ordinary members can read/react; only authorized family admins/moderators publish.
- Discussion channels: approved members can participate.
- The existing Matrix implementation of these permissions is transitional; the P2P implementation must enforce permissions cryptographically and rotate keys after membership changes.

## Privacy and backup
- End-to-end encryption is mandatory.
- Device identity and private keys remain on the device's secure storage.
- Local storage is the default. Each family member chooses whether to export or back up their own data.
- Never commit secrets or private keys to GitHub.

## Implementation plan
See `docs/FAMILY_SERVERLESS_ARCHITECTURE.md` for the P2P MVP, limitations, and migration acceptance tests.

## Licensing
The restored FluffyChat-derived client is licensed AGPL-3.0-or-later. Keep required notices and comply with the license when modifying or distributing it.

## Build validation
- Android CI builds separate ARM64 and ARM32 release APKs for phones/tablets.
- A successful APK build does not prove P2P connectivity or serverless behavior; those require real-device integration tests.
- Treat builds as development builds until release signing and end-to-end family-device tests pass.
