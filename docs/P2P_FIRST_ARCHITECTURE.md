# HayChat P2P-first architecture (ADR-001)

**Status:** Accepted as the target architecture; implementation has not started.
**Decision:** Build HayChat as a peer-to-peer-first, offline-first messenger. A central message server is not a prerequisite for ordinary online peer-to-peer conversations. Optional infrastructure may help discovery, NAT traversal, relay, background notifications and recovery, but the app must clearly disclose when those services are used.

## 1. Product promise and honest limits

HayChat should attempt a direct encrypted device-to-device connection first. If that succeeds, message content and attachments travel directly between the participating devices. The app must not silently route content through a central server.

A completely serverless global messenger cannot guarantee all of the following at once: public username discovery, delivery while both recipient devices are offline, reliable Android background notifications, and connectivity through every carrier/NAT/firewall. Those capabilities require some reachable rendezvous, relay, mailbox, or push infrastructure. HayChat therefore uses a **P2P-first, server-optional** design rather than claiming impossible zero-infrastructure guarantees.

The core app must remain usable without a HayChat-operated central message server:
- Direct P2P chats work when both peers are online and a direct route can be established.
- Messages are durably queued on the sender's device until delivery is acknowledged.
- If the receiver is offline, the sender sees a truthful queued/not-delivered state. Optional user-consented store-and-forward peers or a user-selected mailbox can improve delivery; they are not assumed to exist.
- Background alerts are best-effort without an OS push provider. Android may suspend network activity.
- If direct connectivity fails, the app may offer an explicitly identified relay path. Relay operators can forward ciphertext but must not possess message decryption keys.

## 2. Network topology

### Preferred connection order

1. **Direct path:** authenticated WebRTC DataChannels for peer messaging and WebRTC media for calls.
2. **NAT traversal:** STUN for address discovery and ICE candidate negotiation.
3. **Optional relay:** TURN only when direct connectivity fails. TURN sees encrypted transport traffic and incurs bandwidth/hosting costs.
4. **Optional rendezvous/bootstrap:** a minimal discovery/signalling service or public bootstrap peers help devices find each other. This service carries connection metadata/signalling only; it is not a message history database.
5. **Optional store-and-forward:** encrypted, expiring mailbox objects on peers explicitly participating in the network or on a user-selected provider. Mailbox nodes cannot decrypt payloads.

A DHT/libp2p-style discovery layer can reduce dependence on a single directory, but it still needs bootstrap peers, abuse resistance, Sybil/eclipse protections and a strategy for changing mobile IP addresses. It is not a magic replacement for all infrastructure.

### Identity and discovery

- Each account/device generates cryptographic identity keys locally. Private keys remain on-device, protected by Android Keystore where supported.
- A human-readable username is a signed, verifiable alias, not a secret and not proof of identity.
- Contacts can be added by QR code, invitation link or verified public-key fingerprint. This is the dependable no-directory path.
- Optional decentralized username discovery may use signed records with expiry and anti-squatting rules. Never trust an unsigned username-to-key mapping.
- Do not expose phone numbers by default. Phone/SMS verification remains optional and must not be required to use P2P chat.

## 3. Security model

- Do not invent cryptography. Use a maintained, reviewed protocol/library for asynchronous identity, session establishment, ratcheting and group key management.
- Authenticate peer identities and bind every session to verified public keys.
- Encrypt message bodies, attachments, call signalling and store-and-forward envelopes end-to-end.
- Use forward secrecy and post-compromise recovery where supported by the selected protocol.
- Group membership changes must rotate/update group cryptographic state before new members can read future messages.
- Relay, rendezvous, DHT and mailbox operators receive only the minimum routing metadata and ciphertext required for their role.
- Protect against replay, duplicate delivery, malicious peers, oversized payloads, spam, Sybil attacks, key substitution and resource exhaustion.
- Security claims must match tested implementation. Do not advertise E2EE until the protocol, key verification, multi-device behaviour, backups and recovery have passed review.

## 4. Android lifecycle and reliability

