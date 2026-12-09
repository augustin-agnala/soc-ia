#!/usr/bin/env bash
# ============================================================================
# ci/deploy.sh : exécuté par la CI GitLab (image alpine).
#   1. rsync le repo vers le manager (~/soc-ia)
#   2. crée l'overlay socia_net s'il n'existe pas
#   3. `docker stack deploy` chaque dossier stacks/*/ (hors _template)
#   4. supprime les stacks dont le dossier n'existe plus
# ============================================================================
set -euo pipefail

: "${DEPLOY_USER:?}"
: "${DEPLOY_HOST:?}"
: "${REMOTE_DIR:=/home/$DEPLOY_USER/soc-ia}"

REMOTE="$DEPLOY_USER@$DEPLOY_HOST"
SSH_OPTS=(-o StrictHostKeyChecking=yes -o UserKnownHostsFile="$HOME/.ssh/known_hosts")

echo "==> Preparing remote dir $REMOTE:$REMOTE_DIR"
# shellcheck disable=SC2029  # expansion côté client voulue
ssh "${SSH_OPTS[@]}" "$REMOTE" "mkdir -p '$REMOTE_DIR'"

echo "==> rsync repo to $REMOTE:$REMOTE_DIR"
rsync -az --delete \
  --exclude='.git' --exclude='.gitlab-ci.yml' \
  -e "ssh ${SSH_OPTS[*]}" \
  ./ "$REMOTE:$REMOTE_DIR/"

echo "==> Deploying stacks on manager"
ssh "${SSH_OPTS[@]}" "$REMOTE" REMOTE_DIR="$REMOTE_DIR" bash -s <<'REMOTE_EOF'
set -euo pipefail
cd "$REMOTE_DIR"

# Ensure overlay network exists (idempotent).
if ! docker network inspect socia_net >/dev/null 2>&1; then
  echo "--> Creating overlay socia_net (10.100.0.0/24)"
  docker network create \
    --driver overlay --attachable \
    --subnet 10.100.0.0/24 \
    socia_net
fi

# Deploy each stack (folder under stacks/ with docker-compose.yml, skip _template).
declare -A WANT
for dir in stacks/*/; do
  name=$(basename "$dir")
  [ "$name" = "_template" ] && continue
  compose="$dir/docker-compose.yml"
  [ -f "$compose" ] || continue
  stack="soc_${name}"
  WANT[$stack]=1
  echo "--> Deploying stack $stack ($compose)"
  docker stack deploy \
    --compose-file "$compose" \
    --with-registry-auth \
    --detach=true \
    "$stack"
done

# Remove stacks that no longer exist in the repo.
current=$(docker stack ls --format '{{.Name}}' | (grep '^soc_' || true))
for st in $current; do
  if [ -z "${WANT[$st]+x}" ]; then
    echo "--> Removing orphan stack $st"
    docker stack rm "$st"
  fi
done

echo "==> Done. Current stacks:"
docker stack ls
REMOTE_EOF
