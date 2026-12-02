#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] inspect PerSourcePenalties and SSH auth failures\n'
  exit 0
fi

echo "=== OpenSSH PerSourcePenalties ==="
if [ "$(id -u)" -eq 0 ]; then
  sshd -T | grep -i persourcepenalties || warn "Not reported."
else
  warn "Run with sudo to inspect sshd -T PerSourcePenalties."
fi

unit="sshd"
[ "$HLS_OS" = "ubuntu" ] && unit="ssh"

echo "=== Failed SSH attempts (last 24h, unit=${unit}) ==="
hits="$(journalctl -u "$unit" --since "24 hours ago" --no-pager \
  2>/dev/null | grep -E 'Failed |Invalid user|penalized' \
  | tail -n 15 || true)"
if [ -n "$hits" ]; then
  printf '%s\n' "$hits"
else
  ok "0 failed SSH attempts logged in the last 24 hours."
fi
