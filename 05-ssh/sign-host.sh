#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any

CA_DIR="${CA_DIR:-$HOME/hls-ssh-ca}"

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] sign host pubkey with %s/host_ca\n' "$CA_DIR"
  exit 0
fi

if [ "$#" -lt 2 ]; then
  fail "Usage: $0 <host-pubkey> <hostnames-csv> [validity:+52w]"
fi

PUBKEY="$1"
HOSTS="$2"
VALIDITY="${3:-+52w}"
KEY_ID="host-$(hostname -s)-$(date -u +%Y%m%d)"

[ -r "${CA_DIR}/host_ca" ] || fail "Missing ${CA_DIR}/host_ca"
[ -r "$PUBKEY" ] || fail "Missing host public key: ${PUBKEY}"

run ssh-keygen -s "${CA_DIR}/host_ca" -I "$KEY_ID" \
  -h -n "$HOSTS" -V "$VALIDITY" "$PUBKEY"

CERT="${PUBKEY%.pub}-cert.pub"
ssh-keygen -L -f "$CERT"
