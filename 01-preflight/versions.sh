#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any

rpm_ver() {
  local pkg="$1"
  local ver
  if rpm -q "$pkg" >/dev/null 2>&1; then
    ver="$(rpm -q --qf '%{VERSION}-%{RELEASE}\n' "$pkg" \
      | sort -V | tail -n 1)"
    printf '%-28s %s\n' "$pkg" "$ver"
  else
    printf '%-28s not installed\n' "$pkg"
  fi
}

deb_ver() {
  local pkg="$1"
  local out status ver
  out="$(dpkg-query -W -f='${Status}|${Version}' "$pkg" \
    2>/dev/null || true)"
  status="${out%%|*}"
  ver="${out#*|}"
  if [ "$status" = "install ok installed" ]; then
    printf '%-28s %s\n' "$pkg" "$ver"
  else
    printf '%-28s not installed\n' "$pkg"
  fi
}

bin_ver() {
  local name="$1"
  shift
  local ver
  if command -v "$name" >/dev/null 2>&1; then
    ver="$("$@" 2>/dev/null | head -n 1 || true)"
    printf '%-28s %s\n' "$name" "${ver:-installed}"
  else
    printf '%-28s not installed\n' "$name"
  fi
}

echo "=== Running OS and kernel ==="
printf '%-28s %s (%s)\n' "os" "$HLS_OS" "$HLS_OS_VERSION"
printf '%-28s %s\n' "kernel-running" "$(uname -r)"

echo "=== Pinned packages ==="
if [ "$HLS_OS" = "rhel" ]; then
  rhel_pkgs=(
    dnf dnf-automatic yum-utils dnf-plugins-core kpatch
    sudo pam authselect libpwquality openssh-server
    crypto-policies firewalld nftables selinux-policy
    policycoreutils policycoreutils-python-utils
    setools-console setroubleshoot-server php httpd
    fapolicyd systemd kernel audit aide rsyslog
    rsyslog-openssl podman crun container-selinux
    jq curl mokutil openscap-scanner scap-security-guide
    glibc openssl-libs openssl
  )
  for pkg in "${rhel_pkgs[@]}"; do
    rpm_ver "$pkg"
  done
  bin_ver trivy trivy --version
  if command -v cosign >/dev/null 2>&1; then
    cv="$(cosign version 2>&1 \
      | awk '/GitVersion/{print $2; exit}' || true)"
    printf '%-28s %s\n' "cosign" "${cv:-installed}"
  else
    printf '%-28s not installed\n' "cosign"
  fi
else
  ubuntu_pkgs=(
    unattended-upgrades needrestart ubuntu-pro-client
    sudo-rs sudo libpam-modules libpam-pwquality
    openssh-server ufw nftables fail2ban apparmor
    apparmor-utils php8.5-fpm apache2 systemd auditd
    aide aide-common rsyslog rsyslog-openssl podman
    cosign jq curl bzip2 mokutil rust-coreutils
    openscap-scanner ssg-debderived libc6 openssl
  )
  for pkg in "${ubuntu_pkgs[@]}"; do
    deb_ver "$pkg"
  done
  bin_ver python3 python3 --version
  bin_ver trivy trivy --version

  if [ -d /srv/stacks ]; then
    echo "=== Book 1 stack packages ==="
    for pkg in docker-ce docker-compose-plugin tailscale sqlite3; do
      deb_ver "$pkg"
    done
    bin_ver restic restic version
  fi
fi
