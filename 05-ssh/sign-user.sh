#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any

CA_DIR="${CA_DIR:-$HOME/hls-ssh-ca}"

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] sign user pubkey with %s/user_ca\n' "$CA_DIR"
  exit 0
fi

if [ "$#" -lt 2 ]; then
  fail "Usage: $0 <user-pubkey> <principals> [validity:+8h]"
fi

PUBKEY="$1"
PRINCIPALS="$2"
VALIDITY="${3:-+8h}"
KEY_ID="${PRINCIPALS}-$(date -u +%Y%m%dT%H%M%SZ)"

[ -r "${CA_DIR}/user_ca" ] || fail "Missing ${CA_DIR}/user_ca"
[ -r "$PUBKEY" ] || fail "Missing public key: ${PUBKEY}"

run ssh-keygen -s "${CA_DIR}/user_ca" -I "$KEY_ID" \
  -n "$PRINCIPALS" -V "$VALIDITY" "$PUBKEY"

CERT="${PUBKEY%.pub}-cert.pub"
ssh-keygen -L -f "$CERT"
