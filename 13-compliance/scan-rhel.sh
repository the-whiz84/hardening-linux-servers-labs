#!/usr/bin/env bash
set -euo pipefail

# Scan RHEL 10 against the CIS Level 1 Server profile from the SCAP
# Security Guide. Writes results.xml, report.html, and fails.txt to
# /var/tmp/hls-scap/<timestamp>/ and prints pass/fail counts.
#   HLS_PROFILE=cis ./scan-rhel.sh --apply     (Level 2 instead)

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os rhel

DS=/usr/share/xml/scap/ssg/content/ssg-rhel10-ds.xml
PROFILE="xccdf_org.ssgproject.content_profile_"
PROFILE+="${HLS_PROFILE:-cis_server_l1}"
OUT="/var/tmp/hls-scap/$(date +%Y%m%dT%H%M%S)"

APPLY=0
for arg in "$@"; do
  case "$arg" in
    --apply) APPLY=1 ;;
    --dry-run) ;;
    *) fail "Usage: $0 [--dry-run | --apply]" ;;
  esac
done
if [ "$DRY_RUN" -eq 0 ] && [ "$APPLY" -eq 0 ]; then
  fail "Pass --dry-run to preview or --apply to install and scan."
fi
require_root

echo "=== Scanner and content ==="
if ! rpm -q openscap-scanner scap-security-guide >/dev/null 2>&1; then
  run dnf install -y -q openscap-scanner scap-security-guide
fi
if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] oscap xccdf eval --profile %s\n' "$PROFILE"
  exit 0
fi
rpm -q openscap-scanner scap-security-guide
oscap info --profiles "$DS" | grep -E '_(cis|cis_server_l1):'

echo "=== Scan (several minutes) ==="
install -d -m 0700 "$OUT"
set +e
oscap xccdf eval --profile "$PROFILE" \
  --results "${OUT}/results.xml" --report "${OUT}/report.html" \
  "$DS" > "${OUT}/scan.log" 2>&1
rc=$?
set -e
# oscap exits 2 when any rule fails; 1 means the scan itself failed.
[ "$rc" -ne 1 ] || { tail -5 "${OUT}/scan.log"; fail "oscap error"; }

echo "=== Results ==="
for r in pass fail notapplicable notchecked informational error; do
  printf '%-14s %s\n' "$r" "$(grep -c "^Result.*[[:space:]]${r}\$" \
    "${OUT}/scan.log" || true)"
done
re='<score system="urn:xccdf:scoring:default"[^>]*>[0-9.]+'
score="$(grep -oE "$re" "${OUT}/results.xml" | sed 's/.*>//')"
printf 'score          %s%%\n' "$score"

# fails.txt: one "rule-id<TAB>title" line per failed rule (Lesson 13.3)
awk -F'\t' '/^Title/ {t=$2} /^Rule/ {r=$2}
  /^Result/ && $2 == "fail" {print r "\t" t}' "${OUT}/scan.log" \
  | sed 's/^xccdf_org.ssgproject.content_rule_//' > "${OUT}/fails.txt"
echo "=== First 15 failed rules (all in ${OUT}/fails.txt) ==="
cut -f2 "${OUT}/fails.txt" | head -n 15
echo "Report: ${OUT}/report.html"
