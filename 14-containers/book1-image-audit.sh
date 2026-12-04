#!/usr/bin/env bash
set -euo pipefail

# Audit Book 1 images for what a container should never carry: an
# sshd binary, OpenSSH packages, or accounts with a usable password.
# Reads each image's filesystem from a created (never started)
# container. Pass image names, or audit every running container.

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os ubuntu
require_book1_stack

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] audit images for sshd, openssh, passwords\n'
  exit 0
fi
docker info >/dev/null 2>&1 \
  || fail "No Docker access (use sudo or the docker group)."

if [ "$#" -gt 0 ]; then
  images=("$@")
else
  mapfile -t images < <(docker ps --format '{{.Image}}' | sort -u)
fi

# cat_file <cid> <path>: print one file (following symlinks such as
# /etc/os-release), or nothing if the image lacks it
cat_file() {
  docker cp -L "$1:$2" - 2>/dev/null | tar -xOf - 2>/dev/null || true
}

printf '%-36s %-14s %-5s %-8s %s\n' IMAGE BASE SSHD OPENSSH \
  PASSWORD-ACCOUNTS
bad=0
for img in "${images[@]}"; do
  cid="$(docker create "$img" 2>/dev/null)" \
    || { warn "Cannot create ${img}"; continue; }
  base="$(cat_file "$cid" /etc/os-release \
    | sed -n 's/^ID=//p' | tr -d '"')"
  base="${base:-scratch}"
  ver="$(cat_file "$cid" /etc/os-release \
    | sed -n 's/^VERSION_ID=//p' | tr -d '"')"
  [ -z "$ver" ] || base="${base}-${ver}"

  # Capture first: grep -q on a live pipe trips pipefail (SIGPIPE).
  files="$(docker export "$cid" | tar -tf -)"
  sshd=no
  grep -qE '(^|/)s?bin/sshd$' <<<"$files" && sshd=YES
  pkgs="$(cat_file "$cid" /lib/apk/db/installed)"
  pkgs+="$(cat_file "$cid" /var/lib/dpkg/status)"
  pkg=no
  grep -qE '^(P:openssh(-server)?|Package: openssh-(server|client))$' \
    <<<"$pkgs" && pkg=YES
  shadow="$(cat_file "$cid" /etc/shadow)"
  if [ -z "$shadow" ]; then
    pw=""; pwshow="no /etc/shadow"
  else
    pw="$(printf '%s\n' "$shadow" \
      | awk -F: '$2 !~ /^[!*]/ {print $1}' | paste -sd, -)"
    pwshow="${pw:-none}"
  fi
  docker rm "$cid" >/dev/null

  printf '%-36.36s %-14.14s %-5s %-8s %s\n' "$img" "$base" "$sshd" \
    "$pkg" "$pwshow"
  if [ "$sshd" = YES ] || [ "$pkg" = YES ] || [ -n "$pw" ]; then
    bad=1
  fi
done

if [ "$bad" -eq 0 ]; then
  ok "No sshd, OpenSSH, or password-capable accounts in any image."
else
  warn "Rebuild or replace the flagged images."
  exit 1
fi
