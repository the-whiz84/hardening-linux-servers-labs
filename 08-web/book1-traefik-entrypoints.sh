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
  fail "Pass --dry-run to preview or --apply to update traefik.yaml."
fi

require_root

CONF="/srv/stacks/traefik/traefik.yaml"
[ -r "$CONF" ] || fail "Missing ${CONF}"
backup_file "$CONF"

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] set aliasHeadersStrategy: reject on entryPoints\n'
  printf '[DRY-RUN] restart traefik container and verify logs\n'
  exit 0
fi

python3 - "$CONF" <<'PY'
import sys, yaml

path = sys.argv[1]
data = yaml.safe_load(open(path, encoding="utf-8"))
eps = data.setdefault("entryPoints", {})
for name, cfg in eps.items():
    if isinstance(cfg, dict):
        http = cfg.setdefault("http", {})
        http["aliasHeadersStrategy"] = "reject"
with open(path, "w", encoding="utf-8") as fh:
    yaml.safe_dump(data, fh, sort_keys=False)
PY

(cd /srv/stacks/traefik && docker compose restart traefik)
sleep 3

warns="$(docker logs --since 10s traefik 2>&1 \
  | grep -c 'aliasHeadersStrategy' || true)"
printf 'aliasHeadersStrategy warnings after restart: %s\n' "$warns"
[ "$warns" -eq 0 ] \
  && ok "Traefik restarted with zero aliasHeadersStrategy warnings." \
  || warn "Still saw aliasHeadersStrategy warnings."
