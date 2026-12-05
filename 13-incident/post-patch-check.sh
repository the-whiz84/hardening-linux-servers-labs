#!/usr/bin/env bash
set -euo pipefail

# After an out-of-band patch (Lesson 13.3): verify what is running,
# look for signs of compromise since a start time, and write a report.
# Usage: sudo ./post-patch-check.sh <CVE-or-label> [--days N] [--aide]
#                                   [package...]
# --days N   evidence window (default 7)
# --aide     also run a full AIDE check (about 8 minutes on Book 1)

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any

DAYS=7
AIDE=0
ARGS=()
while [ "$#" -gt 0 ]; do
  case "$1" in
    --days) DAYS="${2:?--days needs a number}"; shift ;;
    --aide) AIDE=1 ;;
    --dry-run) ;;
    *) ARGS+=("$1") ;;
  esac
  shift
done
if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] versions, restarts, evidence, report\n'
  exit 0
fi
[ "${#ARGS[@]}" -ge 1 ] || fail "Usage: $0 <CVE-or-label> [package...]"
LABEL="${ARGS[0]}"
PKGS=("${ARGS[@]:1}")
[[ "$DAYS" =~ ^[0-9]+$ ]] || fail "--days takes a number."
require_root

START="$(date -d "${DAYS} days ago" '+%F %T')"
# shellcheck disable=SC2207
AU_TS=($(LC_ALL=C date -d "$START" '+%x %T'))
OUT=/var/tmp/hls-incident
install -d -m 0700 "$OUT"
REPORT="${OUT}/$(hostname -s)-${LABEL}-report.md"
LOG="$(mktemp)"
trap 'rm -f "$LOG"' EXIT
exec > >(tee "$LOG") 2>&1

printf '%s post-patch check on %s, evidence since %s\n' "$LABEL" \
  "$(hostname -s)" "$START"

echo "=== 1. What is installed and running ==="
for p in "${PKGS[@]}"; do
  if [ "$HLS_OS" = "rhel" ]; then rpm -q "$p" || true
  else dpkg-query -W -f '${Package} ${Version}\n' "$p" || true; fi
done
if [ "$HLS_OS" = "rhel" ]; then
  newest="$(rpm -q --last kernel-core | head -n 1 \
    | awk '{sub(/^kernel-core-/, "", $1); print $1}')"
else
  newest="$(find /boot -name 'vmlinuz-*' | sed 's|.*/vmlinuz-||' \
    | sort -V | tail -n 1)"
fi
printf 'Kernel running %s, newest installed %s\n' "$(uname -r)" \
  "$newest"
[ "$(uname -r)" = "$newest" ] || warn "Reboot to run the new kernel."
[ ! -e /run/reboot-required ] || warn "/run/reboot-required is set."
# Processes still mapping replaced (deleted) files need a restart.
# One grep for all PIDs: after a glibc update, every process matches.
stale=""
while read -r m; do
  pid="${m#/proc/}"; pid="${pid%/maps}"
  comm=""; read -r comm 2>/dev/null < "/proc/${pid}/comm" || true
  stale+="${comm}(${pid}) "
done < <(grep -lE ' /usr/[^ ]+ \(deleted\)$' /proc/[0-9]*/maps \
  2>/dev/null)
if [ -n "$stale" ]; then
  warn "Still running replaced files, restart: ${stale}"
else
  ok "No process maps a replaced file under /usr."
fi
if [[ "$LABEL" =~ ^CVE- ]]; then
  echo "--- Affected check (triage.sh) ---"
  bash "$(dirname "$0")/triage.sh" "$LABEL" "${PKGS[@]}" \
    | sed -n '/^=== 1/,/^Verdict/p'
fi

echo "=== 2. Audit trail (Lesson 11.1) ==="
for k in identity sudoers sshd root-cmd; do
  n="$(LC_ALL=C ausearch --input-logs -k "$k" -ts "${AU_TS[@]}" \
    2>/dev/null | grep -c '^type=SYSCALL' || true)"
  printf '%-9s %s events\n' "$k" "$n"
