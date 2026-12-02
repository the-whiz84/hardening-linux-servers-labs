#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os ubuntu

OVAL_HOST="https://security-metadata.canonical.com/oval"
OVAL_URL="${OVAL_HOST}/com.ubuntu.resolute.usn.oval.xml.bz2"
OVAL_CACHE="${OVAL_CACHE:-/tmp/hls-usn-resolute.oval.xml}"

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] pro security-status --format json\n'
  printf '[DRY-RUN] apt-get -s upgrade (filter -security)\n'
  printf '[DRY-RUN] oscap oval eval %s\n' "$OVAL_CACHE"
  exit 0
fi

echo "=== Ubuntu Pro pocket coverage ==="
if command -v pro >/dev/null 2>&1 && command -v jq >/dev/null 2>&1
then
  pro security-status --format json 2>/dev/null | jq -r '
    .summary | [
      "Installed: \(.num_installed_packages)",
      "Main: \(.num_main_packages)",
      "Universe: \(.num_universe_packages)",
      "Standard security updates: \(.num_standard_security_updates)",
      "ESM Apps updates: \(.num_esm_apps_updates)",
      "Pro attached: \(.ua.attached)"
    ] | join("\n")'
else
  warn "pro or jq not installed."
fi

echo "=== Pending APT security updates ==="
sec="$(apt-get -s -o Debug::NoLocking=true upgrade 2>/dev/null \
  | grep -E '^Inst .*security' || true)"
if [ -n "$sec" ]; then
  printf '%s\n' "$sec"
else
  ok "No pending APT -security package upgrades."
fi

echo "=== Canonical USN OVAL evaluation ==="
if ! command -v oscap >/dev/null 2>&1; then
  warn "openscap-scanner not installed; run:"
  warn "  sudo apt-get install -y openscap-scanner"
  exit 0
fi

if [ ! -s "$OVAL_CACHE" ] || \
  [ -n "$(find "$OVAL_CACHE" -mtime +0 2>/dev/null || true)" ]; then
  tmp="$(mktemp "${OVAL_CACHE}.XXXXXX")"
  trap 'rm -f "${tmp:-}" "${res:-}"' EXIT
  curl -fsSL --connect-timeout 15 --max-time 60 "$OVAL_URL" \
    | bzcat > "$tmp"
  mv -f "$tmp" "$OVAL_CACHE"
fi

res="$(mktemp /tmp/hls-oval-res.XXXXXX.xml)"
trap 'rm -f "${res:-}"' EXIT
oscap oval eval --results "$res" "$OVAL_CACHE" >/dev/null 2>&1 || true

python3 - "$OVAL_CACHE" "$res" <<'PY'
import sys, xml.etree.ElementTree as ET

oval_path, res_path = sys.argv[1], sys.argv[2]
ns_r = {"r": "http://oval.mitre.org/XMLSchema/oval-results-5"}
ns_d = {"d": "http://oval.mitre.org/XMLSchema/oval-definitions-5"}

rroot = ET.parse(res_path).getroot()
xpath_r = ".//r:system/r:definitions/r:definition"
hit_ids = {
    el.attrib["definition_id"]
    for el in rroot.findall(xpath_r, ns_r)
    if el.attrib.get("result") == "true"
}
droot = ET.parse(oval_path).getroot()
hits = []
for d in droot.findall(".//d:definitions/d:definition", ns_d):
    if d.attrib.get("class") != "patch":
        continue
    did = d.attrib.get("id")
    if did not in hit_ids:
        continue
    sev = d.findtext(".//d:advisory/d:severity", "Unknown", ns_d)
    usn = ""
    cves = []
    for ref in d.findall(".//d:metadata/d:reference", ns_d):
        if ref.attrib.get("source") == "USN" and not usn:
            usn = ref.attrib.get("ref_id", "")
        elif ref.attrib.get("source") == "CVE":
            cves.append(ref.attrib.get("ref_id", ""))
    hits.append((sev, usn, ",".join(sorted(set(cves))[:4])))

if not hits:
    print("[ OK ] 0 unpatched Ubuntu USN definitions matched.")
else:
    for sev, usn, cves in sorted(hits):
        print(f"{sev:10s} {usn:14s} {cves}")
PY
