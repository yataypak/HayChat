# HayChat — family-first, serverless direction

## Product goal
HayChat is initially for one private family (roughly 3–10 Android phones). It must not require the owner to rent, configure, or maintain a VPS, domain, Matrix homeserver, database, or push server.

## Non-negotiable product decisions
- No mandatory central HayChat server.
- Android phones/tablets first.
- Family membership is invite-only. Joining is approved by an existing family administrator.
- Messages and media are end-to-end encrypted.
- Local device storage is the default. Each person chooses whether to export or back up their own data.
- Existing HayChat branding, five main areas, and channel/community experience are preserved as product goals.
- Do not silently fall back to a public Matrix homeserver or another family's server.

## Honest technical baseline
The current app is a FluffyChat-derived Flutter client built on the Matrix SDK. Matrix rooms, spaces, account login, sync, and most existing messaging flows require a homeserver. Removing the server deployment files alone does not make this client peer-to-peer. The current Matrix transport must be replaced or isolated before a genuinely serverless build can be called functional.

## Proposed family MVP transport
1. **Local discovery:** discover family devices on the same Wi-Fi/LAN without a cloud account or central directory.
2. **Direct secure sessions:** establish device-to-device sessions using authenticated key exchange and end-to-end encryption. QR pairing verifies a new device/family member.
3. **Store-and-forward on devices:** queue outgoing messages on the sender; deliver when the recipient reconnects. Connected peers may relay encrypted packets, but never decrypt another member's private messages.
4. **Family group and channels:** represent a family as a signed membership roster; represent channels as encrypted topics. Membership changes rotate channel keys.
5. **Internet connectivity:** attempt direct WebRTC connections using STUN where possible. STUN is only a connection-discovery aid, not a message server. Some carrier-grade NAT/firewall combinations will prevent direct connectivity; without a relay or server, those pairs cannot connect remotely.
6. **No guaranteed offline push:** without a push provider/server, Android cannot guarantee instant delivery notifications while the app is force-stopped or the phone is offline.

## MVP scope and acceptance tests
- Pair two Android devices by scanning a QR code.
- Send and receive encrypted text while both devices are online on the same Wi-Fi.
- Reconnect and deliver queued messages after a short disconnect.
- Add a third device and create a family group.
- Create announcement and discussion channels with family-admin permissions.
- Reject unknown devices and revoked members.
- Verify that no message plaintext or private key is sent to a central service.
- Test remote internet connections separately; document NAT cases where direct P2P fails.

## Implementation sequence
- Phase 0: remove the unused self-hosted Synapse/Docker deployment proposal and stop passing a homeserver URL into the default Android build.
- Phase 1: implement and test a standalone Android peer transport and QR-based pairing, without touching the current Matrix chat path yet.
- Phase 2: add encrypted local message storage, delivery queues, device identity, and revocation.
- Phase 3: implement family groups and channel synchronization over the peer transport.
- Phase 4: migrate the UI from Matrix-backed chat data to the family transport, then remove Matrix-only login/sync requirements.
- Phase 5: optional direct internet connectivity and real-device NAT testing.

## Safety and correctness rules
- Never claim "serverless" while Matrix login/sync is still required.
- Never store or commit private keys, pairing secrets, or family invite secrets.
- Do not use a public Matrix homeserver as an invisible substitute.
- Do not claim reliable remote delivery, push notifications, or offline delivery without tests and the infrastructure those guarantees require.
- Keep the existing Matrix-based implementation available during migration until the new transport passes the acceptance tests.

## Current status
This document records the selected architecture and migration plan. It is not proof that P2P messaging has already been implemented. The current app remains Matrix-backed until the migration is completed.
