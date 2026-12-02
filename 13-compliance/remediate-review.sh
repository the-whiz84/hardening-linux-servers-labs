#!/usr/bin/env bash
set -euo pipefail

# Review-first remediation for the latest scan-rhel.sh results.
#   remediate-review.sh                  triage: failed rules by
#                                        severity, one fix file per rule
#   remediate-review.sh --apply <list>   run only the fixes named in
#                                        <list>, then re-check them
# <list> holds one rule ID per line (as in fails.txt); # comments ok.
# Never run the full `oscap xccdf generate fix` output: it remediates
# the whole profile, and `--rule` does not narrow it.

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any
if [ "$HLS_OS" = "ubuntu" ]; then
  printf 'No SCAP remediation content for Ubuntu 26.04 yet (13.2).\n'
  printf 'Fix scan-ubuntu.sh findings by hand and log exceptions.\n'
  exit 0
fi

DS=/usr/share/xml/scap/ssg/content/ssg-rhel10-ds.xml
PRE=xccdf_org.ssgproject.content_rule_
APPLY=0
LIST=""
for arg in "$@"; do
  case "$arg" in
    --apply) APPLY=1 ;;
    --dry-run) ;;
    *) LIST="$arg" ;;
  esac
done
if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] triage latest scan; --apply runs listed fixes\n'
  exit 0
fi
require_root

D="$(find /var/tmp/hls-scap -mindepth 1 -maxdepth 1 -type d \
  2>/dev/null | sort | tail -n 1)"
[ -n "$D" ] && [ -s "${D}/results.xml" ] \
  || fail "No scan found; run scan-rhel.sh --apply first."
re='xccdf_org.ssgproject.content_profile_[a-z0-9_]+'
PROFILE="$(grep -m1 -oE "$re" "${D}/results.xml")"

if [ "$APPLY" -eq 0 ]; then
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
  awk -v dir="${D}/fixes" -v pre="$PRE" '
    /Remediating rule [0-9]+\/[0-9]+: / {
      match($0, /content_rule_[^'"'"']+/)
      f = dir "/" substr($0, RSTART+13, RLENGTH-13) ".sh" }
    f { print > f }
    /^\) # END fix for / { close(f); f = "" }' "${D}/all-fixes.sh"
  printf '%s fix files in %s/fixes/\n' \
    "$(find "${D}/fixes" -name '*.sh' | wc -l)" "$D"
  echo "Review each file, list approved rule IDs, then:"
  echo "  sudo $0 --apply approved.txt"
  exit 0
fi

[ -r "$LIST" ] || fail "Usage: $0 --apply <approved-rules-file>"
mapfile -t rules < <(sed 's/#.*//; s/[[:space:]]//g; /^$/d' "$LIST")
[ "${#rules[@]}" -gt 0 ] || fail "No rule IDs in ${LIST}."
for r in "${rules[@]}"; do
  [ -r "${D}/fixes/${r}.sh" ] \
    || fail "No fix file for ${r}; run triage first."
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
