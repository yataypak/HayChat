# HayChat: product experience, privacy and backup specification

**Status:** Product requirements baseline, 2026-12-07  
**Relationship:** Extends ADR-001 in docs/P2P_FIRST_ARCHITECTURE.md.  
**Implementation status:** Specification only; features below are targets unless separately marked implemented.

## 1. Product principles

1. **User sovereignty:** users control identity, devices, data, backups, discovery and relay participation.
2. **Privacy by default:** collect the least metadata possible; no advertising profiles, contact uploads by default, or message-content analytics.
3. **P2P first, honest fallback:** direct device-to-device delivery is preferred. Any relay, mailbox, push provider or hosted directory is optional, clearly labelled and configurable.
4. **Secure defaults, understandable controls:** security must not require users to understand cryptography.
5. **Portable data:** export and restore must not depend on HayChat servers or a single cloud vendor.
6. **Accessible, fast and calm UX:** simple for new users, powerful for advanced users, consistent across Android, iOS, desktop and web where supported.
7. **No false promises:** never claim guaranteed offline delivery, unbreakable encryption, anonymous use or zero infrastructure unless independently demonstrated.

## 2. Backup: user chooses the destination

### 2.1 Backup destinations

Implement a provider adapter interface. Users may enable one or several destinations:
- Local encrypted archive: Android document picker / Storage Access Framework, user-selected folder, USB/SD card where the OS permits.
- Google Drive: OAuth delegated access with the narrowest practical scope. Evaluate app-specific storage (appDataFolder) for private app-managed backups and user-visible file export via a user-selected destination. Explain that appDataFolder is hidden from Drive UI and is deleted if the app's Drive data is removed.
- Microsoft OneDrive: Microsoft Graph delegated access, preferably Files.ReadWrite.AppFolder where it meets requirements; offer user-selected file export when the user wants a visible archive.
- Dropbox: official OAuth/API integration with minimum scoped access and a dedicated HayChat folder.
- WebDAV / Nextcloud: user-supplied server URL and credentials/token; require HTTPS, validate certificates, support app passwords where available.
- Other providers: add through a documented adapter interface after API, OAuth, security and licence review.

Do not promise all providers are immediately available. Provider APIs, app verification, OAuth review, quotas and regional restrictions may change. Ship local export/import first; add cloud providers one by one.

### 2.2 What is backed up

