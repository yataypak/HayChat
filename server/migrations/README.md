# PostgreSQL migrations

The numbered `.up.sql` files are applied in lexical order by the official PostgreSQL container's
`/docker-entrypoint-initdb.d` initialization hook when its data directory is empty. Rollback SQL is kept
separately under `server/rollback/` so it is never executed during initialization.

## Local development

From this directory:

```sh
export HAYCHAT_DB_PASSWORD='replace-with-a-local-development-secret'
docker compose up -d postgres
docker compose logs postgres
```

The database port is bound to loopback only. Do not expose this development database to the public internet.

The init hook runs only for a fresh data volume. If you change migrations after the volume has
already been initialized, use a proper migration runner or recreate the disposable local volume.
Do not delete a production volume to apply schema changes.

## Data protection rules

- `messages.ciphertext` and `messages.encrypted_header` are encrypted client payloads.
- Never persist plaintext message content, plaintext attachment metadata, private identity keys,
  session secrets, or raw refresh tokens.
- Store only a SHA-256 hash of refresh tokens and push tokens where applicable.
- Password hashes must be produced by a modern password-hashing function such as Argon2id
  with per-password salt and tuned parameters. Do not use plain SHA-256 for passwords.
- Application authorization must verify active conversation membership before reading,
  sending, acknowledging, or listing messages.
- Database constraints are defense-in-depth, not a replacement for authorization checks.

The schema is an initial foundation. Retention, account deletion, abuse controls, backup/restore,
key transparency, multi-device key changes, and audited E2EE protocol behavior still require
implementation and security review.
