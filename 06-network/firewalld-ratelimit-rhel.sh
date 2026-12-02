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
  fail "Pass --dry-run to preview or --apply to rate-limit SSH."
fi

require_root

RULE='rule service name="ssh" accept limit value="10/m"'
echo "=== Replace plain ssh service with rate-limited rich rule ==="
run firewall-cmd --permanent --zone=public --add-rich-rule="$RULE"
run firewall-cmd --permanent --zone=public \
  --remove-service=ssh || true
run firewall-cmd --reload

if [ "$DRY_RUN" -eq 0 ]; then
  firewall-cmd --list-all
fi
