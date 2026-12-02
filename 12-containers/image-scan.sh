#!/usr/bin/env bash
set -euo pipefail

# Scan images with Trivy and print vulnerability counts by severity.
#   image-scan.sh <image>...            scan images as they are
#   image-scan.sh --rebuild <image>     rebuild with package updates,
#                                       then scan old and new
# Runs as a normal user with Podman (rootless) or Docker access.

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any

REBUILD=0
IMAGES=()
for arg in "$@"; do
  case "$arg" in
    --rebuild) REBUILD=1 ;;
    --dry-run) ;;
    -*) fail "Unknown option: $arg" ;;
    *) IMAGES+=("$arg") ;;
  esac
done
if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] trivy image scan, counts by severity\n'
  [ "$REBUILD" -eq 0 ] || printf '[DRY-RUN] rebuild with updates\n'
  exit 0
fi
[ "${#IMAGES[@]}" -gt 0 ] \
  || fail "Usage: $0 [--rebuild] <image>..."
command -v trivy >/dev/null || fail "Install Trivy first."
command -v jq >/dev/null || fail "Install jq first."

if command -v podman >/dev/null; then
  ENGINE=podman
elif command -v docker >/dev/null; then
  ENGINE=docker
else
  fail "Need podman or docker."
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# scan <image>: save from the local engine so Trivy needs no socket
scan() {
  local img="$1" tar="${work}/image.tar" out="${work}/scan.json"
  $ENGINE image inspect "$img" >/dev/null 2>&1 \
    || $ENGINE pull -q "$img" >/dev/null
  $ENGINE save -o "$tar" "$img" >/dev/null 2>&1 \
    || fail "Cannot export ${img} from ${ENGINE}."
  trivy image -q --scanners vuln --input "$tar" \
    --format json -o "$out"
  rm -f "$tar"
  local counts
  counts="$(jq -r '[.Results[]?.Vulnerabilities[]?] as $v
    | ["CRITICAL","HIGH","MEDIUM","LOW","UNKNOWN"]
    | map(. as $s | [$v[] | select(.Severity == $s)] | length)
    + [[$v[] | select((.FixedVersion // "") != "")] | length]
    | map(tostring) | join(" ")' "$out")"
  # shellcheck disable=SC2086
  printf '%-44.44s %4s %5s %4s %4s %4s %8s\n' "$img" $counts
}

header() {
  printf '%-44s %4s %5s %4s %4s %4s %8s\n' IMAGE CRIT HIGH MED \
    LOW UNK FIXABLE
}

if [ "$REBUILD" -eq 0 ]; then
  echo "=== Trivy $(trivy --version | sed -n '1s/Version: //p') ==="
  header
  for img in "${IMAGES[@]}"; do scan "$img"; done
  exit 0
fi

base="${IMAGES[0]}"
new="localhost/hls-rebuilt:$(date +%Y%m%d)"
$ENGINE image inspect "$base" >/dev/null 2>&1 \
  || $ENGINE pull -q "$base" >/dev/null
user="$($ENGINE image inspect -f '{{.Config.User}}' "$base")"

echo "=== Rebuild ${base} with current packages ==="
cat > "${work}/Containerfile" <<CF
FROM ${base}
USER 0
RUN if command -v apk; then apk upgrade --no-cache; \\
  elif command -v microdnf; then microdnf -y upgrade \\
    && microdnf clean all; \\
  elif command -v dnf; then dnf -y upgrade && dnf clean all; \\
  elif command -v apt-get; then apt-get update \\
    && apt-get -y upgrade && rm -rf /var/lib/apt/lists/*; \\
  else echo "no package manager" >&2; exit 1; fi
USER ${user:-0}
CF
$ENGINE build -q -t "$new" -f "${work}/Containerfile" "$work"

echo "=== Before and after ==="
header
scan "$base"
scan "$new"
