#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os ubuntu
require_book1_stack

APPLY=0
for arg in "$@"; do
  case "$arg" in
    --apply) APPLY=1 ;;
    --dry-run) ;;
    *) fail "Usage: $0 [--dry-run | --apply]" ;;
  esac
done

if [ "$DRY_RUN" -eq 0 ] && [ "$APPLY" -eq 0 ]; then
  fail "Pass --dry-run to preview or --apply to update stacks."
fi

require_root

echo "=== Pre-patch Restic snapshot ==="
run systemctl start restic-backup.service
if [ "$DRY_RUN" -eq 0 ]; then
  journalctl -u restic-backup.service -n 3 --no-pager
fi

echo "=== Verify Traefik COMPOSE_FILE guard ==="
if [ -r /srv/stacks/traefik/.env ] && \
  grep -q '^COMPOSE_FILE=' /srv/stacks/traefik/.env; then
  ok "COMPOSE_FILE set in /srv/stacks/traefik/.env"
else
  fail "Add COMPOSE_FILE to /srv/stacks/traefik/.env first."
fi

echo "=== Pull pinned images and recreate stacks ==="
stacks=(traefik data-tier miniflux vaultwarden monitoring dozzle)
for s in "${stacks[@]}"; do
  if [ -d "/srv/stacks/${s}" ]; then
    (
      cd "/srv/stacks/${s}"
      run docker compose pull -q
      run docker compose up -d
    )
  fi
done

echo "=== Container status and rollback reference ==="
if [ "$DRY_RUN" -eq 0 ]; then
  docker ps --format 'table {{.Names}}\t{{.Status}}'
  git -C /srv/stacks log -n 3 --oneline
fi
