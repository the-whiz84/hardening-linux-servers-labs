#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os rhel

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] inspect sestatus, process domains, file labels\n'
  exit 0
fi

echo "=== SELinux status ==="
sestatus

mode="$(getenforce)"
if [ "$mode" = "Enforcing" ]; then
  ok "SELinux is Enforcing."
else
  warn "SELinux is ${mode}; expected Enforcing."
fi

echo "=== Confined daemon domains ==="
ps -eZ | grep -E 'sshd_t|chronyd_t|httpd_t' | head -n 8 || true

echo "=== Key directory labels ==="
ls -dZ /etc/ssh /var/log /var/www 2>/dev/null || true
