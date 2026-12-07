# HayChat feature parity implementation plan

This document records the implementation path for bringing HayChat toward the feature depth of modern Matrix-based messengers while retaining the existing HayChat codebase.

## Baseline verified on 2026-12-07

- Android-first Flutter client with Turkish-first navigation, chat preview, local settings and chat domain models.
- Go HTTP service in `server/main.go`, PostgreSQL connection pool and versioned SQL migrations.
- Existing schema includes accounts, devices, conversations, memberships, ciphertext message records, per-device outbox rows, refresh-session hashes and phone-verification challenge storage.
- The chat preview repository is in-memory only. It does not deliver messages to another device.
- The Go API now implements username/password registration and login, rotating refresh tokens, logout, HS256 access-token validation and a protected account profile endpoint. It still does not implement authenticated WebSocket messaging, media delivery, push or calls.
- End-to-end encryption is not implemented. The existence of ciphertext-oriented database columns is not proof of encryption.

## Architecture decision

Keep the existing HayChat Flutter + Go + PostgreSQL project as the product foundation. Do not replace the repository with FluffyChat and do not copy FluffyChat source files.

Use FluffyChat and other mature messengers as feature and UX references only. Preserve HayChat's Apache-2.0 project licensing and review every proposed SDK, server, codec, font and asset license before adoption.

The Go service remains responsible for HayChat account, device, authorization, conversation routing, rate limits, abuse controls and application-specific APIs. PostgreSQL remains the durable system of record. Core messaging must not require paid third-party APIs or hosted chat SDKs. Username/password or passkey registration is the default; phone/SMS is optional. Prefer local disk for initial media storage, direct WebRTC where possible, and self-hosted coturn when relay is needed. Add Redis only when measured presence/fan-out needs justify it. See [FREE_FIRST_ARCHITECTURE.md](FREE_FIRST_ARCHITECTURE.md) for the provider and cost policy.

Cryptography must use a maintained, independently reviewed protocol/library. Do not invent a custom encryption protocol and do not advertise E2EE until key lifecycle, multi-device behavior, verification, backup and security review are complete.

## Delivery sequence

### Milestone 1 — account and device foundation
- Username/password or passkey registration and login, Argon2id password hashing where passwords are used, short-lived access tokens and rotating hashed refresh tokens.
- Device registration, session listing and device revocation.
- Optional phone challenge request/verification behind a provider interface; no SMS provider is required for basic registration.
- One-time recovery codes so account recovery does not depend on paid SMS or email.
- Device registration, session listing and device revocation.
- Tests for expiry, replay, attempt limits, rate limits, token rotation and revocation.

Acceptance: no account is created and no session is issued until a challenge has been successfully verified. No OTP, password, access token or refresh token is logged or stored in plaintext.

### Milestone 2 — real-time messaging
- Authenticated WebSocket handshake tied to a registered device.
- Durable outbox dispatch, idempotent client message IDs and server acknowledgements.
- Conversation membership authorization on every read, send and acknowledgement.
- Per-device sync cursor and reconnect replay.
- Delivery/read receipts controlled by privacy preferences; ephemeral typing and presence with expiry.

Acceptance: two independent clients can exchange persisted messages, reconnect without losing accepted messages and cannot read or write conversations they do not belong to.

### Milestone 3 — end-to-end encryption and local security
- Select a maintained, audited E2EE protocol and compatible client library after a license and platform review.
- Device identity keys, prekeys/session lifecycle, safety-number or QR verification, key-change warnings and device removal behavior.
- Encrypted local message database and secure platform key storage.
- Multi-device synchronization and encrypted backup/restore design.

Acceptance: server operators cannot decrypt message bodies or attachment contents; protocol test vectors and security review pass. Until then, the app must clearly state that E2EE is unavailable.

### Milestone 4 — rich conversations
- Image, video, document and audio attachments with client-side encryption before upload.
- Voice messages, replies, reactions, edits, deletes, forwarding, pinning and message search.
- Group roles, invites, join links, announcements, moderation and reporting.
- Status/stories with audience controls and expiry.

Acceptance: uploads are quota-limited, authorized, encrypted before leaving the client and served through short-lived scoped URLs.

### Milestone 5 — calls and operations
- WebRTC audio/video calls, call history, TURN configuration and network handover.
- FCM push notifications with privacy-safe payloads.
- Observability, abuse detection, backup/restore drills, account export/deletion and retention controls.
- Staged releases, signing verification, rollback and Play In-App Updates or user-approved APK updates.

Acceptance: call and push behavior is tested on real Android devices and operational recovery procedures are documented.

## Immediate engineering priorities

1. Complete rate limiting, password recovery and device/session listing plus revocation; protect every private endpoint with the access-token middleware.
2. Connect Flutter registration/login and device registration to the API using secure platform token storage.
3. Add authenticated WebSocket delivery and durable outbox acknowledgements/reconnect sync.
4. Integrate a reviewed E2EE protocol before exposing encrypted-chat claims.
5. Keep demo/local preview data visibly separate from production conversations.

## Explicit non-goals

- No silent APK installation on ordinary Android devices.
- No custom cryptography.
- No plaintext message storage on the server.
- No fake "online", "delivered", "encrypted" or "calling" indicators before those systems are actually connected.
- No replacement of the current HayChat repository with a third-party app.

## Current status

This file is an engineering plan, not a claim that the listed milestones are already implemented. Username-first registration/login, refresh rotation and access-token validation are implemented on the feature branch. Rate limiting, recovery and device management remain part of Milestone 1. Do not change the default branch until the feature branch passes CI and review.
