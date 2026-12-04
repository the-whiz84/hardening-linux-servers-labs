#!/usr/bin/env bash
set -euo pipefail

# Undo the last remediate-apply.sh batch (Lesson 12.3). Restores only
# the /etc entries that batch created or changed, so later edits
# elsewhere in /etc survive:
#   - deletes files and directories the fixes created
#   - restores changed files, modes, and owners from etc-before.tgz
#   - resets runtime sysctl keys those files set, then reloads sshd
# Plain `tar -xzf etc-before.tgz` is not a rollback: it keeps every
# new drop-in (sshd_config.d, sysctl.d, modprobe.d) the fixes wrote.

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any
if [ "$HLS_OS" = "ubuntu" ]; then
  printf 'No SCAP remediation content for Ubuntu 26.04 yet (12.2).\n'
  printf 'Fix scan-ubuntu.sh findings by hand and log exceptions.\n'
  exit 0
fi

for arg in "$@"; do
  case "$arg" in
    --dry-run) ;;
    *) fail "Usage: $0 [--dry-run]" ;;
  esac
done
if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] undo the last remediate-apply.sh batch\n'
  exit 0
fi
require_root

# Newest batch that has a backup and has not been rolled back yet.
D=""
while read -r d; do
  if [ -s "${d}/etc-before.tgz" ] && [ ! -e "${d}/rolled-back" ]; then
    D="$d"; break
  fi
done < <(find /var/tmp/hls-scap -mindepth 1 -maxdepth 1 -type d \
  2>/dev/null | sort -r)
[ -n "$D" ] || fail "No applied batch to roll back."
for f in etc-created.txt etc-changed.txt sysctl-before.txt; do
  [ -r "${D}/${f}" ] || fail "${D}/${f} missing; restore by hand."
done
echo "=== Roll back the batch applied from ${D} ==="

# sysctl keys the batch set, read before those files go away.
keys="$({ grep -hE '^etc/sysctl' "${D}/etc-created.txt" \
  "${D}/etc-changed.txt" || true; } | while read -r p; do
    [ -f "/${p}" ] || continue
    awk -F= '/^[[:space:]]*[a-z]/ {gsub(/[[:space:]]/, "", $1)
      print $1}' "/${p}"
  done | sort -u)"

n=0
while read -r p; do
  if [ -d "/${p}" ] && [ ! -L "/${p}" ]; then
    rmdir "/${p}"
  else
    rm -f "/${p}"
  fi
  n=$((n + 1))
done < <(sort -r "${D}/etc-created.txt")
printf 'Removed %s created entries\n' "$n"

if [ -s "${D}/etc-changed.txt" ]; then
  tar --selinux --acls --xattrs --no-recursion -C / -xzf \
    "${D}/etc-before.tgz" -T "${D}/etc-changed.txt"
fi
printf 'Restored %s changed entries\n' \
  "$(wc -l < "${D}/etc-changed.txt")"

for k in $keys; do
  v="$(awk -F' = ' -v k="$k" '$1 == k {print $2}' \
    "${D}/sysctl-before.txt")"
  [ -n "$v" ] && sysctl -q -w "${k}=${v}" || true
done
sysctl --system >/dev/null
printf 'Reset %s runtime sysctl keys\n' "$(wc -w <<<"$keys")"

sshd -t || fail "sshd config invalid; check /etc/ssh before reload."
systemctl reload sshd
touch "${D}/rolled-back"
echo "Run scan-rhel.sh --apply to confirm the earlier score."
