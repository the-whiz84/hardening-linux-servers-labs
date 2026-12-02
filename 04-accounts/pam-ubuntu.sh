#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=../lib/os.sh
. "${SCRIPT_DIR}/../lib/os.sh"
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
  fail "Pass --dry-run to preview or --apply to configure PAM."
fi

require_root

echo "=== Install faillock.conf and pwquality drop-in ==="
backup_file /etc/security/faillock.conf
backup_file /etc/pam.d/common-auth
backup_file /etc/pam.d/common-account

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

echo "=== Register pam-configs and run pam-auth-update ==="
run install -m 0644 "${SCRIPT_DIR}/pam-faillock-ubuntu" \
  /usr/share/pam-configs/faillock
run install -m 0644 "${SCRIPT_DIR}/pam-faillock-notify-ubuntu" \
  /usr/share/pam-configs/faillock_notify

run env DEBIAN_FRONTEND=noninteractive \
  pam-auth-update --enable faillock faillock_notify pwquality

if [ "$DRY_RUN" -eq 0 ]; then
  grep -nE 'pam_(faillock|unix|pwquality)' \
    /etc/pam.d/common-auth /etc/pam.d/common-account \
    /etc/pam.d/common-password
  faillock --user ops || true
fi
