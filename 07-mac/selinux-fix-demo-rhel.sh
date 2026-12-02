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

DEMO_DIR="/srv/hls-selinux-demo"
CONF="/etc/httpd/conf.d/hls-selinux-demo.conf"

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] install httpd/setools-console, trigger AVC on %s\n' \
    "$DEMO_DIR"
  printf '[DRY-RUN] diagnose with audit2why, fix with semanage\n'
  exit 0
fi

echo "=== Ensure httpd and SELinux diagnosis tools exist ==="
dnf install -y -q httpd setools-console policycoreutils-python-utils

echo "=== Create demo content outside /var/www (var_t label) ==="
mkdir -p "$DEMO_DIR"
printf 'SELinux demo ok\n' > "${DEMO_DIR}/index.html"
ls -Z "${DEMO_DIR}/index.html"

cat <<EOF > "$CONF"
Alias /selinux-demo "${DEMO_DIR}"
<Directory "${DEMO_DIR}">
  Require local
</Directory>
EOF

systemctl enable --now httpd
systemctl reload httpd

echo "=== Request before fixing label (expect HTTP 403 + AVC) ==="
code_before="$(curl -sS -o /dev/null -w '%{http_code}' \
  http://127.0.0.1/selinux-demo/index.html)"
printf 'HTTP status before fix: %s\n' "$code_before"

echo "=== Diagnose AVC denial with ausearch + audit2why ==="
sleep 1
ausearch -m AVC -ts recent 2>/dev/null \
  | audit2why | head -n 14 || true

echo "=== Fix label persistently without disabling SELinux ==="
semanage fcontext -a -t httpd_sys_content_t \
  "${DEMO_DIR}(/.*)?" 2>/dev/null \
  || semanage fcontext -m -t httpd_sys_content_t "${DEMO_DIR}(/.*)?"
restorecon -Rv "$DEMO_DIR"

code_after="$(curl -sS -o /dev/null -w '%{http_code}' \
  http://127.0.0.1/selinux-demo/index.html)"
printf 'HTTP status after fix:  %s\n' "$code_after"
[ "$code_after" = "200" ] \
  && ok "SELinux denial fixed in Enforcing mode ($(getenforce))." \
  || fail "Expected HTTP 200 after restorecon, got ${code_after}."
