#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any

CA_DIR="${CA_DIR:-$HOME/hls-ssh-ca}"
APPLY=0
for arg in "$@"; do
  case "$arg" in
    --apply) APPLY=1 ;;
    --dry-run) ;;
    *) fail "Usage: $0 [--dry-run | --apply]" ;;
  esac
done

if [ "$DRY_RUN" -eq 0 ] && [ "$APPLY" -eq 0 ]; then
  fail "Pass --dry-run to preview or --apply to create CA keys."
fi

echo "=== Create SSH User CA and Host CA in ${CA_DIR} ==="
run mkdir -p "$CA_DIR"
run chmod 0700 "$CA_DIR"

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] ssh-keygen -t ed25519 -f %s/user_ca -N ""\n' \
    "$CA_DIR"
  printf '[DRY-RUN] ssh-keygen -t ed25519 -f %s/host_ca -N ""\n' \
    "$CA_DIR"
  exit 0
fi

if [ ! -f "${CA_DIR}/user_ca" ]; then
  ssh-keygen -t ed25519 -f "${CA_DIR}/user_ca" -C "hls-user-ca" -N ""
  chmod 0600 "${CA_DIR}/user_ca"
fi

if [ ! -f "${CA_DIR}/host_ca" ]; then
  ssh-keygen -t ed25519 -f "${CA_DIR}/host_ca" -C "hls-host-ca" -N ""
  chmod 0600 "${CA_DIR}/host_ca"
fi

ok "SSH CA keys ready in ${CA_DIR}"
ls -l "$CA_DIR"
