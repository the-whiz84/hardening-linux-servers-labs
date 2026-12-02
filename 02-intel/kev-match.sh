#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any

KEV_FILE="${KEV_FILE:-/var/lib/hls/kev.json}"
OVAL_CACHE="${OVAL_CACHE:-/tmp/hls-usn-resolute.oval.xml}"

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] read KEV catalog from %s\n' "$KEV_FILE"
  printf '[DRY-RUN] collect pending %s CVEs and intersect KEV\n' \
    "$HLS_OS"
  exit 0
fi

[ -r "$KEV_FILE" ] || fail "Missing ${KEV_FILE}; run kev-pull.sh."
command -v jq >/dev/null 2>&1 || fail "jq is required."

tmp_cves="$(mktemp /tmp/hls-host-cves.XXXXXX)"
trap 'rm -f "${tmp_cves:-}" "${res:-}"' EXIT

if [ "$HLS_OS" = "rhel" ]; then
  dnf_out="$(dnf updateinfo list cves --security -q)" \
    || fail "dnf updateinfo failed; check repos and network."
  printf '%s\n' "$dnf_out" \
    | grep -oE 'CVE-[0-9]{4}-[0-9]+' | sort -u > "$tmp_cves" || true
else
  if command -v oscap >/dev/null 2>&1 && [ -s "$OVAL_CACHE" ]; then
    res="$(mktemp /tmp/hls-oval-kev.XXXXXX.xml)"
    oscap oval eval --results "$res" "$OVAL_CACHE" \
      >/dev/null 2>&1 || true
    [ -s "$res" ] || fail "oscap oval eval produced no results."
    python3 - "$OVAL_CACHE" "$res" <<'PY' > "$tmp_cves"
import sys, xml.etree.ElementTree as ET
oval_path, res_path = sys.argv[1], sys.argv[2]
ns_r = {"r": "http://oval.mitre.org/XMLSchema/oval-results-5"}
ns_d = {"d": "http://oval.mitre.org/XMLSchema/oval-definitions-5"}
hit_ids = {
    el.attrib["definition_id"]
    for el in ET.parse(res_path).getroot().findall(
        ".//r:system/r:definitions/r:definition", ns_r
    )
    if el.attrib.get("result") == "true"
}
cves = set()
for d in ET.parse(oval_path).getroot().findall(
    ".//d:definitions/d:definition", ns_d
):
    if d.attrib.get("class") != "patch":
        continue
    if d.attrib.get("id") in hit_ids:
        for ref in d.findall(".//d:metadata/d:reference", ns_d):
            if ref.attrib.get("source") == "CVE":
                cves.add(ref.attrib.get("ref_id", ""))
for c in sorted(cves):
    if c:
        print(c)
PY
  else
    fail "Run advisory-check-ubuntu.sh with openscap-scanner first."
  fi
fi

ver="$(jq -r '.catalogVersion' "$KEV_FILE")"
host_cnt="$(wc -l < "$tmp_cves" | tr -d ' ')"

echo "=== Host CVEs vs CISA KEV (${ver}) ==="
printf 'Unpatched host CVEs found: %s\n' "$host_cnt"

matches="$(jq -r --rawfile cves "$tmp_cves" '
  ($cves | split("\n") | map(select(length > 0)) | INDEX(.)) as $h
  | .vulnerabilities[]
  | select($h[.cveID])
  | "\(.cveID) | due \(.dueDate) | \(.vendorProject) \(.product)"
' "$KEV_FILE")"

if [ -n "$matches" ]; then
  warn "Unpatched host CVEs present in CISA KEV:"
  printf '%s\n' "$matches"
else
  ok "0 unpatched host CVEs match CISA KEV."
fi
