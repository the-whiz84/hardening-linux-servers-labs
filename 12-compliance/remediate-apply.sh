#!/usr/bin/env bash
set -euo pipefail

# Step 2 of review-first remediation (Lesson 12.3). Run it only in the
# patch window, after remediate-triage.sh and your review:
#   remediate-apply.sh <approved-rules-file>
# <approved-rules-file> holds one rule ID per line (as in triage.txt);
# # comments ok. Backs up /etc and records what the fixes change (for
# remediate-rollback.sh), runs only the listed fix files, tests sshd
# before reload, then re-checks only those rules.

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any
if [ "$HLS_OS" = "ubuntu" ]; then
  printf 'No SCAP remediation content for Ubuntu 26.04 yet (12.2).\n'
  printf 'Fix scan-ubuntu.sh findings by hand and log exceptions.\n'
  exit 0
fi

DS=/usr/share/xml/scap/ssg/content/ssg-rhel10-ds.xml
PRE=xccdf_org.ssgproject.content_rule_
TAR=(tar --selinux --acls --xattrs)
LIST=""
for arg in "$@"; do
  case "$arg" in
    --dry-run) ;;
    *) LIST="$arg" ;;
  esac
done
if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] back up /etc, run listed fixes, re-check them\n'
  exit 0
fi
require_root

D="$(find /var/tmp/hls-scap -mindepth 1 -maxdepth 1 -type d \
  2>/dev/null | sort | tail -n 1)"
[ -n "$D" ] && [ -s "${D}/results.xml" ] \
  || fail "No scan found; run scan-rhel.sh --apply first."
re='xccdf_org.ssgproject.content_profile_[a-z0-9_]+'
PROFILE="$(grep -m1 -oE "$re" "${D}/results.xml")"

[ -r "$LIST" ] || fail "Usage: $0 <approved-rules-file>"
mapfile -t rules < <(sed 's/#.*//; s/[[:space:]]//g; /^$/d' "$LIST")
[ "${#rules[@]}" -gt 0 ] || fail "No rule IDs in ${LIST}."
for r in "${rules[@]}"; do
  [ -r "${D}/fixes/${r}.sh" ] \
    || fail "No fix file for ${r}; run remediate-triage.sh first."
done
[ ! -e "${D}/etc-before.tgz" ] \
  || fail "Fixes from ${D} already applied; rescan and triage."

# snap <file>: one line per /etc entry (path, type, mode, owner,
# size, mtime), so the rollback can tell what a batch changed.
snap() {
  (cd / && find etc -xdev -printf '%p\t%y %m %U:%G %s %T@\n') \
    | sort > "$1"
}

echo "=== Back up /etc before changing it ==="
"${TAR[@]}" -C / -czf "${D}/etc-before.tgz" etc
snap "${D}/etc-before.list"
sysctl -a 2>/dev/null > "${D}/sysctl-before.txt"

echo "=== Apply ${#rules[@]} approved fixes ==="
for r in "${rules[@]}"; do
  printf -- '--- %s\n' "$r"
  bash "${D}/fixes/${r}.sh"
done
sysctl --system >/dev/null

# Record exactly what the fixes created or changed under /etc.
snap "${D}/etc-after.list"
: > "${D}/etc-created.txt"
: > "${D}/etc-changed.txt"
awk -F'\t' -v cr="${D}/etc-created.txt" -v ch="${D}/etc-changed.txt" '
  NR == FNR { b[$1] = $2; next }
  { a[$1] = 1
    if (!($1 in b)) print $1 > cr
    else if (b[$1] != $2) print $1 > ch }
  END { for (p in b) if (!(p in a)) print p > ch }' \
  "${D}/etc-before.list" "${D}/etc-after.list"
# New entries inherit their parent's SELinux label (SSG's
# coredump.conf.d lands as etc_t, not systemd_conf_t); fix them.
sed 's|^|/|' "${D}/etc-created.txt" | xargs -r -d '\n' restorecon -R
printf '/etc entries: %s created, %s changed\n' \
  "$(wc -l < "${D}/etc-created.txt")" \
  "$(wc -l < "${D}/etc-changed.txt")"
echo "Rollback: sudo $(dirname "$0")/remediate-rollback.sh"

# SSG sshd fixes write 00-complianceascode-hardening.conf, which sorts
# before 00-hardening.conf (Lesson 5.2) and wins; test before reload.
sshd -t || fail "sshd config invalid; run remediate-rollback.sh."
systemctl reload sshd

echo "=== Re-check only the approved rules ==="
args=()
for r in "${rules[@]}"; do args+=(--rule "${PRE}${r}"); done
set +e
oscap xccdf eval --profile "$PROFILE" "${args[@]}" "$DS" \
  | awk -F'\t' '/^Rule/ {r=$2} /^Result/ {sub(/.*content_rule_/, "",
    r); printf "%-14s %s\n", $2, r}'
set -e
echo "Run scan-rhel.sh --apply again for the new overall score."
