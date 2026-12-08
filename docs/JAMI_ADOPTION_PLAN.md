# HayChat adoption plan — Jami as the target P2P engine

## Product decision

HayChat's target architecture is Jami/libjami for private, peer-to-peer communication. The project will reuse the maintained Jami Android engine rather than inventing a new P2P protocol.

The current Flutter/Matrix application remains the working development baseline during migration. Matrix is a temporary compatibility and rollback path only; it is not the target architecture and must not be removed until the Jami-based HayChat build passes the acceptance tests below. Do not deploy new Matrix infrastructure or expand reliance on a HayChat-operated server as part of the Jami migration.

Official project: https://jami.net/
Developer documentation: https://docs.jami.net/
Maintained Android client: https://github.com/savoirfairelinux/jami-client-android

## Why Jami

Jami provides a maintained native communication engine, distributed identity and peer discovery, encrypted peer communication, group conversations, file transfer, and Android support. These capabilities make it a credible foundation for HayChat's server-independent family edition.

Peer-to-peer operation does not guarantee reachability through every carrier, NAT, firewall, or battery policy. Do not promise universal connectivity or instant background delivery.

## HayChat product mapping

- Keep the HayChat name, approved flat 2D HC mark, and existing visual identity.
- Direct conversations use Jami identities and direct messaging APIs.
- Family/community conversations use Jami group/swarm capabilities after their membership and history semantics are verified.
- Channels remain a HayChat product feature. Announcement/discussion permissions, roles, moderation, and channel discovery must be implemented and enforced against verified Jami capabilities; do not assume Jami provides these product rules automatically.
- File sharing uses Jami transfer APIs after real-device verification.
- Backup remains user-controlled. Verify the supported account export/import and device-link process before promising recovery.

## Migration strategy

1. Keep Matrix operational in the current Flutter app while auditing its login, room, sync, encryption, media, notification, and backup dependencies.
2. Audit the pinned Jami Android source, JNI/libjami API, daemon lifecycle, supported ABIs, background execution, account recovery, and licensing.
3. Build a native proof of concept: create/import an account, add a contact, exchange encrypted text, create a group, and transfer a file.
4. Port or adapt the minimum Jami Android runtime/services required by HayChat. A standalone Jami APK or a placeholder Flutter MethodChannel is not integration.
5. Expose a versioned Flutter/native interface only after native operations are working and report real daemon state and errors.
6. Rebuild HayChat's screens around Jami while preserving the approved branding, channel experience, and user-selected backup options.
7. Retire Matrix only after the Jami HayChat APK passes the full acceptance suite on physical devices. Keep a rollback path until release validation is complete.

## Critical constraints

- Jami is not a drop-in Flutter package. Its Android client owns a native daemon/JNI runtime and supporting Android services.
- P2P reachability depends on network conditions; do not guarantee connections across every carrier/NAT/firewall.
- Android may delay background notifications when the app is stopped or battery-restricted, particularly without a push service.
- Jami source is GPL-3.0-or-later. The existing FluffyChat-derived source is AGPL-3.0-or-later. Review license notices and distribution obligations before shipping a combined derivative.
- Never commit private keys, account archives, invitation secrets, or family data.
- Do not claim serverless operation until the HayChat-built APK passes remote-network tests on real devices.
- Android TV/Mi Box support requires explicit focus-navigation, remote-control, display-scaling, and lifecycle tests; a phone APK build alone does not prove TV usability.

## Acceptance tests

- Create or import accounts on at least two Android phones without a HayChat-operated server.
- Pair contacts using a secure QR/invitation exchange.
- Exchange encrypted text in both directions and verify delivery after reconnect.
- Create a group with at least three devices and verify membership and history synchronization.
- Transfer photos and documents.
- Test devices on separate mobile and Wi-Fi networks, including NAT-restricted connections.
- Test member/device removal and its effect on future group/channel access.
- Verify announcement-only members cannot publish and discussion members can participate.
- Verify backup/export and recovery on a second device.
- Verify app process restart, background/foreground transitions, and notification behavior.
- Verify Android TV/Mi Box navigation separately from phone/tablet behavior.

## Current verified status

The main HayChat app is still Flutter/Matrix based. The Jami Android source has been built as a separate native baseline, but that does not mean Jami is integrated into HayChat. The Jami-to-Flutter runtime bridge, HayChat-branded Jami APK, and physical-device acceptance tests remain outstanding.
