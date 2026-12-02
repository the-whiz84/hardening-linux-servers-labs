#!/usr/bin/env bash
set -euo pipefail

# Book 1 Docker hardening check.
#   book1-stack-check.sh            verify only (read-only)
#   book1-stack-check.sh --apply    merge "no-new-privileges": true
#                                   into daemon.json, validate, restart
# live-restore keeps containers running while dockerd restarts.

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os ubuntu
require_book1_stack

APPLY=0
for arg in "$@"; do
  case "$arg" in
    --apply) APPLY=1 ;;
    --dry-run) ;;
    *) fail "Usage: $0 [--dry-run | --apply]" ;;
  esac
done
require_root

CONF=/etc/docker/daemon.json
REF="$(dirname "$0")/book1-daemon.json"

if [ "$APPLY" -eq 1 ] || [ "$DRY_RUN" -eq 1 ]; then
  echo "=== Merge no-new-privileges into ${CONF} ==="
  new="$(mktemp)"
  if [ -s "$CONF" ]; then
    jq '. + {"no-new-privileges": true}' "$CONF" > "$new"
  else
    cp "$REF" "$new"
  fi
  run dockerd --validate --config-file "$new"
  backup_file "$CONF"
  run install -m 0644 "$new" "$CONF"
  rm -f "$new"
  run systemctl restart docker
  if [ "$DRY_RUN" -eq 1 ]; then
    printf '[DRY-RUN] verify daemon, containers, AF_ALG probe\n'
    exit 0
  fi
  sleep 5
fi

echo "=== Daemon ==="
dockerd --validate --config-file "$CONF"
docker info --format 'logging={{.LoggingDriver}}
live-restore={{.LiveRestoreEnabled}}'
docker info --format '{{join .SecurityOptions " "}}'
jq -c '{"log-opts", "no-new-privileges"}' "$CONF"

echo "=== Running containers ==="
printf '%-28s %-4s %-5s %-5s %-4s %-8s %s\n' NAME NNP CAPS PIDS \
  RO SECCOMP APPARMOR
for name in $(docker ps --format '{{.Names}}' | sort); do
  pid="$(docker inspect -f '{{.State.Pid}}' "$name")"
  st="/proc/${pid}/status"
  nnp="$(awk '/^NoNewPrivs:/ {print $2}' "$st")"
  capeff="$(awk '/^CapEff:/ {print $2}' "$st")"
  caps=0
  for ((v = 16#${capeff}; v > 0; v >>= 1)); do
    caps=$((caps + (v & 1)))
  done
  sc="$(awk '/^Seccomp:/ {print ($2 == 2 ? "filter" : "OFF")}' "$st")"
  aa="$(sed 's/ (.*//' "/proc/${pid}/attr/current" 2>/dev/null)"
  pids="$(docker inspect -f '{{.HostConfig.PidsLimit}}' "$name")"
  ro="$(docker inspect -f '{{.HostConfig.ReadonlyRootfs}}' "$name")"
  [ "$pids" != "<nil>" ] && [ "$pids" != "0" ] || pids=-
  printf '%-28.28s %-4s %-5s %-5s %-4s %-8s %s\n' "$name" \
    "$([ "$nnp" = 1 ] && echo yes || echo NO)" "$caps" "$pids" \
    "$([ "$ro" = true ] && echo yes || echo no)" "$sc" "${aa:-none}"
done
echo "(CAPS: effective capabilities of PID 1; Docker's default is 14."
echo " An init such as tini stays root and keeps what cap_add grants.)"

echo "=== AF_ALG socket probe (Copy Fail control) ==="
# Any image with python3 works; uptime-kuma ships one.
img="${HLS_PROBE_IMAGE:-louislam/uptime-kuma:2.5.13-rootless}"
probe='import socket
try:
    socket.socket(socket.AF_ALG, socket.SOCK_SEQPACKET)
    print("created")
except OSError as e:
    print(e.errno, e.strerror)'
res="$(docker run --rm --network none --entrypoint python3 "$img" \
  -c "$probe" 2>&1 || true)"
printf 'default profile: %s\n' "$res"
case "$res" in
  1\ *) ok "Default seccomp returns EPERM for socket(AF_ALG)." ;;
  13\ *) warn "Blocked by AppArmor only; seccomp filter missing?" ;;
  *) warn "AF_ALG socket was not blocked: ${res}" ;;
esac
