#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any

echo "=== OS and kernel ==="
printf 'OS:     %s (%s %s)\n' \
  "${PRETTY_NAME:-unknown}" "$HLS_OS" "$HLS_OS_VERSION"
printf 'Kernel: %s (%s)\n' "$(uname -r)" "$(uname -m)"

if [ "$HLS_OS" = "rhel" ]; then
  echo "=== RHEL subscription ==="
  if [ "$(id -u)" -eq 0 ] && \
    command -v subscription-manager >/dev/null 2>&1; then
    subscription-manager status || warn "Subscription not active."
  elif [ -e /etc/pki/consumer/cert.pem ]; then
    ok "Consumer certificate present (/etc/pki/consumer/cert.pem)"
    dnf repolist --enabled -q 2>/dev/null | sed -n '1,6p' || true
  else
    warn "No RHEL consumer cert (expected in UBI containers)."
  fi

  echo "=== SELinux ==="
  if command -v getenforce >/dev/null 2>&1; then
    mode="$(getenforce)"
    if [ "$mode" = "Enforcing" ]; then
      ok "SELinux mode: $mode"
    else
      warn "SELinux mode: $mode (expected Enforcing)"
    fi
  else
    warn "getenforce not found (container or minimal image)."
  fi
else
  echo "=== AppArmor ==="
  if command -v aa-enabled >/dev/null 2>&1 && \
    aa-enabled >/dev/null 2>&1; then
    ok "AppArmor: enabled"
  elif [ -r /sys/module/apparmor/parameters/enabled ] && \
    [ "$(cat /sys/module/apparmor/parameters/enabled)" = "Y" ]; then
    ok "AppArmor: enabled (kernel parameter)"
  else
    warn "AppArmor not active (expected inside CI containers)."
  fi
fi

echo "=== Boot security ==="
if command -v mokutil >/dev/null 2>&1; then
  sb="$(mokutil --sb-state 2>&1 | head -n 1 || true)"
  printf 'Secure Boot: %s\n' "${sb:-unknown}"
else
  printf 'Secure Boot: mokutil not installed\n'
fi
if [ -r /sys/kernel/security/lockdown ]; then
  printf 'Lockdown:    %s\n' "$(cat /sys/kernel/security/lockdown)"
else
  printf 'Lockdown:    unavailable\n'
fi

echo "=== Book 1 stack ==="
if [ -d /srv/stacks ]; then
  ok "Book 1 stack detected at /srv/stacks"
  if command -v docker >/dev/null 2>&1; then
    docker ps --format '{{.Names}}: {{.Image}}' 2>/dev/null \
      | sort || warn "Cannot query docker daemon as $(id -un)."
  fi
else
  ok "Book 1 stack: not present (standalone host)"
fi
