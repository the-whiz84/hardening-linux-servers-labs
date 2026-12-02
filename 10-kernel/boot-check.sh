#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] check Secure Boot, lockdown, modules, userns\n'
  exit 0
fi

echo "=== Secure Boot and kernel lockdown ==="
if command -v mokutil >/dev/null 2>&1; then
  mokutil --sb-state 2>&1 || true
else
  warn "mokutil not installed."
fi
if [ -r /sys/kernel/security/lockdown ]; then
  printf 'Lockdown: %s\n' "$(cat /sys/kernel/security/lockdown)"
fi

echo "=== Module state (loadable vs built-in) ==="
for m in esp4 esp6 ebtables algif_aead; do
  info="$(modinfo -F filename "$m" 2>/dev/null || echo not-found)"
  loaded="not-loaded"
  grep -q "^${m} " /proc/modules 2>/dev/null && loaded="LOADED"
  printf '%-12s %-10s %s\n' "$m" "$loaded" "$info"
done

echo "=== Boot cmdline initcall_blacklist ==="
if grep -q 'initcall_blacklist=' /proc/cmdline; then
  grep -oE 'initcall_blacklist=[^ ]+' /proc/cmdline
else
  printf 'initcall_blacklist: not set in /proc/cmdline\n'
fi

echo "=== AF_ALG aead probe (Copy Fail control) ==="
# Binds an AF_ALG socket to the aead type only; sends no data.
if command -v python3 >/dev/null 2>&1; then
  if python3 - <<'PY' 2>/dev/null
import socket
s = socket.socket(socket.AF_ALG, socket.SOCK_SEQPACKET)
s.bind(("aead", "gcm(aes)"))
PY
  then
    warn "AF_ALG aead bind succeeded: algif_aead is reachable."
  else
    ok "AF_ALG aead bind refused: algif_aead is blocked."
  fi
else
  warn "python3 not found; skipping AF_ALG probe."
fi

echo "=== Unprivileged user namespaces ==="
printf 'user.max_user_namespaces = %s\n' \
  "$(sysctl -n user.max_user_namespaces 2>/dev/null || echo n/a)"
if [ "$HLS_OS" = "ubuntu" ]; then
  printf 'kernel.apparmor_restrict_unprivileged_userns = %s\n' \
    "$(sysctl -n kernel.apparmor_restrict_unprivileged_userns \
      2>/dev/null || echo n/a)"
fi