done
echo "Last identity/sudoers/sshd changes (who, what):"
for k in identity sudoers sshd; do
  LC_ALL=C ausearch --input-logs -i -k "$k" -ts "${AU_TS[@]}" \
    2>/dev/null || true
done | grep '^type=SYSCALL' | grep -oE ' (auid|comm|key)=[^ ]+' \
  | paste -d' ' - - - | sort | uniq -c | sort -rn | head -n 8 || true

echo "=== 3. Logins and accounts (journal) ==="
j() { journalctl --since "$START" -q --no-pager -o cat "$@" \
  2>/dev/null || true; }
echo "Accepted SSH logins (user, source):"
# Only the session lines; LogLevel VERBOSE adds "Accepted key ..." too
logins="$(j -u sshd -u ssh \
  --grep '^Accepted (publickey|password|keyboard-interactive)')"
awk '{print $4, $6}' <<<"$logins" | sort | uniq -c | sort -rn \
  | head -n 8 || true
printf 'Failed SSH attempts: %s\n' \
  "$(j -u sshd -u ssh --grep 'Failed|Invalid user' | wc -l)"
printf 'sudo authentication failures: %s\n' \
  "$(j --grep 'sudo.*(authentication failure|incorrect password)' \
  | wc -l)"
echo "Account changes:"
j --grep '(useradd|userdel|usermod|groupadd|passwd)\[' | tail -n 5

echo "=== 4. Files changed since ${START} ==="
# Capture before head: head closing a live pipe trips pipefail.
suid="$(find / -xdev \( -perm -4000 -o -perm -2000 \) -type f \
  -newermt "$START" 2>/dev/null || true)"
printf 'setuid/setgid files: %s\n' "${suid:-none}"
keys="$(find /root /home -name authorized_keys -newermt "$START" \
  2>/dev/null || true)"
printf 'authorized_keys: %s\n' "${keys:-none}"
units="$(find /etc/systemd/system /etc/cron* /var/spool/cron \
  -type f -newermt "$START" 2>/dev/null || true)"
echo "Units and cron files:"
printf '%s\n' "${units:-none}" | head -n 15
echo "Listening sockets not on loopback:"
ss -tulnH | awk '$5 !~ /^(127\.|\[::1\])/ {print $1, $5}' | sort -u

if [ "$AIDE" -eq 1 ]; then
  echo "=== 5. AIDE (Lesson 11.2) ==="
  conf=/etc/aide.conf
  [ "$HLS_OS" = "rhel" ] || conf=/etc/aide/aide.conf
  set +e
  aide --config "$conf" --check > "${OUT}/aide-${LABEL}.txt" 2>&1
  rc=$?
  set -e
  grep -E '^  (Total|Added|Removed|Changed) ' \
    "${OUT}/aide-${LABEL}.txt" || true
  printf 'aide exit %s (0 clean, 1-13 changes, 14+ error)\n' "$rc"
fi

sleep 1  # let tee flush the log before copying it into the report
{
  printf '# Incident report: %s on %s\n\n' "$LABEL" "$(hostname -s)"
  printf -- '- Report generated: %s\n' "$(date '+%F %R %Z')"
  printf -- '- Evidence window: since %s\n' "$START"
  printf -- '- Triage page: %s/%s-%s-triage.txt\n' "$OUT" \
    "$(hostname -s)" "$LABEL"
  printf '\n## Fill in\n\n'
  printf -- '- Summary (one sentence):\n- Exposure and impact:\n'
  printf -- '- Mitigation applied (13.2) and when:\n'
  printf -- '- Patch applied and when:\n- Rollback plan used? (y/n):\n'
  printf -- '- Evidence verdict (clean / suspicious, why):\n'
  printf -- '- Follow-ups (owner, date):\n'
  printf '\n## Automated checks\n\n```text\n'
  cat "$LOG"
  printf '```\n'
} > "$REPORT"
chmod 0600 "$REPORT"
printf 'Report: %s\n' "$REPORT"
