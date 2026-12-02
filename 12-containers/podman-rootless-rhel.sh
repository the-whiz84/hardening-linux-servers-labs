#!/usr/bin/env bash
set -euo pipefail

# Rootless Podman on RHEL 10: user namespace, SELinux volume labels,
# and a digest-pinned image. Run as your normal user, not root; the
# install step calls sudo itself.

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os rhel

IMAGE="${HLS_IMAGE:-registry.access.redhat.com/ubi10/ubi-minimal}"
# ubi10/ubi-minimal 10.3-1796161733, built 2026-12-01
D="sha256:2cf29377974d8deebcedfcdcaba318f8"
D+="cfbf3bd553f94aaa26d0341ae45368ce"
DIGEST="${HLS_DIGEST:-$D}"
REF="${IMAGE}@${DIGEST}"
DATA="${HOME}/hls-podman"

APPLY=0
for arg in "$@"; do
  case "$arg" in
    --apply) APPLY=1 ;;
    --dry-run) ;;
    *) fail "Usage: $0 [--dry-run | --apply]" ;;
  esac
done
if [ "$DRY_RUN" -eq 0 ] && [ "$APPLY" -eq 0 ]; then
  fail "Pass --dry-run to preview or --apply to run."
fi
if [ "$(id -u)" -eq 0 ] && [ "$DRY_RUN" -eq 0 ]; then
  fail "Run as your normal user; rootless means no sudo here."
fi
ME="$(id -un)"

echo "=== Install Podman ==="
if rpm -q podman >/dev/null 2>&1; then
  ok "$(rpm -q podman crun container-selinux | tr '\n' ' ')"
else
  run sudo dnf install -y -q podman
fi

echo "=== Subordinate ID ranges for ${ME} ==="
for f in /etc/subuid /etc/subgid; do
  line="$(grep "^${ME}:" "$f" || true)"
  if [ -n "$line" ]; then
    ok "${f}: ${line}"
  else
    warn "No ${f} range. Fix: sudo usermod --add-subuids"
    warn "  524288-589823 --add-subgids 524288-589823 ${ME}"
  fi
done
[ "$DRY_RUN" -eq 1 ] && {
  printf '[DRY-RUN] podman info, pinned pull, :Z volume test\n'
  exit 0
}

echo "=== Rootless engine ==="
podman info --format 'rootless={{.Host.Security.Rootless}}
selinux={{.Host.Security.SELinuxEnabled}}
cgroups={{.Host.CgroupsVersion}} network={{.Host.NetworkBackend}}
runtime={{.Host.OCIRuntime.Version}}' | head -n 4
echo "uid_map inside the user namespace:"
podman unshare cat /proc/self/uid_map

echo "=== Pull by digest ==="
podman pull -q "$REF" >/dev/null
podman image inspect -f '{{.Digest}}' "$REF"

echo "=== Volume with :Z (private SELinux label) ==="
mkdir -p "${DATA}/labeled" "${DATA}/unlabeled"
podman run --rm -v "${DATA}/labeled:/data:Z" "$REF" \
  sh -c 'id -u; touch /data/from-container'
ls -lZ "${DATA}/labeled"

echo "=== Same mount without :Z (expect Permission denied) ==="
if podman run --rm -v "${DATA}/unlabeled:/data" "$REF" \
  touch /data/x 2>&1; then
  warn "Write succeeded without a label; check SELinux mode."
else
  ok "SELinux blocked the unlabeled mount."
fi

echo "=== Container root is ${ME} on the host ==="
cid="$(podman run -d --rm "$REF" sleep 60)"
podman top "$cid" user huser label
ps -o user=,label=,args= -C sleep | grep 'sleep 60' || true
podman stop -t 0 "$cid" >/dev/null
rm -rf "$DATA"
ok "Rootless checks complete."
