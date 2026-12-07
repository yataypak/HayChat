# HayChat Matrix homeserver (self-hosted)

This deployment uses the upstream Element-maintained Synapse homeserver, PostgreSQL and Caddy.
It is intended for the HayChat Oracle ARM64 VM and the DuckDNS hostname selected for the project.

## Permanent identity

- Matrix server name: `haychat.duckdns.org`
- Client/API URL: `https://haychat.duckdns.org`

**Do not change the Matrix server name after creating accounts.** Matrix user IDs permanently include it.

## Important current status

These files are deployment infrastructure, not proof that the server is installed or running.
The Oracle VM still needs Docker, DNS reachability, open TCP ports 80/443, generated Synapse
configuration and a first deployment. Do not put secrets in Git.

## Prerequisites

- Ubuntu 24.04 LTS ARM64 recommended. The existing VM reports Ubuntu 20.04; upgrade/rebuild
  only after a backup and a deliberate maintenance decision.
- DuckDNS A record points to the VM public IPv4.
- Oracle Cloud ingress rules allow TCP 80 and 443. SSH (22) should be restricted to the
  administrator's IP. Do not expose 8008 or PostgreSQL 5432.
- Docker Engine and the Compose plugin installed.

## First-time setup

1. Copy `.env.example` to `.env` and set a unique database password. Keep `.env` private.
2. Generate the Synapse configuration, using the permanent server name:

   ```sh
   mkdir -p synapse-data
   docker run --rm -it -v "$PWD/synapse-data:/data" \
     -e SYNAPSE_SERVER_NAME=haychat.duckdns.org \
     -e SYNAPSE_REPORT_STATS=no \
     ghcr.io/element-hq/synapse:latest generate
   ```

3. Edit `synapse-data/homeserver.yaml`:
   - Set `public_baseurl: "https://haychat.duckdns.org/"`.
   - Change the database section to PostgreSQL:
     ```yaml
     database:
       name: psycopg2
       args:
         user: synapse
         password: "THE_SAME_VALUE_AS_POSTGRES_PASSWORD"
         database: synapse
         host: postgres
         cp_min: 5
         cp_max: 10
     ```
   - Keep the client listener on port 8008 with `tls: false` and `x_forwarded: true`.
   - Disable open registration until the account policy and abuse protections are configured:
     `enable_registration: false`.
   - This product decision is closed federation. Do not expose federation endpoints or port 8448.
4. Start the stack:

   ```sh
   docker compose up -d
   docker compose ps
   docker compose logs --tail=100 synapse
   ```

Caddy obtains and renews HTTPS certificates automatically when DNS and public ports 80/443
are correctly configured.

## First administrator

Create the first admin only after Synapse is healthy:

```sh
docker compose exec synapse register_new_matrix_user \
  -c /data/homeserver.yaml http://localhost:8008
```

The command prompts for username and password. Never commit credentials.

## Email sign-in policy

The Flutter client can submit Matrix user, email or phone identifiers, but the server must
have matching account identifiers. Email/password login only works for an email address
already associated with that Matrix account and supported by the homeserver's 3PID login
configuration. Disabling verification codes does not create or verify that association.
Do not promise email login until it is tested against this deployed server.

For the requested no-code ordinary login, keep password login enabled. Keep account recovery
separate and configure a trusted email delivery/identity service before offering email-based
password reset. SMS identifiers are not enabled by this deployment.

## Security and operations

- Back up both PostgreSQL and Synapse media/signing-key data.
- Keep `.env`, `homeserver.yaml`, signing keys and database dumps out of Git.
- Do not expose Synapse admin APIs, PostgreSQL or port 8008 publicly.
- Pin tested image versions before production rollout; `latest` is only a bootstrap placeholder.
- The current VM is 1 OCPU / 6 GB RAM. Monitor memory, disk and database growth.
- Federation is intentionally not exposed in this deployment. Revisit only if the product
  architecture is explicitly changed.
