#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os ubuntu

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] inspect aa-enabled and aa-status profile counts\n'
  exit 0
fi

echo "=== AppArmor kernel status ==="
if command -v aa-enabled >/dev/null 2>&1 && aa-enabled; then
  ok "AppArmor is enabled."
else
  warn "AppArmor is not active."
fi

if [ "$(id -u)" -ne 0 ]; then
  warn "Run with sudo for full aa-status profile counts."
  exit 0
fi

echo "=== AppArmor profile summary ==="
aa-status 2>/dev/null | grep -E \
  '(module is|profiles are|processes are|processes have)'
