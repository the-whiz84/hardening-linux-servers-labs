#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] inspect live nftables tables and ruleset\n'
  exit 0
fi

require_root
command -v nft >/dev/null 2>&1 || fail "nft is required."

echo "=== Active nftables tables ==="
nft list tables

echo "=== Active nftables ruleset (first 40 lines) ==="
nft list ruleset | sed -n '1,40p'
