# HayChat backend foundation

The Go API connects to PostgreSQL through a bounded pgx connection pool. Database schema changes are managed by a separate migration command, not by API startup.

## Implemented

- `GET /healthz`: process liveness.
- `GET /readyz`: live PostgreSQL ping plus exact schema migration version check; HTTP 503 when database or schema is unavailable/out of date.
- `GET /v1/meta`: service name and build version.
- Embedded, numbered SQL migrations with a dedicated migration command, advisory lock, atomic application, version history, and SHA-256 checksum verification.
- Compose starts PostgreSQL, runs migrations as a one-shot service, then starts the API only after migration success.
- Phone OTP request/verification with keyed HMAC-SHA256 digests, five-minute expiry, bounded attempts, throttling, Twilio delivery, and one-time verification grants.
- Registration/login with Argon2id password hashing, short-lived access JWTs, rotating opaque refresh tokens, logout, login throttling, and device revocation.
- Authenticated conversation listing: `GET /v1/conversations`.
- Authenticated encrypted-message history: `GET /v1/conversations/{conversationID}/messages`, with bounded pagination.
- Authenticated message submission: `POST /v1/conversations/{conversationID}/messages`. The API accepts base64 ciphertext and encrypted headers only, verifies active conversation membership and device ownership, and uses the sender-device/client-message ID pair for idempotency.
- Message persistence and per-active-recipient-device outbox row creation happen in one PostgreSQL transaction.
- Message schema stores ciphertext and encrypted headers, not plaintext message bodies.
- Bounded HTTP timeouts, graceful shutdown, request IDs, response hardening headers.
- CI runs Go tests with the race detector, `go vet`, Go builds, applies migrations against PostgreSQL 17, and verifies critical tables and migration history.

## Run locally

```sh
cd server
export HAYCHAT_DB_PASSWORD='replace-with-a-local-development-secret'
docker compose up --build -d
docker compose logs -f api
```

The API is available at `http://127.0.0.1:8080`. Check `/healthz` for liveness and `/readyz` for database plus schema readiness. Both host ports are loopback-bound.

## Not implemented yet

This is not a production-ready messenger. The Flutter app still uses its preview-only chat repository and does not yet call these conversation/message endpoints. There is no authenticated WebSocket transport, outbox dispatcher, delivery/read acknowledgement processing, reconnect cursor, push notification service, media upload/download, group membership management, or production E2EE key/session protocol. The server accepts opaque ciphertext fields, but that does not mean the app currently encrypts messages end to end. Do not claim E2EE until an audited protocol is integrated and tested.

The current direct-message/group database schema is a foundation. Production deployment requires a security review, operational monitoring, trusted-proxy configuration, abuse controls, backup/restore testing, and load testing.

## Next implementation sequence

1. Add integration tests against PostgreSQL for membership isolation, idempotent sends, cursor pagination, and outbox fan-out.
2. Connect the Flutter app to authenticated conversation and message REST endpoints; persist pending sends locally.
3. Add an authenticated WebSocket gateway, outbox dispatcher, acknowledgements, delivery/read receipts, and reconnect cursors.
4. Integrate an audited end-to-end encryption protocol; do not invent a cryptographic protocol.
5. Add media upload/download, push notifications, calls, backup/restore, abuse controls, and operational monitoring.
