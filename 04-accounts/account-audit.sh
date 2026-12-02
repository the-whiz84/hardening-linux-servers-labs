#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] audit UID 0 accounts, login shells, shadow state\n'
  exit 0
fi

echo "=== UID 0 accounts ==="
uid0="$(awk -F: '$3 == 0 { print $1 }' /etc/passwd)"
printf '%s\n' "$uid0"
if [ "$uid0" = "root" ]; then
  ok "Only root has UID 0."
else
  warn "Extra UID 0 accounts detected."
fi

echo "=== Accounts with interactive login shells ==="
printf '%-16s %-6s %-22s %s\n' "USER" "UID" "SHELL" "PASS_STATE"
while IFS=: read -r user _ uid _ _ _ shell; do
  case "$shell" in
    */nologin|*/false|/bin/sync|/sbin/halt|/sbin/shutdown)
      continue
      ;;
  esac
  state="run-with-sudo"
  if [ "$(id -u)" -eq 0 ] && [ -r /etc/shadow ]; then
    pw="$(awk -F: -v u="$user" '$1 == u { print $2 }' /etc/shadow)"
    case "$pw" in
      "")     state="EMPTY!" ;;
      "*")    state="star-no-pw" ;;
      "!"|"!!") state="locked" ;;
      "!"*)   state="locked-hash" ;;
      *)      state="password-set" ;;
    esac
  fi
  printf '%-16s %-6s %-22s %s\n' "$user" "$uid" "$shell" "$state"
done < /etc/passwd
