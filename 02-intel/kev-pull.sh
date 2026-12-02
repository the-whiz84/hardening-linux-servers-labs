#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
if [ -r "${SCRIPT_DIR}/../lib/os.sh" ]; then
  # shellcheck source=../lib/os.sh
  . "${SCRIPT_DIR}/../lib/os.sh"
else
  # shellcheck source=../lib/os.sh
  . /usr/local/lib/hls/os.sh
fi
require_os any

KEV_HOST="https://www.cisa.gov/sites/default/files/feeds"
KEV_URL="${KEV_HOST}/known_exploited_vulnerabilities.json"
KEV_DIR="${KEV_DIR:-/var/lib/hls}"
KEV_FILE="${KEV_DIR}/kev.json"

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] mkdir -p %s\n' "$KEV_DIR"
  printf '[DRY-RUN] curl -fsSL %s -> %s\n' "$KEV_URL" "$KEV_FILE"
  printf '[DRY-RUN] validate JSON with jq and move atomically\n'
  exit 0
fi

require_root
command -v curl >/dev/null 2>&1 || fail "curl is required."
command -v jq >/dev/null 2>&1 || fail "jq is required."

mkdir -p "$KEV_DIR"
tmp="$(mktemp "${KEV_DIR}/.kev.XXXXXX")"
trap 'rm -f "${tmp:-}"' EXIT

curl -fsSL --connect-timeout 15 --max-time 60 -o "$tmp" "$KEV_URL"

if ! jq -e '.catalogVersion and (.vulnerabilities | length > 0)' \
  "$tmp" >/dev/null 2>&1; then
  fail "Downloaded KEV file failed JSON validation; old copy kept."
fi

chmod 0644 "$tmp"
mv -f "$tmp" "$KEV_FILE"

ver="$(jq -r '.catalogVersion' "$KEV_FILE")"
cnt="$(jq -r '.vulnerabilities | length' "$KEV_FILE")"
ok "KEV catalog ${ver} (${cnt} entries) saved to ${KEV_FILE}"
