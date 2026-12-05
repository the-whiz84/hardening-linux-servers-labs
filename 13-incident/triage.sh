#!/usr/bin/env bash
set -euo pipefail

# First-hour triage for one CVE on this host (Lesson 13.1):
#   affected?  exposed?  KEV-listed?  exploitation likely (EPSS)?
# Usage: sudo ./triage.sh CVE-YYYY-NNNNN [package...]
# Reuses Chapter 2 data: /var/lib/hls/kev.json from kev-pull.sh.
# Writes the page to /var/tmp/hls-incident/<host>-<cve>-triage.txt.

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any

KEV_FILE="${KEV_FILE:-/var/lib/hls/kev.json}"
FEED=com.ubuntu.resolute.usn.oval.xml
OVAL_URL="https://security-metadata.canonical.com/oval/${FEED}.bz2"
EPSS_URL="https://api.first.org/data/v1/epss?cve="

ARGS=()
for arg in "$@"; do
  case "$arg" in
    --dry-run) ;;
    *) ARGS+=("$arg") ;;
  esac
done
if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] affected, exposed, KEV, EPSS for one CVE\n'
  exit 0
fi
[ "${#ARGS[@]}" -ge 1 ] || fail "Usage: $0 CVE-YYYY-NNNNN [package...]"
CVE="${ARGS[0]^^}"
[[ "$CVE" =~ ^CVE-[0-9]{4}-[0-9]{4,}$ ]] || fail "Bad CVE ID: ${CVE}"
PKGS=("${ARGS[@]:1}")
require_root

OUT=/var/tmp/hls-incident
install -d -m 0700 "$OUT"
PAGE="${OUT}/$(hostname -s)-${CVE}-triage.txt"
exec > >(tee "$PAGE") 2>&1

printf '%s triage on %s (%s %s), %s\n' "$CVE" "$(hostname -s)" \
  "$HLS_OS" "$HLS_OS_VERSION" "$(date '+%F %R %Z')"

echo "=== 1. Affected? ==="
affected=unknown
if [ "$HLS_OS" = "rhel" ]; then
  pending="$(dnf -q updateinfo list --cve "$CVE" 2>/dev/null || true)"
  done_="$(dnf -q updateinfo list --installed --cve "$CVE" \
    2>/dev/null || true)"
  if [ -n "$pending" ]; then
    affected=yes
    printf 'Fix available, not installed:\n%s\n' "$pending"
  elif [ -n "$done_" ]; then
    affected=patched
    printf 'Fix already installed:\n%s\n' "$(head -n 3 <<<"$done_")"
  else
    affected=no
    echo "No advisory touches an installed package. Check the Red Hat"
    echo "CVE page for 'Affected' (fix deferred) before closing."
  fi
  if [ "${#PKGS[@]}" -eq 0 ] && [ -n "$pending" ]; then
    mapfile -t PKGS < <(awk '{print $3}' <<<"$pending" \
      | sed -E 's/-[^-]+-[^-]+$//' | sort -u)
  fi
else
  oval="/var/tmp/hls-incident/${FEED}"
  if [ ! -s "$oval" ] || [ -n "$(find "$oval" -mmin +720)" ]; then
    curl -fsSL "$OVAL_URL" | bunzip2 > "$oval"
  fi
  # USN definitions that list this CVE (patch class only)
  mapfile -t defs < <(awk -v c="ref_id=\"${CVE}\"" '
    /<definition id=/ { match($0, /id="[^"]+"/)
      id = substr($0, RSTART + 4, RLENGTH - 5)
      patch = ($0 ~ /class="patch"/) }
    index($0, c) && patch { print id }' "$oval" | sort -u)
  if [ "${#defs[@]}" -eq 0 ]; then
    affected=no
    echo "No USN lists ${CVE}. Confirm with: pro fix ${CVE} --dry-run"
  else
    for d in "${defs[@]}"; do
      r="$(oscap oval eval --id "$d" "$oval" 2>/dev/null \
        | awk '/^Definition/ {print $3}')"
      t="$(sed -n "/<definition id=\"${d}\"/,/<\\/title>/p" "$oval" \
        | grep -oE '<title>[^<]+' | sed 's/<title>//')"
      printf '%-5s %s\n' "$r" "$t"
      [ "$r" = "true" ] && affected=yes
    done
    if [ "$affected" != "yes" ]; then
      affected=patched
      echo "All notices are false: the fixed version is installed."
    fi
    if [ "${#PKGS[@]}" -eq 0 ]; then
      mapfile -t src < <(sed -n "/<definition id=\"${defs[0]}\"/,\
/<\\/definition>/p" "$oval" \
        | grep -oE 'comment="[a-z0-9.+-]+ source package' \
        | awk '{print substr($1, 10)}' | sort -u)
      for s in "${src[@]}"; do
        mapfile -t -O "${#PKGS[@]}" PKGS < <(dpkg-query -W \
          -f '${binary:Package} ${source:Package}\n' \
          | awk -v s="$s" '$2 == s {print $1}')
      done
    fi
  fi
