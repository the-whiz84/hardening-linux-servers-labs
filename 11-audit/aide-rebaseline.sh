#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any

APPLY=0
for arg in "$@"; do
  case "$arg" in
    --apply) APPLY=1 ;;
    --dry-run) ;;
    *) fail "Usage: $0 [--dry-run | --apply]" ;;
  esac
done
if [ "$DRY_RUN" -eq 0 ] && [ "$APPLY" -eq 0 ]; then
  fail "Pass --dry-run to preview or --apply to rebuild the baseline."
fi
require_root

# Run this only after you have reviewed the last aide-verify.sh report
# (normally right after the monthly patch window).
HERE="$(cd "$(dirname "$0")" && pwd)"
if [ "$HLS_OS" = "rhel" ]; then
  # sudo I/O logs (Lesson 4.2) change on every sudo session.
  for rule in '!/var/log/sudo-io' '!/var/lib/containers'; do
    if ! grep -qxF "$rule" /etc/aide.conf; then
      backup_file /etc/aide.conf
      if [ "$DRY_RUN" -eq 1 ]; then
        printf '[DRY-RUN] append %s to /etc/aide.conf\n' "$rule"
      else
        printf '%s\n' "$rule" >> /etc/aide.conf
      fi
    fi
  done
  # Enable the shipped timer first so its symlink is in the baseline.
  run systemctl enable --now aide-check.timer
  backup_file /var/lib/aide/aide.db.gz
  run aide --init
  run mv -f /var/lib/aide/aide.db.new.gz /var/lib/aide/aide.db.gz
else
  run install -m 0644 "$HERE/99_aide_hls_exclusions" \
    /etc/aide/aide.conf.d/99_aide_hls_exclusions
  backup_file /var/lib/aide/aide.db
  run aideinit -y -f
fi
[ "$DRY_RUN" -eq 1 ] || ok "New AIDE baseline written."
