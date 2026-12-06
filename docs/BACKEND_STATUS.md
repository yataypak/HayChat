# HayChat backend foundation

The Go service and first PostgreSQL schema are committed. The repository CI verifies the Go service and applies the migration to a fresh PostgreSQL 17 instance.

## Implemented

- `GET /healthz`: process liveness.
- `GET /readyz`: deliberately returns HTTP 503 until the API is connected to persistent storage.
- `GET /v1/meta`: service name and build version.
- Bounded HTTP timeouts, graceful shutdown, request IDs, JSON errors, and basic response hardening headers.
- Unit tests for the Go HTTP routes and method handling.
- A non-root, multi-stage container build.
- PostgreSQL schema for accounts, registered devices, conversations, memberships, ciphertext-only message records, per-device durable outbox rows, and hashed refresh sessions.
- Local PostgreSQL Compose service with loopback-only port binding.
- CI runs Go tests with the race detector, `go vet`, Go build, applies the SQL migration to PostgreSQL 17, and checks critical tables.

## Run locally

Go service:

```sh
cd server
go test -race ./...
go run .
```

Database:

```sh
cd server
export HAYCHAT_DB_PASSWORD='replace-with-a-local-development-secret'
docker compose up -d postgres
```

The PostgreSQL init hook applies numbered `.up.sql` migrations only when the data volume is first created. See [migrations/README.md](../server/migrations/README.md).

## Not implemented yet

This is not a production messaging backend. The Go API does not yet connect to PostgreSQL. There is no registration/login, token issuance, authenticated WebSocket transport, server-side message delivery, media storage, push notification, or end-to-end encryption. The readiness endpoint stays unavailable so deployment systems cannot mistake this foundation for a fully operational service.

The SQL schema is a data-model foundation, not proof of E2EE. Message payload columns are named and constrained as ciphertext, but client-side encryption, device key management, protocol integration, and security review still need to be implemented.

## Next implementation sequence

1. Connect the Go service to PostgreSQL with bounded connection pools, startup configuration validation, and live readiness checks.
2. Add registration/login, Argon2id password hashing, one-time verification, refresh-token rotation, device revocation, and rate limits.
3. Add authenticated WebSocket sessions, durable outbox dispatch, acknowledgements, reconnect cursors, and idempotent message submission.
4. Add media upload/download with short-lived authorization and push notifications.
5. Integrate an audited end-to-end encryption protocol; do not invent a cryptographic protocol.
