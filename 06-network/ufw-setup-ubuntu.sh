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
  fail "Pass --dry-run to preview or --apply to update UFW."
fi

require_root

echo "=== Configure default-deny UFW with rate-limited SSH ==="
run ufw default deny incoming
run ufw default allow outgoing
run ufw limit 22/tcp comment 'Rate-limited SSH'
run ufw --force enable

if [ "$DRY_RUN" -eq 0 ]; then
  ufw status verbose
fi
