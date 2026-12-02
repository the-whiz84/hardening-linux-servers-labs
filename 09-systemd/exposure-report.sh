#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] run systemd-analyze security exposure report\n'
  exit 0
fi

echo "=== Top systemd service exposure scores ==="
systemd-analyze security --no-pager 2>/dev/null | head -n 18

echo "=== Target lab services ==="
if [ "$HLS_OS" = "rhel" ]; then
  units=(httpd.service php-fpm.service)
else
  units=(apache2.service php8.5-fpm.service restic-backup.service)
fi

for u in "${units[@]}"; do
  if systemctl list-unit-files "$u" --no-legend 2>/dev/null \
    | grep -q "$u"; then
    score="$(systemd-analyze security "$u" --no-pager 2>/dev/null \
      | tail -n 1 || true)"
    printf '%-24s %s\n' "$u" "${score:-unavailable}"
  fi
done
