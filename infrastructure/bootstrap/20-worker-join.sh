#!/usr/bin/env bash
# ============================================================================
# 20-worker-join.sh : WORKER (node-02, node-03)
#   1. Install Docker
#   2. `docker swarm join` avec TOKEN + MANAGER_IP
#   3. Applique les règles firewall isolation
#
# Usage:
#   sudo ADVERTISE_IP=10.10.0.10 TOKEN=SWMTKN-1-... bash 20-worker-join.sh
# ============================================================================
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "ERR: run as root (sudo)" >&2
  exit 1
fi

: "${ADVERTISE_IP:?ADVERTISE_IP (manager IP) required}"
: "${TOKEN:?TOKEN (worker join token) required}"

HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$HERE/../.." && pwd)"

bash "$HERE/00-common-install-docker.sh"

if docker info 2>/dev/null | grep -q 'Swarm: active'; then
  echo "==> Node already part of a swarm"
else
  echo "==> Joining swarm at $ADVERTISE_IP:2377"
  docker swarm join --token "$TOKEN" "$ADVERTISE_IP:2377"
fi

bash "$REPO_ROOT/infrastructure/firewall/isolation.sh"

echo "==> Node ready. Info:"
docker info 2>/dev/null | grep -E 'Swarm|Node|Manager' || true
