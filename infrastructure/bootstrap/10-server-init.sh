#!/usr/bin/env bash
# ============================================================================
# 10-server-init.sh : MANAGER (node-01, 10.10.0.10)
#   1. Install Docker
#   2. `docker swarm init` (advertise sur l'IP LAN)
#   3. Create overlay socia_net (10.100.0.0/24)
#   4. Apply firewall isolation (DOCKER-USER : DROP 10.100.0.0/24 <-> 10.10.0.0/24)
#   5. Print join tokens (à copier pour les workers)
# ============================================================================
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "ERR: run as root (sudo)" >&2
  exit 1
fi

HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$HERE/../.." && pwd)"

ADVERTISE_IP="${ADVERTISE_IP:-10.10.0.10}"
OVERLAY_SUBNET="${OVERLAY_SUBNET:-10.100.0.0/24}"
OVERLAY_NAME="${OVERLAY_NAME:-socia_net}"

# 1) Docker
bash "$HERE/00-common-install-docker.sh"

# 2) Swarm init
if docker info 2>/dev/null | grep -q 'Swarm: active'; then
  echo "==> Swarm already initialized"
else
  echo "==> docker swarm init --advertise-addr $ADVERTISE_IP"
  docker swarm init --advertise-addr "$ADVERTISE_IP"
fi

# 3) Overlay network
if docker network inspect "$OVERLAY_NAME" >/dev/null 2>&1; then
  echo "==> Overlay $OVERLAY_NAME already exists"
else
  echo "==> Creating overlay $OVERLAY_NAME ($OVERLAY_SUBNET)"
  docker network create \
    --driver overlay --attachable \
    --subnet "$OVERLAY_SUBNET" \
    "$OVERLAY_NAME"
fi

# 4) Firewall isolation (persistent via systemd)
bash "$REPO_ROOT/infrastructure/firewall/isolation.sh"

# 5) Tokens
mkdir -p /root/soc-ia
docker swarm join-token worker  -q > /root/soc-ia/worker-join-token
docker swarm join-token manager -q > /root/soc-ia/manager-join-token
chmod 600 /root/soc-ia/*

cat <<EOF

============================================================
  Swarm manager ready on $ADVERTISE_IP
  Overlay : $OVERLAY_NAME ($OVERLAY_SUBNET)
------------------------------------------------------------
  WORKER JOIN (run on each worker as root):
    docker swarm join --token \
      $(docker swarm join-token worker -q) \
      $ADVERTISE_IP:2377

  Or use the helper:
    sudo ADVERTISE_IP=$ADVERTISE_IP \
         TOKEN=$(docker swarm join-token worker -q) \
         bash infrastructure/bootstrap/20-worker-join.sh
============================================================
EOF
