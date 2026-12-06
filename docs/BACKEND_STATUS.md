# HayChat backend foundation

The Go API connects to PostgreSQL through a bounded pgx connection pool. Database schema changes are managed by a separate migration command, not by API startup.

## Implemented

- `GET /healthz`: process liveness.
- `GET /readyz`: live PostgreSQL ping plus exact schema migration version check; HTTP 503 when database or schema is unavailable/out of date.
- `GET /v1/meta`: service name and build version.
- Embedded, numbered SQL migrations with a dedicated command, advisory lock, atomic application, version history, and SHA-256 checksum verification.
- Compose starts PostgreSQL, runs migrations as a one-shot service, then starts the API only after migration success.
- Phone-verification challenge storage: E.164 phone, purpose, keyed 32-byte code digest, expiry, consumption timestamp, maximum attempt count, and hashed request-IP metadata.
- SMS delivery adapter for Twilio with bounded HTTP timeouts, secret-based credentials, and sanitized provider errors.
- `POST /v1/auth/phone/request`: sends signup OTPs with five-minute expiry, per-phone/IP/global throttles, and one-active-code rotation.
- `POST /v1/auth/phone/verify`: atomically consumes a valid OTP and issues a random, short-lived one-time verification grant; only its hash is persisted.
- Verification grants can be consumed transactionally through `verification.ConsumeGrantTx`; the raw grant is returned once and must be protected as a bearer credential.
- `POST /v1/auth/register`: consumes a valid signup grant in the same transaction that creates the account, device, and refresh session.
- `POST /v1/auth/login`: verifies Argon2id password hashes and creates a new device session.
- `POST /v1/auth/refresh`: rotates opaque refresh tokens transactionally; reuse of an old token fails.
- `POST /v1/auth/logout`: revokes a refresh session.
- `GET /v1/devices` and `DELETE /v1/devices/{deviceID}`: authenticated device inventory and revocation; revocation invalidates the device sessions immediately.
- Login attempts are throttled by keyed phone/IP hashes (5 attempts per phone and 30 per IP per 15 minutes); active devices are capped at 10 per account.
- Access tokens are short-lived HS256 JWTs (15 minutes); refresh tokens are random opaque credentials stored only as SHA-256 hashes (30 days).
- Bounded HTTP timeouts, graceful shutdown, request IDs, and response hardening headers.
- Unit tests for routes and migration filename validation.
- CI runs Go tests with the race detector, `go vet`, Go builds, applies migrations through the actual runner against PostgreSQL 17, and verifies critical tables and migration history.
- PostgreSQL schema for accounts, devices, conversations, memberships, ciphertext-only message records, per-device outbox rows, and hashed refresh sessions.

## Run locally

```sh
cd server
export HAYCHAT_DB_PASSWORD='replace-with-a-local-development-secret'
docker compose up --build -d
docker compose logs -f api
```

The API is available at `http://127.0.0.1:8080`. Check `/healthz` for liveness and `/readyz` for database plus schema readiness. Both host ports are loopback-bound.

## Not implemented yet

This is not a production messaging backend. Phone OTP request/verification, Twilio delivery, registration/login, access-token issuance, refresh rotation, and logout are implemented as backend foundations. Authenticated WebSocket transport, server-side message submission/delivery, media storage, push notifications, device-management APIs, auth rate limits, and end-to-end encryption are not implemented. Do not treat this backend as production-ready until those controls and a security review are complete.

The SQL schema is a data-model foundation, not proof of E2EE. Client key management, an audited protocol, and security review remain necessary.

## Next implementation sequence

1. Add authentication middleware, per-IP/per-account login throttling, device listing/revocation, and security tests for concurrent refresh-token reuse.
3. Add authenticated WebSocket sessions, durable outbox dispatch, acknowledgements, reconnect cursors, and idempotent message submission.
4. Integrate an audited end-to-end encryption protocol; do not invent a cryptographic protocol.
5. Add media upload/download, push notifications, backup/restore, abuse controls, and operational monitoring.
