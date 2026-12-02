#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os rhel

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] check kpatch list and available kpatch-patch RPMs\n'
  exit 0
fi

echo "=== Running kernel ==="
printf 'Kernel: %s\n' "$(uname -r)"

echo "=== kpatch loaded and installed modules ==="
if command -v kpatch >/dev/null 2>&1; then
  kpatch list
else
  warn "kpatch not installed; run: sudo dnf install -y kpatch"
fi

echo "=== Available kpatch-patch packages ==="
dnf list available 'kpatch-patch-*' -q 2>/dev/null \
  | head -n 10 || warn "No kpatch-patch packages listed."
