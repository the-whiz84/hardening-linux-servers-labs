#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os ubuntu

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] check Ubuntu Pro and canonical-livepatch status\n'
  exit 0
fi

echo "=== Running kernel ==="
printf 'Kernel: %s\n' "$(uname -r)"

echo "=== Ubuntu Pro Livepatch entitlement ==="
if command -v pro >/dev/null 2>&1 && command -v jq >/dev/null 2>&1
then
  pro status --format json 2>/dev/null | jq -r '
    "Attached: \(.attached)",
    (.services[]? | select(.name == "livepatch")
      | "Livepatch: \(.status) (\(.available))")'
else
  warn "ubuntu-pro-client or jq not installed."
fi

echo "=== canonical-livepatch client ==="
if command -v canonical-livepatch >/dev/null 2>&1; then
  canonical-livepatch status || true
else
  warn "canonical-livepatch not installed (requires Ubuntu Pro)."
fi
