#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os ubuntu
require_book1_stack

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] check restic-backup.service score and run backup\n'
  exit 0
fi

require_root

echo "=== Sandboxed restic-backup.service exposure score ==="
systemd-analyze security restic-backup.service --no-pager \
  | tail -n 1

echo "=== Trigger backup under sandbox ==="
systemctl start restic-backup.service
journalctl -u restic-backup.service -n 5 --no-pager

echo "=== Verify latest snapshot in Restic repository ==="
# shellcheck source=/dev/null
set -a && . /etc/restic/restic.env && set +a
restic snapshots --latest 2 --compact
ok "Sandboxed Restic backup completed and verified."
