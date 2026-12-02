#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any
require_root

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] check AIDE database, daily timer, run a check\n'
  exit 0
fi

command -v aide >/dev/null 2>&1 || fail "aide is not installed."

if [ "$HLS_OS" = "rhel" ]; then
  DB=/var/lib/aide/aide.db.gz
  TIMER=aide-check.timer
else
  DB=/var/lib/aide/aide.db
  TIMER=dailyaidecheck.timer
fi

echo "=== AIDE database ==="
if [ -s "$DB" ]; then
  ok "Baseline present: ${DB} ($(stat -c '%y' "$DB" | cut -d. -f1))"
else
  fail "No baseline at ${DB}; run ./11-audit/aide-rebaseline.sh --apply"
fi

echo "=== Daily timer shipped by the package ==="
printf '%s: %s, %s\n' "$TIMER" \
  "$(systemctl is-enabled "$TIMER" 2>/dev/null || true)" \
  "$(systemctl is-active "$TIMER" 2>/dev/null || true)"
systemctl list-timers "$TIMER" --no-pager | sed -n 2p | cut -c1-72
extra="$(ls /etc/systemd/system/*aide*.timer 2>/dev/null || true)"
[ -z "$extra" ] || warn "Duplicate hand-made timer: ${extra}"

echo "=== Integrity check ==="
set +e
if [ "$HLS_OS" = "rhel" ]; then
  out="$(aide --check 2>&1)"
else
  out="$(aide --config /etc/aide/aide.conf --check 2>&1)"
fi
rc=$?
set -e
printf '%s\n' "$out" \
  | grep -E '^(  (Total|Added|Removed|Changed) |[dfl][^:]*: /)' \
  | cut -c1-72 | head -n 20 || true
# aide exit codes: 0 clean, 1-7 = added/removed/changed bits, >=14 error
if [ "$rc" -eq 0 ]; then
  ok "AIDE found no changes since the baseline."
elif [ "$rc" -lt 14 ]; then
  warn "AIDE found changes (exit ${rc}); review them above."
else
  fail "AIDE failed (exit ${rc})."
fi
