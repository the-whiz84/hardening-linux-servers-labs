#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] inspect listening TCP/UDP sockets and units\n'
  exit 0
fi

echo "=== Listening TCP and UDP sockets ==="
ss -tulpn

echo "=== Socket-to-unit mapping ==="
if [ "$(id -u)" -ne 0 ]; then
  warn "Run with sudo to resolve every owning PID and systemd unit."
  exit 0
fi

pids="$(ss -tulpn | grep -oE 'pid=[0-9]+' | cut -d= -f2 \
  | sort -un || true)"
for pid in $pids; do
  unit="$(systemctl status "$pid" --no-pager 2>/dev/null \
    | head -n 1 | sed 's/^[[:space:]]*//' || true)"
  comm="$(ps -p "$pid" -o comm= 2>/dev/null || echo unknown)"
  printf 'pid=%-7s %-18s %s\n' "$pid" "$comm" "${unit:-no-unit}"
done
