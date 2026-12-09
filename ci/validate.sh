#!/usr/bin/env bash
# ci/validate.sh : validate every stacks/*/docker-compose.yml (skip _template).
set -euo pipefail

found=0
for f in stacks/*/docker-compose.yml; do
  [ -f "$f" ] || continue
  case "$f" in stacks/_template/*) continue ;; esac
  echo "==> validating $f"
  docker compose -f "$f" config >/dev/null
  found=$((found + 1))
done
echo "OK: $found stack(s) validated"
