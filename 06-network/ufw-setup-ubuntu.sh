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

BOOK1=0
if [ -d /srv/stacks ] && ip link show tailscale0 >/dev/null 2>&1; then
  BOOK1=1
fi

echo "=== Configure default-deny UFW with rate-limited SSH ==="
run ufw default deny incoming
run ufw default allow outgoing
if [ "$BOOK1" -eq 1 ]; then
  # Book 1 Lesson 5.2 allows SSH only on tailscale0. Never reopen
  # public 22.
  echo "Book 1 host: keeping SSH on tailscale0 only."
  run ufw allow in on tailscale0 to any port 22 proto tcp
else
  run ufw limit 22/tcp comment 'Rate-limited SSH'
fi
run ufw --force enable

if [ "$DRY_RUN" -eq 0 ]; then
  STATUS="$(ufw status verbose)"
  printf '%s\n' "$STATUS"
  PUBLIC_SSH='^22/tcp +(ALLOW|LIMIT) IN +Anywhere'
  if [ "$BOOK1" -eq 1 ] && grep -qE "$PUBLIC_SSH" <<<"$STATUS"; then
    warn "Public 22/tcp rule found; Book 1 Lesson 5.2 deletes it."
  fi
fi
