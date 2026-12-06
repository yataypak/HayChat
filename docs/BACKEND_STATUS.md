# HayChat backend foundation

The first Go service slice is intentionally small and dependency-free.

## Included

- `GET /healthz`: process liveness.
- `GET /readyz`: deliberately returns HTTP 503 until persistent storage and migrations are connected.
- `GET /v1/meta`: service name and build version.
- Bounded HTTP timeouts, graceful shutdown, request IDs, JSON errors, and basic response hardening headers.
- Unit tests for the routes and method handling.
- A non-root, multi-stage container build.

## Run locally

```sh
cd server
go test ./...
go run .
```

Then check `http://localhost:8080/healthz`.

## Not implemented yet

This is not a production messaging backend. There is no registration/login, token issuance, database, WebSocket transport, media storage, push notification, message persistence, or end-to-end encryption yet. The readiness endpoint stays unavailable so deployment systems cannot mistake this foundation for a fully operational service.

## Next implementation sequence

1. PostgreSQL schema and migrations for accounts, devices, conversations, members, messages, and durable outbox.
2. Password hashing, verified session/token lifecycle, rate limits, and account recovery.
3. Authenticated WebSocket gateway with per-device sessions, acknowledgements, reconnect cursors, and idempotent message submission.
4. Media upload/download with short-lived authorization.
5. Audited end-to-end encryption protocol integration; do not invent a cryptographic protocol.
