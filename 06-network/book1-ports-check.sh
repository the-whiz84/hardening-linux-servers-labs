#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os ubuntu
require_book1_stack

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] check Book 1 Docker port bindings and DOCKER-USER\n'
  exit 0
fi

TS_IP="${TAILSCALE_IP:-$(tailscale ip -4 2>/dev/null | head -n 1)}"
echo "=== Book 1 published container ports ==="
docker ps --format '{{.Names}}: {{.Ports}}' | sort

echo "=== Verify private ports bind only to ${TS_IP:-tailscale} ==="
bad="$(ss -tlnp 2>/dev/null \
  | grep -E ':(8443|9443)[[:space:]]' \
  | grep -E '0\.0\.0\.0:|\[::\]:' || true)"
if [ -n "$bad" ]; then
  fail "Private port exposed on wildcard address: ${bad}"
else
  ok "Ports 8443 and 9443 are bound off wildcard interfaces."
fi

if [ "$(id -u)" -eq 0 ]; then
  echo "=== DOCKER-USER chain ==="
  iptables -L DOCKER-USER -n -v 2>/dev/null | head -n 10 || true
fi
