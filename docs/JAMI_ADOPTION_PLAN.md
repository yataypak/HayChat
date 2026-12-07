# HayChat adoption plan — Jami as the existing P2P engine

## Decision
Use the existing Jami project and its libjami communication engine for the private-family edition. Do not build a new P2P protocol and do not deploy a Matrix homeserver, VPS, database, or push server for the family MVP.

Official project: https://jami.net/
Developer documentation: https://docs.jami.net/
Maintained Android client: https://github.com/savoirfairelinux/jami-client-android

## Why Jami
Jami already provides:
- Distributed peer discovery and account identity without a central authority.
- Direct encrypted peer connections.
- Group conversations ("swarms") with history synchronization between participants.
- Android and Android TV clients.
- File sharing and multi-device support.

Jami's swarm model is a particularly good fit for a family group: participants can synchronize histories when connectivity returns, and the group does not depend on one central authority.

## HayChat product mapping
- Keep HayChat name, 2D HC logo, navy/cyan visual system, and family-first onboarding.
- Family invitation: use authenticated Jami identities and an in-app QR/contact exchange flow.
- Messages: Jami direct conversations.
- Family group: Jami swarm/group conversation.
- Channels: implement HayChat channel records and UI over Jami group conversations only after confirming the API supports the needed membership and history semantics. Announcement/discussion permissions need HayChat authorization logic; they are not assumed to be built into Jami.
- Files: use Jami file transfer.
- Backup: user-controlled export of account/device data, after verifying the Jami-supported backup/import process.

## Integration strategy
1. Audit the current Flutter/FluffyChat project and identify the Matrix-only login, room, sync, crypto, and media dependencies.
2. Audit the maintained Jami Android source, libjami JNI API, supported ABIs, build requirements, and account backup/device-link flows.
3. Build a minimal Android proof of concept using Jami's native daemon/JNI layer: create local account, add a contact, send/receive text, create a group, transfer a file.
4. Add a Flutter-to-native bridge only after the native proof of concept is stable. Avoid embedding the entire Jami UI as a WebView or launching a separate Jami app.
5. Rebuild HayChat screens around the Jami engine: family onboarding, contacts, family group, announcement/discussion channels, files, settings.
6. Remove Matrix SDK/login/room/sync dependencies only after equivalent HayChat features pass acceptance tests.

## Critical constraints
- Jami is not a drop-in Flutter package. Its Android app uses a native daemon/library and JNI. Integrating it is a real native Android engineering task.
- P2P cannot guarantee a connection across every mobile carrier/NAT/firewall. Do not promise 100% reachability without a relay.
- Without a central push service, Android may delay notifications when the app is stopped or restricted by battery management.
- Jami source is GPL-3.0-or-later. The existing FluffyChat-derived source is AGPL-3.0-or-later. Review all license notices and distribution obligations before shipping a combined derivative.
- Do not commit private keys, account archives, invite secrets, or family data.
- No serverless claim until the built APK has passed real-device tests with at least two Android phones and remote-network testing.

## Acceptance tests
- Create accounts on two Android phones without a HayChat-owned server.
- Pair contacts using QR/invite exchange.
- Exchange encrypted text in both directions.
- Create a family group with three or more devices and verify history synchronization.
- Transfer photos and documents.
- Test a family group with devices on separate mobile/Wi-Fi networks.
- Revoke a member/device and verify access to future channel messages is removed.
- Verify announcement-only members cannot publish and discussion members can participate.
- Verify the app starts and operates without any HayChat server URL or Matrix account.

## Current status
This is the selected integration plan, not a claim that Jami has already been integrated or that an APK is ready. The current main branch remains the Matrix-based Flutter app until the Jami native proof of concept is built and tested.
