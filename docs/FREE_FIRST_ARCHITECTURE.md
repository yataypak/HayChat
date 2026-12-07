# HayChat free-first and API-independent architecture

## Product rule

HayChat must work without mandatory paid third-party APIs. Prefer open-source components that can be self-hosted and controlled by the HayChat operator. "Free software" does not mean zero operating cost: a public service still needs compute, storage, bandwidth, a domain/TLS setup and maintenance.

External providers are optional adapters, not hard dependencies. Every optional integration must have a documented self-hosted or local alternative where technically possible, and the app must remain usable when the integration is disabled.

## Default stack

| Need | Default choice | Optional alternative / limitation |
|---|---|---|
| App | Existing Flutter Android client | Keep the current HayChat client; do not replace the repository |
| Core backend | Existing Go service | No hosted chat SDK or paid messaging API |
| Database | PostgreSQL, self-hosted | SQLite only for local/offline client data, not as the shared multi-user server database |
| Realtime | Authenticated WebSockets served by HayChat | No paid realtime provider |
| Durable delivery | PostgreSQL outbox and sync cursors | Add Redis only when measured scale/presence fan-out requires it |
| Attachments | Encrypted files on server-owned disk initially | S3-compatible self-hosted object storage (for example, MinIO) when needed |
| Voice/video | WebRTC peer-to-peer first | Self-hosted coturn for restrictive NAT; TURN bandwidth is an operating cost |
| Push | Foreground WebSocket; optional UnifiedPush-compatible self-hosted path | FCM/APNs may be offered as optional compatibility adapters; they are vendor services, not a requirement for core chat |
| Authentication | Username + password/passkey and device sessions | Phone/SMS verification is optional, never required for the basic account |
| Recovery | One-time recovery codes and trusted-device flow | Optional email adapter; no mandatory paid email API |
| Search | PostgreSQL full-text search | Add a separate search engine only when justified by scale |
| Monitoring | Structured logs, health endpoints and self-hostable metrics | No mandatory hosted analytics or crash-reporting SDK |

## Authentication without paid SMS

- Basic registration must not require a phone number or SMS.
- Use a unique username and a strong password; support passkeys when the Android/browser platform and secure origin permit them.
- Store passwords with a maintained password-hashing algorithm (Argon2id where supported) and keep refresh tokens hashed and rotatable.
- Offer optional phone verification through an SMS adapter only when the operator configures a provider. Never return OTPs to production clients, log them, or pretend a phone is verified when delivery is disabled.
- Provide recovery codes and device/session management so users are not locked into a paid SMS vendor.
- Rate-limit registration, login, recovery and challenge attempts locally in the Go service and database.

## Notifications: honest platform limits

A server cannot guarantee timely background delivery to every Android device using only a normal WebSocket: Android may suspend the app and its network. The app should sync over WebSocket while active and recover missed messages from the durable outbox on resume.

For background alerts, offer optional paths:
1. UnifiedPush with a compatible distributor, with a self-hostable push gateway option.
2. FCM as an optional convenience adapter for devices without UnifiedPush.

If neither is configured, messaging and sync must still work when the app opens; clearly disclose that background alerts may be delayed. Do not silently make Firebase a mandatory dependency.

## Calls and media

- Prefer direct WebRTC peer-to-peer connections to avoid relay bandwidth where possible.
- Include a self-hosted coturn option for networks that need TURN. TURN is not a free global relay: the operator pays for the server and transferred traffic.
- Encrypt attachments on the client before upload once the E2EE media-key design is implemented.
- Start with local disk storage, quotas, file-type validation, authorization and backup/restore. Add an S3-compatible self-hosted object store only when operationally useful.
- No mandatory cloud media processing, transcription, AI moderation or CDN API. Such features may be optional adapters later.

## Dependency and cost policy

Before adding a dependency or provider:
1. Confirm the license, maintenance activity, Android compatibility and security posture.
2. Prefer mature open-source libraries over custom cryptography or home-grown protocols.
3. Record whether it requires a hosted account, API key, usage quota, phone number, telemetry or recurring payment.
4. Make external integrations opt-in and isolate them behind interfaces.
5. Document self-hosting, resource requirements, backup, upgrade and removal steps.
6. Do not describe a feature as free if it still incurs server, bandwidth, domain, app-store or operational costs.

Avoid mandatory paid SMS, hosted chat SDKs, hosted databases, hosted object storage, paid TURN relays, analytics, AI APIs and vendor-specific push gateways.

## Implementation order

1. Make username/password or passkey registration and device sessions the basic account path; keep SMS optional.
2. Finish authenticated WebSocket messaging, PostgreSQL outbox, reconnect sync and delivery receipts.
3. Add client-side E2EE using a maintained, reviewed protocol/library; do not invent cryptography.
4. Add encrypted media with local disk storage and quotas.
5. Add WebRTC calls and documented self-hosted coturn deployment.
6. Add optional UnifiedPush and optional FCM adapters, preserving reliable sync without push.
7. Add self-hosted monitoring, backups, exports, deletion and upgrade/rollback procedures.

## Acceptance criteria

- A clean installation can register and exchange messages without any paid API key or phone/SMS provider.
- Core text messaging works with only the HayChat server and PostgreSQL.
- Disabling optional push, email, SMS, object storage or analytics integrations does not break core messaging.
- Offline messages are recovered from the server outbox when the client reconnects.
- All provider integrations are clearly marked optional in setup screens and documentation.
