#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=../lib/os.sh
. "${SCRIPT_DIR}/../lib/os.sh"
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
  fail "Pass --dry-run to preview or --apply to configure PAM."
fi

require_root

echo "=== Install faillock.conf and pwquality drop-in ==="
backup_file /etc/security/faillock.conf
run install -m 0644 "${SCRIPT_DIR}/faillock.conf" \
  /etc/security/faillock.conf

run install -d -m 0755 /etc/security/pwquality.conf.d
if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] write /etc/security/pwquality.conf.d/10-hls.conf\n'
else
  cat <<'EOF' > /etc/security/pwquality.conf.d/10-hls.conf
minlen = 14
minclass = 3
enforce_for_root
EOF
  chmod 0644 /etc/security/pwquality.conf.d/10-hls.conf
fi

echo "=== Enable faillock and without-nullok via authselect ==="
run authselect enable-feature with-faillock
run authselect enable-feature without-nullok
run authselect apply-changes

if [ "$DRY_RUN" -eq 0 ]; then
  authselect current
  faillock --user ops || true
fi
