#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] compare running vs installed kernel and reboot\n'
  exit 0
fi

running="$(uname -r)"
echo "=== Running vs installed kernel ==="
printf 'Running kernel:   %s\n' "$running"

if [ "$HLS_OS" = "rhel" ]; then
  latest="$(rpm -q --qf '%{VERSION}-%{RELEASE}.%{ARCH}\n' kernel \
    | sort -V | tail -n 1)"
  printf 'Newest installed: %s\n' "$latest"
  if [ "$running" = "$latest" ]; then
    ok "Running kernel matches newest installed RPM."
  else
    warn "Kernel mismatch: reboot into ${latest}."
  fi
  if command -v kpatch >/dev/null 2>&1; then
    echo "=== kpatch state ==="
    kpatch list
  fi
else
  latest="$(dpkg-query -W -f='${Status}|${Package}\n' \
    'linux-image-[0-9]*-generic' 2>/dev/null \
    | awk -F'|' '$1 == "install ok installed" { print $2 }' \
    | sed 's/^linux-image-//' | sort -V | tail -n 1 || true)"
  printf 'Newest installed: %s\n' "${latest:-unknown}"
  if [ "$running" = "$latest" ]; then
    ok "Running kernel matches newest installed package."
  else
    warn "Kernel mismatch: reboot into ${latest:-newer kernel}."
  fi
  if [ -f /var/run/reboot-required ]; then
    warn "Pending reboot (/var/run/reboot-required present)."
  else
    ok "No pending reboot flag."
  fi
fi
