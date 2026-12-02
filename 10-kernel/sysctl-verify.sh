#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=../lib/os.sh
. "${SCRIPT_DIR}/../lib/os.sh"
require_os any

CONF="${1:-/etc/sysctl.d/90-hardening.conf}"

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] verify sysctl values in %s against live kernel\n' \
    "$CONF"
  exit 0
fi

[ -r "$CONF" ] || fail "Missing sysctl file: ${CONF}"

if [ "$HLS_OS" = "ubuntu" ] && [ -f /etc/sysctl.conf ]; then
  warn "/etc/sysctl.conf exists; systemd-sysctl ignores it on boot!"
fi

if [ "$HLS_OS" = "ubuntu" ] \
  && systemctl is-enabled --quiet apport.service 2>/dev/null; then
  warn "apport.service sets fs.suid_dumpable=2 at every boot."
  warn "Disable it: sudo systemctl disable --now apport.service"
fi

echo "=== Verify live kernel values against ${CONF} ==="
mismatches=0
while IFS='=' read -r raw_k raw_v; do
  k="$(printf '%s' "$raw_k" | tr -d '[:space:]')"
  v="$(printf '%s' "$raw_v" | tr -d '[:space:]')"
  case "$k" in ""|\#*) continue ;; esac
  live="$(sysctl -n "$k" 2>/dev/null || echo missing)"
  if [ "$live" = "$v" ]; then
    ok "${k} = ${live}"
  else
    warn "${k}: live=${live} expected=${v}"
    mismatches=$((mismatches + 1))
  fi
done < "$CONF"

[ "$mismatches" -eq 0 ] \
  && ok "All sysctl keys match ${CONF}." \
  || fail "${mismatches} sysctl key(s) mismatched."
