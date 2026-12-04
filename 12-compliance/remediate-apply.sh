#!/usr/bin/env bash
set -euo pipefail

# Step 2 of review-first remediation (Lesson 12.3). Run it only in the
# patch window, after remediate-triage.sh and your review:
#   remediate-apply.sh <approved-rules-file>
# <approved-rules-file> holds one rule ID per line (as in triage.txt);
# # comments ok. Backs up /etc, runs only the listed fix files, tests
# sshd before reload, then re-checks only those rules.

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

echo "=== Back up /etc before changing it ==="
tar -C / -czf "${D}/etc-before.tgz" etc
printf 'Rollback: sudo tar -C / -xzf %s/etc-before.tgz\n' "$D"

echo "=== Apply ${#rules[@]} approved fixes ==="
for r in "${rules[@]}"; do
  printf -- '--- %s\n' "$r"
  bash "${D}/fixes/${r}.sh"
done
sysctl --system >/dev/null
# SSG sshd fixes write 00-complianceascode-hardening.conf, which sorts
# before 00-hardening.conf (Lesson 5.2) and wins; test before reload.
sshd -t || fail "sshd config invalid; roll back from etc-before.tgz."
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
