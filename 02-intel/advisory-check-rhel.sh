#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os rhel

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] dnf updateinfo summary -q\n'
  printf '[DRY-RUN] dnf updateinfo list %s -q\n' \
    "--sec-severity=Critical --sec-severity=Important"
  printf '[DRY-RUN] dnf updateinfo list cves --security -q\n'
  exit 0
fi

echo "=== RHEL security advisory summary ==="
dnf updateinfo summary -q

echo "=== Pending Critical and Important advisories ==="
# dnf 4 ORs --security with --sec-severity, which would add
# Moderate and Low RHSAs; --sec-severity alone keeps the filter.
adv="$(dnf updateinfo list \
  --sec-severity=Critical --sec-severity=Important -q || true)"
if [ -n "$adv" ]; then
  printf '%s\n' "$adv"
else
  ok "No pending Critical or Important advisories."
fi

echo "=== Pending security CVEs ==="
cves="$(dnf updateinfo list cves --security -q 2>/dev/null \
  | grep -oE 'CVE-[0-9]{4}-[0-9]+' | sort -u || true)"
if [ -n "$cves" ]; then
  printf '%s\n' "$cves"
else
  ok "No pending security CVEs."
fi
