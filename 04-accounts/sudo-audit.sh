#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] inspect sudo implementation, sudoers.d, NOPASSWD\n'
  exit 0
fi

echo "=== sudo implementation ==="
sudo --version 2>&1 | head -n 2

echo "=== sudoers syntax and drop-ins ==="
if [ "$(id -u)" -ne 0 ]; then
  warn "Run with sudo to inspect /etc/sudoers.d and validate rules."
  exit 0
fi

visudo -c
ls -la /etc/sudoers.d

echo "=== Check for broad NOPASSWD: ALL rules ==="
hits="$(grep -rnE '^[^#]*NOPASSWD:[[:space:]]*ALL' \
  /etc/sudoers /etc/sudoers.d 2>/dev/null || true)"
if [ -n "$hits" ]; then
  warn "Broad NOPASSWD: ALL rules found:"
  printf '%s\n' "$hits"
else
  ok "No broad NOPASSWD: ALL rules found."
fi
