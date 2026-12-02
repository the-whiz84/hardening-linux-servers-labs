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
  fail "Pass --dry-run to preview or --apply to enable fapolicyd."
fi

require_root

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] install fapolicyd, start service, test untrusted\n'
  exit 0
fi

echo "=== Install and enable fapolicyd ==="
dnf install -y -q fapolicyd
systemctl enable --now fapolicyd
sleep 2

echo "=== Test blocking an untrusted binary as ops ==="
cp /usr/bin/true /tmp/hls-untrusted
chmod 0755 /tmp/hls-untrusted
set +e
su -s /bin/sh ops -c '/tmp/hls-untrusted' 2>&1
rc=$?
set -e
rm -f /tmp/hls-untrusted

printf 'Untrusted binary exit code: %s\n' "$rc"
if [ "$rc" -ne 0 ]; then
  ok "fapolicyd blocked untrusted binary execution."
else
  warn "Untrusted binary ran (check fapolicyd rules/permissive mode)."
fi
