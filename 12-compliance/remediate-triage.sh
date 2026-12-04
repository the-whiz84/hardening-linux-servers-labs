#!/usr/bin/env bash
set -euo pipefail

# Step 1 of review-first remediation (Lesson 12.3). Reads the latest
# scan-rhel.sh results and changes nothing outside that scan folder:
#   triage.txt        failed rules sorted by severity
#   fixes/<rule>.sh   one reviewable fix script per failed rule
# Review the fixes, list approved rule IDs, then run
# remediate-apply.sh in the patch window.
# Never run the full `oscap xccdf generate fix` output: it remediates
# the whole profile, and `--rule` does not narrow it.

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
  printf '[DRY-RUN] triage latest scan into per-rule fix files\n'
  exit 0
fi
require_root

D="$(find /var/tmp/hls-scap -mindepth 1 -maxdepth 1 -type d \
  2>/dev/null | sort | tail -n 1)"
[ -n "$D" ] && [ -s "${D}/results.xml" ] \
  || fail "No scan found; run scan-rhel.sh --apply first."

echo "=== Failed rules by severity (${D}) ==="
awk '/<rule-result / {
       match($0, /idref="[^"]+"/)
       id = substr($0, RSTART + 7, RLENGTH - 8)
       match($0, /severity="[^"]+"/)
       sv = substr($0, RSTART + 10, RLENGTH - 11) }
     /<result>fail<\/result>/ {
       sub(/^xccdf_org[.]ssgproject[.]content_rule_/, "", id)
       print sv "\t" id }' "${D}/results.xml" \
  | sort -t$'\t' -k1,1 -k2 > "${D}/triage.txt"
cut -f1 "${D}/triage.txt" | sort | uniq -c
grep -E '^high' "${D}/triage.txt" || true

echo "=== One reviewable fix file per failed rule ==="
tr="$(grep -m1 -oE '<TestResult [^>]*' "${D}/results.xml" \
  | grep -oE ' id="[^"]+"' | cut -d'"' -f2)"
oscap xccdf generate fix --fix-type bash --result-id "$tr" \
  --output "${D}/all-fixes.sh" "${D}/results.xml"
rm -rf "${D}/fixes"
install -d -m 0700 "${D}/fixes"
awk -v dir="${D}/fixes" '
  /Remediating rule [0-9]+\/[0-9]+: / {
    match($0, /content_rule_[^'"'"']+/)
    f = dir "/" substr($0, RSTART+13, RLENGTH-13) ".sh" }
  f { print > f }
  /^\) # END fix for / { close(f); f = "" }' "${D}/all-fixes.sh"
printf '%s fix files in %s/fixes/\n' \
  "$(find "${D}/fixes" -name '*.sh' | wc -l)" "$D"
echo "Review each file, list approved rule IDs, then in the window:"
echo "  sudo $(dirname "$0")/remediate-apply.sh approved.txt"
