# PostgreSQL migrations

HayChat migrations are embedded in the Go binary and applied by the explicit `go run ./cmd/migrate`
command (or the `haychat-migrate` container). The runner takes a PostgreSQL advisory lock,
applies all pending migrations in one transaction, and records each version, filename, and SHA-256
checksum in `schema_migrations`. Re-running it is safe: already-applied migrations are skipped,
and editing an applied migration causes a hard error. Add a new numbered `.up.sql` file instead.

The current schema includes phone-verification challenges and one-time verification grants, account/device/session tables with optional unique email and username login aliases, ciphertext-only message and outbox tables, and privacy-preserving identifier/IP login-throttle metadata. OTP codes are stored only as keyed HMAC digests; successful verification grants are stored only as SHA-256 hashes. The API can deliver signup codes through the Twilio adapter. The raw verification grant and refresh token are returned only once to the client.

Rollback SQL is kept separately under `server/rollback/`; the runner never executes rollback files.
Schema changes should be forward-only and reviewed before deployment.

## Local development

From the `server` directory:

```sh
export HAYCHAT_DB_PASSWORD='replace-with-a-local-development-secret'
export HAYCHAT_OTP_HMAC_SECRET="$(openssl rand -base64 32)"
export HAYCHAT_ACCESS_TOKEN_SECRET="$(openssl rand -base64 32)"
# Configure Twilio secrets only when real SMS delivery is required.
export TWILIO_ACCOUNT_SID='your-account-sid'
export TWILIO_AUTH_TOKEN='your-auth-token'
export TWILIO_FROM_NUMBER='+15005550006'
docker compose up --build -d
docker compose logs -f api
```

Compose starts PostgreSQL, runs the one-shot migration container, and starts the API only after
migrations succeed. The API is available at `http://127.0.0.1:8080`; PostgreSQL and API host ports
are bound to loopback. Do not expose this development database to the public internet.

For an existing database, run `DATABASE_URL='postgres://…' go run ./cmd/migrate` from `server/`.
Do not delete a production volume to apply schema changes.

## Data protection rules

- `messages.ciphertext` and `messages.encrypted_header` are encrypted client payloads.
- Never persist plaintext message content, plaintext attachment metadata, private identity keys,
  session secrets, raw refresh tokens, or plaintext verification codes.
- Store only a SHA-256 hash of refresh tokens and push tokens where applicable. Verification-code
  digests must be keyed (HMAC) with a server secret; a plain hash of a short numeric code is unsafe.
- Password hashes use Argon2id with a per-password random salt and bounded verification parameters. Do not use plain SHA-256 for passwords.
- Keep `HAYCHAT_OTP_HMAC_SECRET` and `HAYCHAT_ACCESS_TOKEN_SECRET` independent, random, and at least 32 bytes. Keep Twilio credentials in a secret manager; never commit them.
- Application authorization must verify active conversation membership before reading,
  sending, acknowledging, or listing messages.
- Database constraints are defense-in-depth, not a replacement for authorization checks.

The schema is an initial foundation. Retention, account deletion, abuse controls, backup/restore,
key transparency, multi-device key changes, and audited E2EE protocol behavior still require
implementation and security review.
