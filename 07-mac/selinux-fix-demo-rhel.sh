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
  fail "Pass --dry-run to preview or --apply to run SELinux demo."
fi

require_root

WEB_FILE="/var/www/html/selinux-demo.html"

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] move admin_home_t file to %s -> trigger AVC\n' \
    "$WEB_FILE"
  printf '[DRY-RUN] diagnose with audit2why, fix with restorecon\n'
  exit 0
fi

echo "=== Ensure httpd and SELinux diagnosis tools exist ==="
dnf install -y -q httpd setools-console policycoreutils-python-utils
systemctl enable --now httpd

echo "=== Reproduce classic mv-from-/root label mistake ==="
printf 'SELinux demo ok\n' > /root/hls-selinux-demo.html
mv -f /root/hls-selinux-demo.html "$WEB_FILE"
chmod 0644 "$WEB_FILE"
ls -Z "$WEB_FILE"

code_before="$(curl -sS -o /dev/null -w '%{http_code}' \
  http://127.0.0.1/selinux-demo.html)"
printf 'HTTP status before fix: %s\n' "$code_before"

echo "=== Diagnose AVC denial with ausearch + audit2why ==="
sleep 1
ausearch -m AVC -ts recent 2>/dev/null \
  | audit2why | head -n 16 || true

echo "=== Fix label cleanly with restorecon (SELinux stays Enforcing) ==="
restorecon -v "$WEB_FILE"
ls -Z "$WEB_FILE"

code_after="$(curl -sS -o /dev/null -w '%{http_code}' \
  http://127.0.0.1/selinux-demo.html)"
printf 'HTTP status after fix:  %s\n' "$code_after"
[ "$code_after" = "200" ] \
  && ok "SELinux denial fixed in Enforcing mode ($(getenforce))." \
  || fail "Expected HTTP 200 after restorecon, got ${code_after}."
