#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any
require_root

KEYS="identity sudoers sshd root-cmd"

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] list audit rules, chmod sshd_config, query\n'
  exit 0
fi

command -v auditctl >/dev/null 2>&1 \
  || fail "auditctl not found; install audit (RHEL) or auditd (Ubuntu)."

echo "=== auditd state ==="
printf 'auditd: %s\n' "$(systemctl is-active auditd || true)"
auditctl -s | grep -E '^(enabled|failure|backlog_limit|lost) '

echo "=== Loaded rules per key ==="
rules="$(auditctl -l)"
for k in $KEYS; do
  # auditctl -l prints watches as "-k key", syscall rules as "key=key"
  n="$(printf '%s\n' "$rules" \
    | grep -cE -- "(-k |key=)${k}\$" || true)"
  if [ "$n" -gt 0 ]; then
    ok "key ${k}: ${n} rule(s)"
  else
    fail "key ${k}: no rules loaded (run: sudo augenrules --load)"
  fi
done

echo "=== Test event: chmod sshd_config to its current mode ==="
# A -p wa watch logs chmod even when the mode stays the same, on
# both kernels. GNU touch -c calls only utimensat, which it skips.
chmod "$(stat -c %a /etc/ssh/sshd_config)" /etc/ssh/sshd_config
sleep 1
# --input-logs: without it, ausearch reads stdin whenever stdin is
# not a terminal (pipes, timers, cron) and silently finds nothing.
events="$(ausearch --input-logs -k sshd -ts recent -i 2>/dev/null \
  || true)"
line="$(printf '%s\n' "$events" | grep 'comm=chmod' | tail -n 1 \
  || true)"
[ -n "$line" ] || fail "No sshd-keyed chmod event in the last 10 min."
printf '%s\n' "$line" \
  | grep -oE ' (syscall|auid|uid|comm|key)=[^ ]+' | tr -d '\n'
printf '\n'
ok "sshd watch recorded the change."

echo "=== Root commands by logged-in users (last 10 minutes) ==="
events="$(ausearch --input-logs -k root-cmd -ts recent -i \
  2>/dev/null || true)"
printf 'root-cmd EXECVE records: %s\n' \
  "$(printf '%s\n' "$events" | grep -c '^type=EXECVE' || true)"
printf '%s\n' "$events" | grep '^type=EXECVE' | tail -n 3 \
  | sed 's/^type=EXECVE msg=audit([^)]*) : //' | cut -c1-72
