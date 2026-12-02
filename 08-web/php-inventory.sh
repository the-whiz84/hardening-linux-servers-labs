#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] inventory PHP packages, FPM pools, mod_php\n'
  exit 0
fi

echo "=== Installed PHP packages ==="
if [ "$HLS_OS" = "rhel" ]; then
  rpm -qa 'php*' | sort || true
  if rpm -q mod_php >/dev/null 2>&1; then
    warn "mod_php is installed (remove and use php-fpm)."
  else
    ok "mod_php is absent."
  fi
else
  dpkg-query -W -f='${Status}|${Package} ${Version}\n' 'php*' \
    'libapache2-mod-php*' 2>/dev/null \
    | awk -F'|' '$1 == "install ok installed" { print $2 }' \
    | sort || true
  if dpkg-query -W -f='${Status}' 'libapache2-mod-php*' 2>/dev/null \
    | grep -q 'install ok installed'; then
    warn "libapache2-mod-php is installed (remove; use php-fpm)."
  else
    ok "libapache2-mod-php is absent."
  fi
fi

echo "=== PHP CLI binary ==="
if command -v php >/dev/null 2>&1; then
  php -v | head -n 1
else
  ok "No PHP CLI binary on PATH."
fi

echo "=== PHP-FPM pools ==="
pools="$(find /etc/php-fpm.d /etc/php -name '*.conf' \
  -path '*pool*' -o -path '/etc/php-fpm.d/*.conf' 2>/dev/null \
  | sort || true)"
if [ -n "$pools" ]; then
  printf '%s\n' "$pools"
else
  ok "No PHP-FPM pool configs present."
fi
