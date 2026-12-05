#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os ubuntu
require_book1_stack

APPLY=0
for arg in "$@"; do
  case "$arg" in
    --apply) APPLY=1 ;;
    --dry-run) ;;
    *) fail "Usage: $0 [--dry-run | --apply]" ;;
  esac
done

if [ "$DRY_RUN" -eq 0 ] && [ "$APPLY" -eq 0 ]; then
  fail "Pass --dry-run to preview or --apply to bind SSH to tailnet."
fi

require_root

TS_IP="${TAILSCALE_IP:-$(tailscale ip -4 2>/dev/null | head -n 1)}"
[ -n "$TS_IP" ] || fail "Cannot detect Tailscale IPv4 address."

CONF="/etc/ssh/sshd_config.d/20-book1-tailnet.conf"
echo "=== Bind Ubuntu ssh.socket strictly to ${TS_IP}:22 ==="
backup_file "$CONF"

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] write ListenAddress %s -> %s\n' "$TS_IP" "$CONF"
  printf '[DRY-RUN] sshd -t && systemctl daemon-reload\n'
  printf '[DRY-RUN] systemctl restart ssh.socket\n'
  exit 0
fi

cat <<EOF > "$CONF"
# Bind OpenSSH strictly to Tailscale IP (sshd-socket-generator uses
# built-in FreeBind=yes in /lib/systemd/system/ssh.socket).
ListenAddress ${TS_IP}
EOF
chmod 0600 "$CONF"

sshd -t
run systemctl daemon-reload
run systemctl restart ssh.socket

echo "=== Generated ssh.socket drop-in and live listener ==="
cat /run/systemd/generator/ssh.socket.d/addresses.conf
ss -tlnp | grep ':22'
ok "OpenSSH bound strictly to ${TS_IP}:22 (no boot cycle)."
