#!/usr/bin/env bash
set -euo pipefail

# Installs Docker Engine and the Compose plugin on Ubuntu ARM64/AMD64.
# Run as a sudo-capable user on the HayChat VM.
if [[ "$(id -u)" -eq 0 ]]; then
  SUDO=""
else
  SUDO="sudo"
fi

. /etc/os-release
if [[ "$ID" != "ubuntu" ]]; then
  echo "This bootstrap script supports Ubuntu only." >&2
  exit 1
fi

 $SUDO apt-get update
 $SUDO apt-get install -y ca-certificates curl
 $SUDO install -m 0755 -d /etc/apt/keyrings
 $SUDO curl -fsSL "https://download.docker.com/linux/ubuntu/gpg" -o /etc/apt/keyrings/docker.asc
 $SUDO chmod a+r /etc/apt/keyrings/docker.asc
ARCH="$(dpkg --print-architecture)"
CODENAME="$VERSION_CODENAME"
echo "deb [arch=${ARCH} signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu ${CODENAME} stable" | ${SUDO} tee /etc/apt/sources.list.d/docker.list >/dev/null
${SUDO} apt-get update
${SUDO} apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
${SUDO} docker version
${SUDO} docker compose version
