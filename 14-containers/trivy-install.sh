#!/usr/bin/env bash
set -euo pipefail

# Install a pinned Trivy release only after cosign verifies the
# Sigstore bundle on its checksum file. Never install a floating tag:
# v0.69.4-v0.69.6 shipped from a hijacked pipeline (CVE-2026-33634).

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any

VER="${TRIVY_VERSION:-0.77.0}"
COSIGN_VER="3.1.6"
COSIGN_SHA="318a99ade4156a0c4113aa983b46c0a0"
COSIGN_SHA+="830fa7896a096c63121ee47b610a94c6"
GH=https://github.com
REL="${GH}/aquasecurity/trivy/releases/download/v${VER}"
ID="${GH}/aquasecurity/trivy/.github/workflows/"
ID+="reusable-release.yaml@refs/tags/v${VER}"
ISSUER=https://token.actions.githubusercontent.com

APPLY=0
for arg in "$@"; do
  case "$arg" in
    --apply) APPLY=1 ;;
    --dry-run) ;;
    *) fail "Usage: $0 [--dry-run | --apply]" ;;
  esac
done
if [ "$DRY_RUN" -eq 0 ] && [ "$APPLY" -eq 0 ]; then
  fail "Pass --dry-run to preview or --apply to install."
fi
require_root

echo "=== cosign ==="
# RHEL's sudo secure_path omits /usr/local/bin, so look there too.
COSIGN="$(command -v cosign || true)"
[ -n "$COSIGN" ] || [ ! -x /usr/local/bin/cosign ] \
  || COSIGN=/usr/local/bin/cosign
if [ -n "$COSIGN" ]; then
  ok "cosign present: ${COSIGN}"
elif [ "$HLS_OS" = "ubuntu" ]; then
  run env DEBIAN_FRONTEND=noninteractive \
    apt-get install -y -q cosign
  COSIGN=/usr/bin/cosign
else
  # RHEL 10 has no cosign RPM: pinned binary, checked by SHA-256.
  url="${GH}/sigstore/cosign/releases/download"
  run curl -fsSLo /tmp/cosign \
    "${url}/v${COSIGN_VER}/cosign-linux-amd64"
  if [ "$DRY_RUN" -eq 0 ]; then
    echo "${COSIGN_SHA}  /tmp/cosign" | sha256sum -c - \
      || fail "cosign checksum mismatch; not installing."
  fi
  run install -m 0755 /tmp/cosign /usr/local/bin/cosign
  run rm -f /tmp/cosign
  COSIGN=/usr/local/bin/cosign
fi

echo "=== Download Trivy v${VER} ==="
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
tarball="trivy_${VER}_Linux-64bit.tar.gz"
sums="trivy_${VER}_checksums.txt"
for f in "$tarball" "$sums" "${sums}.sigstore.json"; do
  run curl -fsSLo "${work}/${f}" "${REL}/${f}"
done

echo "=== Verify signature, then checksum ==="
run "$COSIGN" verify-blob "${work}/${sums}" \
  --bundle "${work}/${sums}.sigstore.json" \
  --certificate-identity "$ID" \
  --certificate-oidc-issuer "$ISSUER"
if [ "$DRY_RUN" -eq 0 ]; then
  (cd "$work" && grep "  ${tarball}\$" "$sums" | sha256sum -c -) \
    || fail "Tarball checksum mismatch; not installing."
fi

echo "=== Install ==="
run tar -C "$work" -xzf "${work}/${tarball}" trivy
run install -m 0755 "${work}/trivy" /usr/local/bin/trivy
# fapolicyd (Lesson 8.3) denies untrusted binaries to non-root users.
if systemctl is-active -q fapolicyd 2>/dev/null; then
  for bin in /usr/local/bin/trivy /usr/local/bin/cosign; do
    [ -x "$bin" ] || [ "$DRY_RUN" -eq 1 ] || continue
    run fapolicyd-cli --file delete "$bin" --trust-file hls-tools \
      >/dev/null 2>&1 || true
    run fapolicyd-cli --file add "$bin" --trust-file hls-tools
  done
  run fapolicyd-cli --update
fi
if [ "$DRY_RUN" -eq 0 ]; then
  "$COSIGN" version 2>/dev/null | grep -m1 GitVersion || true
  /usr/local/bin/trivy --version | head -n 1
  ok "Trivy ${VER} installed after signature and checksum checks."
fi
