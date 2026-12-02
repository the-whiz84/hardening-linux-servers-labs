#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] inspect system crypto policy and SSH KEX/ciphers\n'
  exit 0
fi

if [ "$HLS_OS" = "rhel" ]; then
  echo "=== RHEL system-wide crypto policy ==="
  update-crypto-policies --show
fi

echo "=== Client-supported post-quantum KEX ==="
ssh -Q kex | grep -E 'mlkem|sntrup' || warn "No PQ KEX listed."

if [ "$(id -u)" -eq 0 ]; then
  echo "=== Effective sshd crypto algorithms ==="
  sshd -T | grep -iE '^(kexalgorithms|ciphers|macs) '
else
  warn "Run with sudo to inspect effective sshd -T algorithms."
fi
