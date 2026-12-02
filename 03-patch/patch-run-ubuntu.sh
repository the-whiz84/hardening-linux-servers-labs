#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os ubuntu

APPLY=0
for arg in "$@"; do
  case "$arg" in
    --apply) APPLY=1 ;;
    --dry-run) ;;
    *) fail "Usage: $0 [--dry-run | --apply]" ;;
  esac
done

if [ "$DRY_RUN" -eq 0 ] && [ "$APPLY" -eq 0 ]; then
  fail "Pass --dry-run to preview or --apply to patch."
fi

require_root

echo "=== Refresh APT metadata ==="
run apt-get update -q

echo "=== Ensure needrestart is installed ==="
if [ "$DRY_RUN" -eq 1 ] || ! command -v needrestart >/dev/null 2>&1
then
  run env DEBIAN_FRONTEND=noninteractive \
    apt-get install -y needrestart
fi

echo "=== Apply pending upgrades ==="
run env DEBIAN_FRONTEND=noninteractive apt-get upgrade -y

echo "=== Post-patch reboot and service check ==="
if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] check /var/run/reboot-required\n'
  printf '[DRY-RUN] needrestart -b\n'
  exit 0
fi

if [ -f /var/run/reboot-required ]; then
  warn "Reboot required (/var/run/reboot-required present)."
else
  ok "No reboot required."
fi

needrestart -b | grep -E '^NEEDRESTART-(KSTA|KCUR|KEXP|SVC):' || true
