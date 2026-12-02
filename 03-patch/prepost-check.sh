#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] inspect running kernel, failed units, reboot flag\n'
  exit 0
fi

echo "=== Running kernel and uptime ==="
printf 'Kernel: %s\n' "$(uname -r)"
uptime -p 2>/dev/null || uptime

echo "=== Failed systemd units ==="
failed="$(systemctl --failed --no-legend --plain 2>/dev/null || true)"
if [ -n "$failed" ]; then
  warn "Failed units detected:"
  printf '%s\n' "$failed"
else
  ok "0 failed systemd units."
fi

echo "=== Reboot and service-restart check ==="
if [ "$HLS_OS" = "rhel" ]; then
  if command -v needs-restarting >/dev/null 2>&1; then
    if needs-restarting -r >/dev/null 2>&1; then
      ok "No reboot required (needs-restarting -r)."
    else
      warn "Reboot required (needs-restarting -r exited 1)."
    fi
  elif dnf needs-restarting -r >/dev/null 2>&1; then
    ok "No reboot required (dnf needs-restarting -r)."
  else
    warn "Reboot required (dnf needs-restarting -r exited 1)."
  fi
else
  if [ -f /var/run/reboot-required ]; then
    warn "Reboot required (/var/run/reboot-required present)."
  else
    ok "No reboot required (/var/run/reboot-required absent)."
  fi
  if command -v needrestart >/dev/null 2>&1 && [ "$(id -u)" -eq 0 ]
  then
    needrestart -b 2>/dev/null \
      | grep -E '^NEEDRESTART-(KSTA|SVC):' || true
  fi
fi
