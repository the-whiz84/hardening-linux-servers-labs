#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] run sshd -t and inspect effective sshd -T policy\n'
  exit 0
fi

require_root

echo "=== OpenSSH syntax check ==="
sshd -t
ok "sshd -t passed."

echo "=== Effective OpenSSH authentication policy ==="
keys=(
  permitrootlogin passwordauthentication
  kbdinteractiveauthentication authenticationmethods
  allowgroups allowusers maxauthtries x11forwarding
  persourcepenalties trustedusercakeys listenaddress
)
pat="^($(IFS='|'; printf '%s' "${keys[*]}")) "
sshd -T | grep -iE "$pat" | sort
