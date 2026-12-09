#!/usr/bin/env bash
# ============================================================================
# 00-common-install-docker.sh
# Installe Docker CE + docker compose plugin (idempotent) sur Ubuntu/Debian/Pop!_OS.
# Ajoute l'utilisateur courant (ou $SUDO_USER) au groupe docker.
# À exécuter avec sudo.
# ============================================================================
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "ERR: run as root (sudo)" >&2
  exit 1
fi

TARGET_USER="${SUDO_USER:-${USER:-root}}"

# Détection distro : on utilise le repo Ubuntu (Pop!_OS ≡ ubuntu jammy/noble).
# shellcheck source=/dev/null
. /etc/os-release
CODENAME="${UBUNTU_CODENAME:-${VERSION_CODENAME:-noble}}"
case "$ID" in
  ubuntu|debian|pop) : ;;
  *) echo "ERR: distro $ID non supportée par ce script" >&2; exit 1 ;;
esac

echo "==> [$ID/$CODENAME] apt update + prerequisites"
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq ca-certificates curl gnupg lsb-release

if ! command -v docker >/dev/null 2>&1; then
  echo "==> Installing Docker CE from official repo"
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
    | gpg --dearmor --yes -o /etc/apt/keyrings/docker.gpg
  chmod a+r /etc/apt/keyrings/docker.gpg
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
https://download.docker.com/linux/ubuntu ${CODENAME} stable" \
    > /etc/apt/sources.list.d/docker.list
  apt-get update -qq
  apt-get install -y -qq \
    docker-ce docker-ce-cli containerd.io \
    docker-buildx-plugin docker-compose-plugin
else
  echo "==> docker already installed: $(docker --version)"
fi

systemctl enable --now docker

if id -nG "$TARGET_USER" | grep -qw docker; then
  echo "==> $TARGET_USER already in docker group"
else
  echo "==> Adding $TARGET_USER to docker group"
  usermod -aG docker "$TARGET_USER"
  echo "NOTE: log out/in (or 'newgrp docker') to use docker without sudo."
fi

docker --version
docker compose version
