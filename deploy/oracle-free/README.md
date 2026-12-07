# HayChat public server — Oracle Cloud Always Free

This is a self-hosted Matrix Synapse + PostgreSQL + Caddy deployment intended for an Oracle Cloud Always Free Ampere VM. It does not make GitHub itself act as a chat server.

## Free-tier target

Oracle currently documents Always Free Ampere A1 capacity equivalent to 2 OCPUs and 12 GB RAM per tenancy, plus 200 GB total block-volume capacity. Availability is not guaranteed in every region; OCI may report "out of host capacity". Oracle also documents reclamation of idle Always Free compute instances. Check the current official terms before relying on it:
- https://www.oracle.com/tr/cloud/free/
- https://docs.oracle.com/en-us/iaas/Content/FreeTier/freetier_topic-Always_Free_Resources.htm

The free allowance is a provider offer, not a service-level guarantee. It is suitable for an initial public beta, not a guaranteed high-availability production service. Media storage and outbound traffic are finite; monitor usage and keep independent backups.

## Important account boundary

A cloud tenancy must be created and identity/payment verification completed by the account owner. This repository cannot create an OCI account, accept terms, verify identity, reserve a VM/IP, or obtain credentials on the user's behalf. Do not send cloud passwords, private SSH keys, API tokens, or payment details in chat or commit them to GitHub.

## Hostname

No paid domain is required for the initial beta. Use a free IP-based hostname such as `<reserved-public-ip>.sslip.io`; it resolves to the IP address. This is a third-party DNS convenience, not a domain you own, so it may be replaced later with a DuckDNS hostname or a purchased domain. A stable reserved public IP is required. Caddy obtains and renews HTTPS certificates automatically when the hostname resolves publicly and ports 80/443 are reachable.

## OCI VM prerequisites

Create an Ubuntu 22.04/24.04 Ampere A1 VM in your tenancy's home region, staying within the Always Free allowance (maximum aggregate 2 OCPUs / 12 GB RAM for the A1 free allocation). Allocate a reserved public IPv4 address. Configure the VCN security list / network security group and host firewall to allow inbound TCP 22, 80 and 443. Keep SSH restricted to your own IP where possible.

## Prepare the VM

1. Copy this `deploy/oracle-free` directory to the VM.
2. Install Docker Engine and the Docker Compose plugin using Docker's official Ubuntu instructions: https://docs.docker.com/engine/install/ubuntu/
3. In this directory, create `.env` from `.env.example`, set `HAYCHAT_DOMAIN` to `<reserved-public-ip>.sslip.io`, and replace `POSTGRES_PASSWORD` with a unique random secret.
4. Create the Synapse config directory and generate the initial config:

```bash
mkdir -p synapse
docker run --rm -it -v "$PWD/synapse:/data" \
  -e SYNAPSE_SERVER_NAME="$(grep '^HAYCHAT_DOMAIN=' .env | cut -d= -f2)" \
  -e SYNAPSE_REPORT_STATS=no \
  matrixdotorg/synapse:latest generate
```

5. Edit `synapse/homeserver.yaml`: set `public_baseurl` to `https://YOUR_HOSTNAME/`; set `listeners` to expose port 8008 on `0.0.0.0` with the `client` and `federation` resources; configure the PostgreSQL database using the compose service name `postgres`, database/user `synapse`, password from `.env`, and host port 5432; disable the default SQLite database. Keep the generated signing key private.
6. For a public beta, explicitly decide the registration policy before opening registration. Open registration attracts bots and abuse. Prefer registration tokens or a verified registration flow until rate limits, moderation, reporting, and account recovery are ready.
7. Start the stack:

```bash
docker compose --env-file .env up -d
docker compose ps
docker compose logs -f synapse caddy
```

## Production checklist before inviting users

- Set up tested off-server encrypted backups for PostgreSQL and the Synapse signing/configuration keys.
- Configure registration tokens or CAPTCHA/verification and abuse reporting/moderation.
- Configure push notifications (UnifiedPush first; Google FCM may require additional project configuration).
- Configure TURN for reliable calls across restrictive networks.
- Set upload/media limits, retention policy, rate limits, monitoring and disk alerts.
- Pin tested container image versions instead of using `latest`.
- Confirm federation, client login, message delivery, encrypted rooms, media upload/download and restore procedures from a second network/device.

This stack is a deployment foundation only. It does not by itself finish the HayChat rebrand, FluffyChat source migration, mobile APK build, push setup, TURN setup, or a production security review.


## GitHub Actions deployment

After the first VM bootstrap and after creating `.env` plus `synapse/homeserver.yaml` on the VM, add these repository Actions secrets under **Settings → Secrets and variables → Actions**:

- `OCI_HOST`: reserved public IPv4 address
- `OCI_USER`: SSH user on the VM
- `OCI_SSH_PRIVATE_KEY`: private SSH key used by GitHub Actions
- `OCI_SSH_KNOWN_HOSTS`: verified SSH host-key line for that VM (obtain and verify it from a trusted channel; do not blindly trust an unverified `ssh-keyscan` result)
- `OCI_DEPLOY_PATH`: absolute deployment directory on the VM

Then open **Actions → Deploy HayChat public server → Run workflow**. The workflow copies the Compose/Caddy deployment files and restarts the containers. It deliberately does not overwrite the VM's `.env` or Synapse data/configuration directory.

Never place these secrets in source files or commit them. GitHub Actions cannot provision the OCI tenancy or create the VM; the account owner must complete that one-time provider setup.
