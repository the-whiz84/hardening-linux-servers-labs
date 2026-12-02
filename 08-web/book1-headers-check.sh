#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os ubuntu
require_book1_stack

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] verify Traefik headers and alias-header 400\n'
  exit 0
fi

HOST="${1:-}"
if [ -z "$HOST" ] && [ -r /srv/stacks/miniflux/compose.yaml ]; then
  HOST="$(grep -oE 'Host\(`[^`]+`\)' /srv/stacks/miniflux/compose.yaml \
    | head -n 1 | sed 's/Host(`//; s/`)//')"
fi
[ -n "$HOST" ] || fail "Usage: $0 <public-hostname>"

echo "=== Security headers on https://${HOST}/healthcheck ==="
hdrs='^(HTTP/|strict-transport|permissions-policy|x-frame|x-content)'
curl -sS -I --resolve "${HOST}:443:127.0.0.1" \
  "https://${HOST}/healthcheck" | grep -iE "$hdrs"

echo "=== Alias-header spoofing test (expect HTTP 400) ==="
code="$(curl -sS -o /dev/null -w '%{http_code}' \
  --resolve "${HOST}:443:127.0.0.1" \
  -H 'X_Forwarded_For: 192.0.2.1' \
  "https://${HOST}/healthcheck")"
printf 'Alias header HTTP status: %s\n' "$code"
[ "$code" = "400" ] \
  && ok "Traefik rejected aliased header with HTTP 400." \
  || warn "Expected HTTP 400, got ${code}."
