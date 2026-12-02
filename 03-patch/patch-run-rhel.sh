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
  fail "Pass --dry-run to preview or --apply to patch."
fi

require_root

echo "=== Pre-patch state ==="
printf 'Running kernel: %s\n' "$(uname -r)"
if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] dnf updateinfo summary -q\n'
else
  dnf updateinfo summary -q
fi

echo "=== Apply security updates ==="
run dnf upgrade --security -y

echo "=== Post-patch reboot check ==="
if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] needs-restarting -r\n'
  printf '[DRY-RUN] dnf history list | head -n 6\n'
  exit 0
fi

if command -v needs-restarting >/dev/null 2>&1; then
  if needs-restarting -r; then
    ok "No reboot required."
  else
    warn "Core library or kernel updated; reboot in window."
  fi
elif dnf needs-restarting -r; then
  ok "No reboot required."
else
  warn "Core library or kernel updated; reboot in window."
fi

echo "=== Recent DNF transactions (for rollback) ==="
dnf history list | head -n 6
