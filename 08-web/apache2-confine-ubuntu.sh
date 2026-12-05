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
  fail "Pass --dry-run to preview or --apply to confine apache2/php."
fi

require_root

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] install apache2+php8.5-fpm (no mod_php)\n'
  printf '[DRY-RUN] load AppArmor profile usr.sbin.php-fpm8.5\n'
  exit 0
fi

echo "=== Install apache2 + php8.5-fpm (keep mod_php uninstalled) ==="
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
  apache2 php8.5-fpm >/dev/null
id webapp >/dev/null 2>&1 || useradd -r -s /sbin/nologin webapp

echo "=== Bind Apache to 127.0.0.1:8088 if port 80 is occupied ==="
if [ -d /srv/stacks ]; then
  printf 'Listen 127.0.0.1:8088\n' > /etc/apache2/ports.conf
  sed -i 's/<VirtualHost \*:80>/<VirtualHost 127.0.0.1:8088>/' \
    /etc/apache2/sites-available/000-default.conf
  PORT=8088
else
  PORT=80
fi

a2enmod -q proxy_fcgi setenvif reqtimeout
a2enconf -q php8.5-fpm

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

# zz- sorts after security.conf, whose ServerTokens OS would win.
a2disconf -q hls-limits 2>/dev/null || true
install -m 0644 "${SCRIPT_DIR}/apache-limits.conf" \
  /etc/apache2/conf-available/zz-hls-limits.conf
a2enconf -q zz-hls-limits

cat <<'EOF' > /etc/apache2/conf-available/hls-app.conf
Alias /hls-app /var/www/hls-app
<Directory /var/www/hls-app>
  Require local
</Directory>
EOF
a2enconf -q hls-app

install -m 0644 "${SCRIPT_DIR}/zz-php-mitigations.conf" \
  /etc/php/8.5/fpm/pool.d/zz-php-mitigations.conf

echo "=== Enforce AppArmor profile for php-fpm8.5 ==="
install -m 0644 "${SCRIPT_DIR}/usr.sbin.php-fpm8.5" \
  /etc/apparmor.d/usr.sbin.php-fpm8.5
apparmor_parser -r /etc/apparmor.d/usr.sbin.php-fpm8.5
aa-enforce /etc/apparmor.d/usr.sbin.php-fpm8.5

php-fpm8.5 -t
apache2ctl -t
systemctl enable --now php8.5-fpm apache2
systemctl restart php8.5-fpm apache2

echo "=== Verify AppArmor confinement and PHP2Shell mitigation ==="
curl -sS "http://127.0.0.1:${PORT}/hls-app/check.php"
aa-status | grep -E 'php-fpm8\.5' || true
