#!/usr/bin/env bash
# Shared OS detection and safety guards sourced by every lab script.

if [ ! -r /etc/os-release ]; then
  printf '[FAIL] Cannot read /etc/os-release.\n' >&2
  exit 2
fi

# shellcheck source=/dev/null
. /etc/os-release

case "${ID:-}" in
  rhel)
    HLS_OS="rhel"
    ;;
  ubuntu)
    HLS_OS="ubuntu"
    ;;
  *)
    case " ${ID_LIKE:-} " in
      *" rhel "*)
        HLS_OS="rhel"
        printf '[WARN] %s maps to rhel (untested rebuild).\n' \
          "${ID:-unknown}" >&2
        ;;
      *)
        printf '[FAIL] Unsupported OS: %s\n' "${ID:-unknown}" >&2
        exit 2
        ;;
    esac
    ;;
esac

HLS_OS_VERSION="${VERSION_ID:-unknown}"
DRY_RUN="${DRY_RUN:-0}"

for _hls_arg in "$@"; do
  if [ "$_hls_arg" = "--dry-run" ]; then
    DRY_RUN=1
  fi
done
unset _hls_arg

export HLS_OS HLS_OS_VERSION DRY_RUN

ok() {
  printf '[ OK ] %s\n' "$*"
}

warn() {
  printf '[WARN] %s\n' "$*" >&2
}

fail() {
  printf '[FAIL] %s\n' "$*" >&2
  exit 1
}

require_os() {
  local target="${1:-}"
  if [ "$target" = "any" ] || [ "$target" = "$HLS_OS" ]; then
    return 0
  fi
  printf 'This script is for %s; you are on %s.\n' \
    "$target" "$HLS_OS" >&2
  exit 2
}

require_root() {
  if [ "$(id -u)" -ne 0 ]; then
    if [ "${DRY_RUN:-0}" -eq 1 ]; then
      warn "Dry run without root; previewing commands only."
      return 0
    fi
    printf 'Run this script with sudo (root required).\n' >&2
    exit 2
  fi
}

require_book1_stack() {
  if [ ! -d /srv/stacks ]; then
    printf 'No Book 1 stack found at /srv/stacks; skipping.\n'
    exit 0
  fi
}

run() {
  if [ "${DRY_RUN:-0}" -eq 1 ]; then
    printf '[DRY-RUN] %s\n' "$*"
    return 0
  fi
  printf '+ %s\n' "$*"
  "$@"
}

backup_file() {
  local target="$1"
  local ts backup
  if [ ! -e "$target" ]; then
    return 0
  fi
  ts="$(date -u +%Y%m%dT%H%M%SZ)"
  backup="${target}.hls-${ts}"
  run cp -p "$target" "$backup"
  printf 'Restore: sudo cp -p %s %s\n' "$backup" "$target"
}
