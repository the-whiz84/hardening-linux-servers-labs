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
  fail "Pass --dry-run to preview or --apply to confine httpd/php."
fi

require_root

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] install httpd+php-fpm, set SELinux booleans\n'
  printf '[DRY-RUN] deploy apache-limits and zz-php-mitigations\n'
  exit 0
fi

echo "=== Install httpd + php-fpm (no mod_php on RHEL 10) ==="
dnf install -y -q httpd php-fpm php-cli
id webapp >/dev/null 2>&1 || useradd -r -s /sbin/nologin webapp

echo "=== Enforce strict SELinux httpd_t booleans ==="
setsebool -P httpd_can_network_connect off
setsebool -P httpd_unified off
setsebool -P httpd_execmem off

echo "=== Deploy read-only test app and hardening configs ==="
install -d -m 0755 /var/www/hls-app
cat <<'EOF' > /var/www/hls-app/check.php
<?php
header('Content-Type: text/plain');
echo 'upload_progress=' . ini_get('session.upload_progress.enabled')
  . "\n";
$w = @file_put_contents('/var/www/hls-app/pwn.txt', 'x');
echo 'webroot_write=' . ($w === false ? 'denied' : 'allowed') . "\n";
$s = @fsockopen('1.1.1.1', 80, $e, $es, 2);
echo 'outbound_net=' . ($s === false ? 'denied' : 'allowed') . "\n";
EOF
chmod 0644 /var/www/hls-app/check.php
restorecon -Rv /var/www/hls-app >/dev/null

install -m 0644 "${SCRIPT_DIR}/apache-limits.conf" \
  /etc/httpd/conf.d/10-hls-limits.conf
install -m 0644 "${SCRIPT_DIR}/zz-php-mitigations.conf" \
  /etc/php-fpm.d/zz-php-mitigations.conf
cat <<'EOF' > /etc/httpd/conf.d/20-hls-app.conf
Alias /hls-app /var/www/hls-app
<Directory /var/www/hls-app>
  Require local
  <FilesMatch \.php$>
    SetHandler "proxy:unix:/run/php-fpm/www.sock|fcgi://localhost"
  </FilesMatch>
</Directory>
EOF

php-fpm -t
httpd -t
systemctl enable --now php-fpm httpd
systemctl restart php-fpm httpd

echo "=== Verify confinement and PHP2Shell mitigation ==="
curl -sS http://127.0.0.1/hls-app/check.php
ps -eZ | grep -E 'php-fpm|httpd' | head -n 4
