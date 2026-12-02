#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os rhel

APPLY=0
for arg in "$@"; do
  case "$arg" in
    --apply) APPLY=1 ;;
    --dry-run) ;;
    *) fail "Usage: $0 [--dry-run | --apply]" ;;
  esac
done

if [ "$DRY_RUN" -eq 0 ] && [ "$APPLY" -eq 0 ]; then
  fail "Pass --dry-run to preview or --apply to update firewalld."
fi

require_root

echo "=== Configure default-deny firewalld public zone ==="
run systemctl enable --now firewalld
run firewall-cmd --permanent --zone=public --add-service=ssh
run firewall-cmd --permanent --zone=public \
  --remove-service=cockpit || true
run firewall-cmd --permanent --zone=public \
  --remove-service=dhcpv6-client || true
run firewall-cmd --reload

if [ "$DRY_RUN" -eq 0 ]; then
  firewall-cmd --list-all
fi
