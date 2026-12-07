# HayChat backend foundation

The Go API connects to PostgreSQL through a bounded pgx connection pool. Database schema changes are managed by a separate migration command, not by API startup.

## Implemented

- `GET /healthz`: process liveness.
- `GET /readyz`: live PostgreSQL ping plus exact schema migration version check; HTTP 503 when database or schema is unavailable/out of date.
- `GET /v1/meta`: service name and build version.
- `POST /v1/auth/register`: username/display-name/password registration; phone number and SMS are not required.
- `POST /v1/auth/login`: username/password login with a new device session.
- `POST /v1/auth/refresh`: refresh-token rotation; the previous token is invalidated in the same database transaction.
- `POST /v1/auth/logout`: revokes the presented refresh token.
- `GET /v1/auth/me`: requires a valid Bearer access token and checks that its account, device and refresh session remain active in PostgreSQL.
- `GET /v1/auth/sessions`: lists the authenticated account's active sessions with device name, platform, creation/last-seen/expiry metadata and a current-session marker.
- `POST /v1/auth/sessions/revoke`: revokes one other session or every other session; the current session is deliberately excluded to prevent accidental self-lockout.
- Embedded, numbered SQL migrations with a dedicated command, advisory lock, atomic application, version history, and SHA-256 checksum verification.
- Compose starts PostgreSQL, runs migrations as a one-shot service, then starts the API only after migration success.
- Phone-verification challenge storage: E.164 phone, purpose, keyed 32-byte code digest, expiry, consumption timestamp, maximum attempt count, and hashed request-IP metadata.
- Security primitives in `server/internal/auth`: cryptographically random six-digit OTP generation, E.164 normalization checks, HMAC-SHA256 digests bound to challenge ID/phone/purpose, and constant-time digest comparison. Argon2id password hash/verify helpers use random salts, bounded parameters and constant-time comparison. Unit tests cover OTP context binding, password verification, unique salts and malformed hashes.
- Bounded HTTP timeouts, graceful shutdown, request IDs, and response hardening headers.
- Unit tests for routes, migration filename validation and OTP primitives.
- CI runs Go tests with the race detector, `go vet`, Go builds, applies migrations through the actual runner against PostgreSQL 17, and verifies critical tables and migration history.
- PostgreSQL schema v3 adds unique usernames and makes phone numbers optional without editing prior migrations.
- Argon2id password hashing is used by registration/login. Access tokens are short-lived HS256 JWTs; refresh tokens are cryptographically random opaque values stored only as SHA-256 hashes. Refresh tokens rotate on use and can be revoked by logout.

## Run locally

```sh
cd server
export HAYCHAT_DB_PASSWORD='replace-with-a-local-development-secret'
export HAYCHAT_ACCESS_TOKEN_KEY="$(openssl rand -base64 48)"
docker compose up --build -d
docker compose logs -f api
```

The API is available at `http://127.0.0.1:8080`. Check `/healthz` for liveness and `/readyz` for database plus schema readiness. Both host ports are loopback-bound.

## Not implemented yet

This is not a production messaging backend. The OTP code currently provides reusable cryptographic primitives only. There is no SMS provider integration, code-request endpoint, or code-verification endpoint. Authentication is an initial backend implementation, not yet a complete production identity system: rate limiting, password recovery, rate limiting, password recovery, device/session management UI, and security review remain outstanding. Access-token verification and the protected profile route are implemented, but other business endpoints still need to be protected as they are added. There is also no authenticated WebSocket transport, server-side message submission/delivery, media storage, push notifications, or end-to-end encryption. The product requirement is that basic registration and messaging must not depend on SMS or any paid third-party API; phone verification will remain optional. Do not treat a generated or stored challenge as proof that a phone number was verified.

The SQL schema is a data-model foundation, not proof of E2EE. Client key management, an audited protocol, and security review remain necessary. OTP production use requires a dedicated secret of at least 32 bytes and an SMS provider; the OTP must never be returned by an API or written to logs.

## Next implementation sequence

1. Add rate limiting and password recovery; connect the implemented session listing/revocation endpoints to Flutter and apply auth middleware to every private API route.
2. Keep phone verification as an optional SMS-provider adapter; the core account flow works without it.
3. Add authenticated WebSocket sessions, durable outbox dispatch, acknowledgements, reconnect cursors, and idempotent message submission.
4. Integrate an audited end-to-end encryption protocol; do not invent a cryptographic protocol.
5. Add media upload/download, push notifications, backup/restore, abuse controls, and operational monitoring.