User can select categories:
- Encrypted message history, edits, replies, reactions and threads.
- Attachments and media, with deduplication and integrity hashes.
- Conversation metadata, group/channel/community configuration and membership snapshots where permitted.
- User preferences, themes, notification and accessibility settings.
- Contact aliases and locally stored trust/verification records (never silently export another person's private data).
- Device list and recovery metadata, but never raw private keys in plaintext.

Backup format is versioned, documented and portable. Use authenticated encryption with a modern, maintained library and a reviewed KDF (e.g. Argon2id) for a user passphrase, with parameters versioned and calibrated on-device. Generate a random data-encryption key and wrap it with the passphrase-derived key; allow a separately generated recovery key. Never invent cryptography. Never send passphrases, raw keys or plaintext backup contents to cloud providers.

### 2.3 Backup workflow and safety

- First-run choice: “Not now”, “Back up to this device”, “Choose a cloud”, “Set up more than one”.
- Manual “Back up now”, scheduled backup, Wi-Fi-only, charging-only, cellular allowance, and backup size controls.
- Incremental snapshots with a signed manifest, content hashes, atomic upload/finalization and resumable chunks.
- Keep multiple generations; show date, size, destination, encryption status and verification status.
- Verify archives after creation and periodically; detect missing/corrupt chunks before restore.
- Restore preview: account/device identity, date, conversations/media counts, archive compatibility and conflicts.
- Restore must merge or replace only after explicit confirmation; never silently overwrite newer local data.
- Deletion controls: delete a backup from the provider, revoke provider access, and explain provider trash/retention behaviour.
- Clearly distinguish “backup completed” from “backup uploaded” and “backup verified”.
- Remind users that losing both passphrase and recovery key makes encrypted backups unrecoverable. Provide printable/offline recovery-key guidance and a confirmation test.
- Do not back up ephemeral secrets, active access tokens, push tokens, biometric material or plaintext private keys.

### 2.4 Multi-device and account recovery

A backup is not a substitute for device linking. Provide:
- QR-based secure device linking with short-lived, one-time challenges.
- New-device approval by an existing trusted device when available.
- Recovery using the user's recovery key/phrase when no trusted device remains.
- Key transparency / signed device lists and clear alerts when a new device is added.
- Per-device revocation and session termination.
- A clear warning when restoring an old backup may roll back trust state or omit messages received later.

### 2.5 Provider adapter contract

Each adapter must support capability discovery, OAuth/token refresh where relevant, upload/download, resumable transfer where supported, list/read/delete, quota/error reporting and revocation guidance. Tokens live only in OS-protected secure storage. Request least-privilege scopes and explain the exact permission before consent. Never embed provider client secrets in the mobile app; use public-client OAuth/PKCE where appropriate.

## 3. Privacy and security baseline

- Threat model and security review before public release.
- Use reviewed cryptographic protocols; do not write custom crypto.
- Separate identity keys, device keys, session keys and backup wrapping keys.
- E2EE for messages, attachments, call signalling and optional mailbox payloads.
- Forward secrecy and post-compromise security where supported by the chosen protocol.
- Verified safety numbers/fingerprints, QR verification, key-change warnings and device transparency.
- Minimize metadata: avoid central contact discovery by default; provide private invite/QR alternatives.
- No plaintext message content in logs, analytics, crash reports, notifications or backups.
- Optional privacy-preserving diagnostics, disabled by default, with explicit opt-in and data preview.
- App lock, biometric unlock, screenshot/privacy controls where supported, notification redaction, disappearing messages and local database encryption.
- Spam controls: invite approval, rate limits, block/report, group permissions and abuse-resistant discovery without exposing private content.
- Open-source reproducible builds and independent audits are goals; publish audit scope and findings honestly.

## 4. Messaging, channels and communities

### Direct and group chats
- Text, replies, threads, edits, delete-for-me/delete-for-everyone with clear limits, reactions, polls, pinned items, drafts, scheduled send, forwarding controls and message search.
- Voice notes with playback speed, transcription as optional local/on-device feature where feasible.
- Photos, video, files, albums, compression choices, resumable transfers and clear original/compressed indicators.
- Delivery states: queued, connecting, sent to peer, delivered, read (only when enabled), failed. Never equate sent-to-relay with delivered.
- Per-chat privacy controls, disappearing timers, mute, archive, lock and export.

### Channels
- Public, private and invite-only channels.
- Broadcast posts, threaded discussion (optional), reactions, polls, scheduled posts, drafts, pinned posts and media collections.
- Owner/admin/editor/moderator roles, granular permissions, join approval, slow mode, anti-spam and audit events.
- Clear distinction between public discoverability and private membership.

### Communities
- Community landing page, topic-based rooms, announcement spaces, linked channels and group chats.
- Role inheritance with explicit overrides, moderation queues, ban/mute/appeal flows, rules and onboarding.
- Community discovery must be opt-in and avoid leaking private membership.
- Large communities may need optional hosted indexing/relay infrastructure; message content remains E2EE where product model permits.

### Calls
- One-to-one audio/video over direct WebRTC where possible.
- Explicit encrypted relay fallback when direct connectivity fails.
- Group calls evaluated separately; large calls may require an SFU and incur bandwidth costs.
- Clear call-quality/network/relay indicators and privacy permissions.

## 5. Interface and experience

- Distinctive HayChat visual identity, not a copy of WhatsApp/Telegram.
- Clean conversation list with folders/filters, unread counts, pinned chats, archive and global search.
- Fast compose flow, accessible message bubbles, compact/comfortable density and adjustable font size.
- Themes: light, dark, system, high contrast, accent choices and chat wallpapers.
- Consistent responsive design across phone, tablet, desktop and web.
- Smooth transitions, skeleton/loading states, empty states, offline banners and meaningful error recovery.
- Accessibility: screen readers, dynamic type, contrast, reduced motion, touch target sizing and RTL readiness.
- User control over notification previews, sounds, per-chat notifications, quiet hours and badges.
- Search across messages/media/links/files with local-first indexing and privacy-respecting filters.
- Settings organized into Account, Privacy & Security, Devices, Backup & Restore, Notifications, Appearance, Storage & Data, Chats, Calls, Accessibility and About.

## 6. Architecture boundaries

Keep modules replaceable and testable:
- UI/presentation
- Domain/use cases
- Encrypted local persistence and search
- Identity, device linking and key management
- E2EE protocol adapter
- P2P transport adapter
- Discovery/signalling adapter
- Optional STUN/TURN/relay/mailbox adapters
- Backup engine and provider adapters
- Media pipeline and call engine
- Optional hosted services (never required for direct online chats)

Provider SDKs and network stacks must not leak into UI/domain code. All adapters expose typed errors and observable state. Feature flags must not be used to pretend an unimplemented feature exists.

## 7. Delivery roadmap and release gates

### Phase 0 — Foundations
- Product/design system, threat model, architecture tests, data model and migration strategy.
- Encrypted local database, device identity lifecycle, key storage and local export/import.

### Phase 1 — Reliable direct messaging
- Two-device Android WebRTC DataChannel prototype.
- Reviewed E2EE protocol integration, key verification, durable outbox, ACKs, reconnect and duplicate suppression.
- QR contact introduction and clear delivery states.

### Phase 2 — Backup and portability
- Versioned encrypted archive, restore preview, integrity verification and recovery-key flow.
- Android local file export/import first.
- Provider interface and Google Drive, OneDrive, Dropbox and WebDAV/Nextcloud adapters, each separately tested and reviewed.

### Phase 3 — Rich communication
- Media, voice notes, one-to-one calls, group chats, channels, communities, moderation and search.
- Optional relay and store-and-forward with transparent status and opt-in participation.

### Phase 4 — Cross-platform and scale
- Tablet/desktop/web clients, multi-device sync, optional SFU, privacy-preserving discovery and independent security audit.

Release gates:
- No production release with unreviewed custom cryptography.
- No claim of secure backup until wrong-passphrase, corruption, tampering, partial upload, restore rollback and key-loss tests pass.
- No cloud integration until OAuth scopes, token storage, deletion and provider failure behaviour are tested.
- No “delivered” status without recipient acknowledgement.
- No public channel/community release without moderation, abuse reporting and rate limiting.
- No feature described as implemented until code, automated tests and real-device validation exist.
