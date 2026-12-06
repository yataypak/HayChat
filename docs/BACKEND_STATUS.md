# HayChat backend foundation

The Go service now has an optional PostgreSQL connection using a bounded pgx connection pool. When `DATABASE_URL` is configured, startup verifies the database connection and `GET /readyz` performs a bounded live ping. Without a database URL, the API can still serve liveness and metadata, but readiness correctly remains HTTP 503.

## Implemented

- `GET /healthz`: process liveness.
- `GET /readyz`: live PostgreSQL ping when configured; HTTP 503 when database configuration or connectivity is absent.
- `GET /v1/meta`: service name and build version.
- PostgreSQL connection pool with bounded size and connection lifetimes.
- Startup connection validation and graceful pool closure.
- Bounded HTTP timeouts, graceful HTTP shutdown, request IDs, JSON errors, and basic response hardening headers.
- Unit tests for HTTP routes, readiness without storage, and missing database configuration.
- A non-root, multi-stage container build.
- PostgreSQL schema for accounts, registered devices, conversations, memberships, ciphertext-only message records, per-device durable outbox rows, and hashed refresh sessions.
- Local Compose stack for PostgreSQL and API; both ports are loopback-bound on the host.
- CI runs Go tests with the race detector, `go vet`, Go build, applies the SQL migration to PostgreSQL 17, and checks critical tables.

## Run locally

```sh
cd server
export HAYCHAT_DB_PASSWORD='replace-with-a-local-development-secret'
docker compose up --build -d
docker compose logs -f api
```

The API is available at `http://127.0.0.1:8080`. Check `/healthz` for process liveness and `/readyz` for database readiness. The PostgreSQL init hook applies numbered `.up.sql` migrations only when the data volume is first created. See [migrations/README.md](../server/migrations/README.md).

For running the Go process directly without Compose, set `DATABASE_URL` to a reachable PostgreSQL database. If it is omitted, the process starts in liveness-only mode and readiness remains unavailable.

## Not implemented yet

This is not a production messaging backend. The Go API now connects to PostgreSQL, but it does not yet implement registration/login, token issuance, authenticated WebSocket transport, server-side message submission/delivery, media storage, push notifications, or end-to-end encryption. The current readiness check verifies database connectivity only; it does not verify migration version or application-level schema compatibility.

The SQL schema is a data-model foundation, not proof of E2EE. Message payload columns are named and constrained as ciphertext, but client-side encryption, device key management, protocol integration, and security review still need to be implemented.

## Next implementation sequence

1. Add migration version tracking and a controlled migration runner.
2. Add registration/login, Argon2id password hashing, one-time verification, refresh-token rotation, device revocation, and rate limits.
3. Add authenticated WebSocket sessions, durable outbox dispatch, acknowledgements, reconnect cursors, and idempotent message submission.
4. Add media upload/download with short-lived authorization and push notifications.
5. Integrate an audited end-to-end encryption protocol; do not invent a cryptographic protocol.