Android may suspend or kill background processes. A mobile phone cannot be treated as an always-on server or reliable relay. Therefore:
- Keep an encrypted local database and durable outbound queue.
- Retry with bounded exponential backoff and jitter when the app resumes or connectivity changes.
- Never report a message as delivered until a recipient device acknowledges it.
- Clearly distinguish queued, connecting, sent-to-peer, delivered and failed states.
- Participation as a relay/store-and-forward node is opt-in, visible, quota-limited and disabled by default on mobile data/battery saver.
- Do not promise instant incoming messages while the app is force-stopped or the device is offline.
- Optional UnifiedPush/FCM adapters may wake the app, but push payloads contain no message plaintext and push is not required for foreground P2P use.

## 5. Media and calls

- Prefer direct WebRTC DataChannels for files and WebRTC media transport for calls.
- Encrypt files locally before transfer; verify integrity and enforce size/type limits.
- Resume interrupted transfers using authenticated chunk hashes and bounded storage.
- Use TURN only as an optional encrypted relay fallback; document that relay bandwidth has a real operating cost.
- Group calls may require a relay/SFU for practical bandwidth and topology reasons. Keep this separate from the direct one-to-one P2P path and disclose it.
- Do not claim that every group call can be fully mesh P2P: mobile upload bandwidth and battery make large meshes impractical.

## 6. Technology evaluation gates

The first implementation spike should compare maintained options rather than committing prematurely:
- WebRTC DataChannels + ICE/STUN/TURN for direct data and calls.
- libp2p (DHT/rendezvous/relay) for peer discovery and transport experiments, with Android lifecycle and NAT limitations measured.
- A reviewed E2EE protocol/library compatible with Flutter/Android and multi-device accounts.
- An encrypted local database and platform-backed key storage.

Do not combine multiple overlapping network stacks without a measured need. Do not add a custom cryptographic protocol. Verify current maintenance activity, Android support, API stability, license compatibility with HayChat's Apache-2.0 license, and transitive dependency licences before adoption.

## 7. Migration from the current repository

The current repository is a Flutter prototype with in-memory demo chats, domain models and a draft server-oriented WebSocket contract. It does not yet deliver messages between devices. The existing Go/PostgreSQL backend and Oracle deployment branch are not production messaging infrastructure and must not be treated as prerequisites for the P2P core.

Migration sequence:
1. Keep the Flutter UI and domain layer; replace the in-memory demo repository behind interfaces.
2. Add encrypted local persistence, device identity/key lifecycle and a durable outbox.
3. Build a transport abstraction with a deterministic local loopback test transport.
4. Prototype two-device direct WebRTC DataChannel messaging on Android; prove reconnect, ICE restart, duplicate suppression and delivery acknowledgements.
5. Add authenticated peer introduction via QR/invite and key fingerprint verification.
6. Integrate a reviewed E2EE protocol and complete threat-model/security review before production claims.
7. Add optional discovery/bootstrap, STUN and TURN adapters with direct-first policy and visible relay status.
8. Add opt-in store-and-forward experiments, quotas, expiry, abuse controls and battery/network policies.
9. Add one-to-one calls, then evaluate group calls separately.
10. Only after measured need, offer optional hosted services for discovery, relay, push, encrypted backup and community hosting.

## 8. Acceptance criteria

A P2P milestone is not complete until automated and real-device tests demonstrate:
- Two Android devices on different networks can discover/introduce each other using a QR/invite flow.
- A direct encrypted text message is exchanged without the HayChat Go server or PostgreSQL running.
- No plaintext message or private key appears in network captures, logs or crash reports.
- Duplicate/reordered/retried packets do not duplicate or corrupt messages.
- Network changes and temporary disconnections recover without losing queued messages.
- UI accurately reports queued versus delivered states.
- Direct connection failure is visible; optional relay fallback is separately identified and can be disabled.
- Android force-stop/offline limitations are documented and never represented as guaranteed background delivery.
- Dependency licences, threat model, privacy review and release build checks pass.

## 9. Explicit non-goals

- No promise of guaranteed delivery while every recipient device is offline without a mailbox/relay.
- No mandatory phone/SMS, paid chat SDK, hosted database or centrally operated message store.
- No silent APK self-installation or bypass of Android platform security.
- No custom cryptography or unaudited protocol.
- No claim that P2P removes all infrastructure, operating cost, abuse controls or moderation needs.