fi
printf 'Verdict: %s\n' "$affected"

echo "=== 2. Exposed? ==="
exposed=no
if [ "${#PKGS[@]}" -eq 0 ]; then
  echo "No package given or derived; pass package names to check."
else
  printf 'Packages: %s\n' "${PKGS[*]}"
  if printf '%s\n' "${PKGS[@]}" | grep -qE '^(kernel|linux-image)'
  then
    exposed=yes
    printf 'Kernel package: always running (%s).\n' "$(uname -r)"
  fi
  files="$(mktemp)"
  trap 'rm -f "$files"' EXIT
  for p in "${PKGS[@]}"; do
    if [ "$HLS_OS" = "rhel" ]; then rpm -ql "$p" 2>/dev/null
    else dpkg -L "$p" 2>/dev/null; fi
  done | grep -E '/(s?bin|lib[^/]*)/' | while read -r f; do
    # regular files only, resolved: maps shows the real path
    [ -f "$f" ] && readlink -f "$f"
  done | sort -u > "$files" || true
  for m in /proc/[0-9]*/maps; do
    pid="${m#/proc/}"; pid="${pid%/maps}"
    grep -qF -f "$files" "$m" 2>/dev/null || continue
    where=host
    # The cgroup names the runtime. Mount namespaces and roots do
    # not: systemd sandboxes (Lesson 9.2) and chrooting daemons
    # differ too.
    if grep -qE 'docker-|libpod-|kubepods|crio-' \
      "/proc/${pid}/cgroup" 2>/dev/null; then
      where=container
    fi
    comm="$(cat "/proc/${pid}/comm" 2>/dev/null || echo '?')"
    socks="$(ss -tulnpH 2>/dev/null | { grep "pid=${pid}," || true; } \
      | awk '{print $1 " " $5}' | sort -u | paste -sd, -)"
    printf '  pid %-7s %-16s %-9s %s\n' "$pid" "$comm" "$where" \
      "${socks:-no listening sockets}"
    if [ "$where" = host ] && [ -n "$socks" ]; then
      if grep -qvE ' (127\.|\[::1\])' <<<"${socks//,/$'\n'}"; then
        exposed=yes
      fi
    fi
  done
  echo "(container rows use the image's copy: scan it, Lesson 14.2)"
fi
printf 'Verdict: %s\n' "$exposed"

echo "=== 3. In CISA KEV? ==="
kev=no
if [ -r "$KEV_FILE" ]; then
  row="$(jq -r --arg c "$CVE" '.vulnerabilities[]
    | select(.cveID == $c) | "added \(.dateAdded), due \(.dueDate),"
      + " ransomware: \(.knownRansomwareCampaignUse)"' "$KEV_FILE")"
  if [ -n "$row" ]; then kev=yes; printf '%s\n' "$row"; fi
  printf 'Catalog %s. Verdict: %s\n' \
    "$(jq -r .catalogVersion "$KEV_FILE")" "$kev"
else
  warn "No ${KEV_FILE}; run 02-intel/kev-pull.sh."
fi

echo "=== 4. Exploitation likely? (EPSS) ==="
epss="$(curl -fsS --max-time 15 "${EPSS_URL}${CVE}" 2>/dev/null \
  | jq -r '.data[0] | "\(.epss) \(.percentile)"' 2>/dev/null || true)"
if [ -n "$epss" ] && [ "$epss" != "null null" ]; then
  read -r score pct <<<"$epss"
  printf 'EPSS %s (percentile %s)\n' "$score" "$pct"
else
  score=0
  echo "No EPSS score yet. Check the vendor advisory for public PoCs."
fi

echo "=== Decision ==="
hot="$(awk -v s="$score" 'BEGIN {print (s >= 0.1) ? 1 : 0}')"
if [ "$affected" = "no" ]; then
  echo "NOT AFFECTED: record the result and close."
elif [ "$affected" = "patched" ]; then
  echo "PATCHED: confirm with post-patch-check.sh (reboot/restarts)."
elif [ "$kev" = yes ] && [ "$exposed" = yes ]; then
  echo "EMERGENCY: mitigate now (13.2), patch within 3 days (13.3)."
elif [ "$kev" = yes ] \
  || { [ "$exposed" = yes ] && [ "$hot" -eq 1 ]; }; then
  echo "EXPEDITE: patch within days, not at the monthly window."
else
  echo "SCHEDULED: fix in the next monthly patch window."
fi
printf 'Saved: %s\n' "$PAGE"
