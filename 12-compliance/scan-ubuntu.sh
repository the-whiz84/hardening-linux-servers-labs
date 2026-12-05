#!/usr/bin/env bash
set -euo pipefail

# Ubuntu 26.04 has no CIS SCAP content yet: ssg-debderived 0.1.79
# stops at 24.04 and marks every rule notapplicable here. This script
# pairs two checks that do work today:
#   1. oscap oval eval against Canonical's USN OVAL feed (patches)
#   2. host controls mapped to CIS Ubuntu 24.04 IDs (the IDs come
#      from ssg-ubuntu2404 references; recheck when CIS 26.04 SCAP
#      content ships)
# Output goes to /var/tmp/hls-scap/<timestamp>/.

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os ubuntu

FEED=com.ubuntu.resolute.usn.oval.xml
URL="https://security-metadata.canonical.com/oval/${FEED}.bz2"
OUT="/var/tmp/hls-scap/$(date +%Y%m%dT%H%M%S)"

APPLY=0
for arg in "$@"; do
  case "$arg" in
    --apply) APPLY=1 ;;
    --dry-run) ;;
    *) fail "Usage: $0 [--dry-run | --apply]" ;;
  esac
done
if [ "$DRY_RUN" -eq 0 ] && [ "$APPLY" -eq 0 ]; then
  fail "Pass --dry-run to preview or --apply to install and scan."
fi
require_root

echo "=== Scanner ==="
if ! command -v oscap >/dev/null; then
  run env DEBIAN_FRONTEND=noninteractive \
    apt-get install -y -q openscap-scanner bzip2
fi
if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] USN OVAL eval + CIS-mapped host checks\n'
  exit 0
fi
oscap --version | head -n 1
# Official 26.04 content replaces stage 2 once it ships (Lesson 12.2).
ds26=/usr/share/xml/scap/ssg/content/ssg-ubuntu2604-ds.xml
if [ -s "$ds26" ]; then
  printf 'Found %s: prefer its CIS profiles (12.2).\n' "$ds26"
  oscap info --profiles "$ds26" | grep -i cis || true
fi
install -d -m 0700 "$OUT"

echo "=== 1. USN OVAL: pending security updates ==="
curl -fsSL -o "${OUT}/${FEED}.bz2" "$URL"
bunzip2 "${OUT}/${FEED}.bz2"
oscap oval eval --results "${OUT}/usn-results.xml" \
  --report "${OUT}/usn-report.html" "${OUT}/${FEED}" \
  > "${OUT}/usn.log" 2>&1
total="$(grep -c '^Definition ' "${OUT}/usn.log" || true)"
hits="$(awk '/^Definition .*: true$/ {sub(/:$/, "", $2); print $2}' \
  "${OUT}/usn.log")"
# Hits: patch-class definitions only (skip the "26.04 installed"
# inventory check). [esm] = the fix ships only in Ubuntu Pro (ESM).
n=0
for id in $hits; do
  blk="$(sed -n "/<definition id=\"${id}\"/,/<\/definition>/p" \
    "${OUT}/${FEED}")"
  grep -q 'class="patch"' <<<"$blk" || continue
  t="$(grep -m1 -oE '<title>[^<]+' <<<"$blk" | sed 's/<title>//')"
  if grep -q 'in esm-' <<<"$blk"; then t="${t} [esm]"; fi
  printf '  %s\n' "$t"
  n=$((n + 1))
done
printf 'USN definitions evaluated: %s, pending on this host: %s\n' \
  "$total" "$n"
echo "Report: ${OUT}/usn-report.html"

echo "=== 2. Host controls mapped to CIS Ubuntu 24.04 ==="
pass=0; failn=0
res="${OUT}/cis-mapped.txt"
: > "$res"
check() {  # check <cis-id> <label> <command...>
  local id="$1" label="$2"; shift 2
  if "$@" >/dev/null 2>&1; then
    printf 'PASS %-8s %s\n' "$id" "$label" | tee -a "$res"
    pass=$((pass + 1))
  else
    printf 'FAIL %-8s %s\n' "$id" "$label" | tee -a "$res"
    failn=$((failn + 1))
  fi
}
SSHD="$(sshd -T 2>/dev/null)"
sshd_is() { grep -qix "$1 $2" <<<"$SSHD"; }
sshd_le() { awk -v k="$1" -v n="$2" 'tolower($1) == k && $2 + 0 <= n \
  {f = 1} END {exit !f}' <<<"$SSHD"; }
sysctl_is() { [ "$(sysctl -n "$1")" = "$2" ]; }
mod_off() { modprobe -n -v "$1" 2>&1 \
  | grep -qE 'install /bin/(false|true)'; }
pkg() { dpkg-query -W -f '${Status}' "$1" 2>/dev/null \
  | grep -q 'install ok installed'; }
no_pkg() { ! pkg "$1"; }
on() { systemctl is-enabled -q "$1" && systemctl is-active -q "$1"; }
off() { ! systemctl is-enabled -q "$1"; }
jconf() { systemd-analyze cat-config systemd/journald.conf \
  | grep -E "^$1=" | tail -n 1 | grep -qx "$1=$2"; }
sudo_has() { grep -rqsE "^Defaults.*\\b$1\\b" /etc/sudoers \
  /etc/sudoers.d; }
weak_kex() { grep -i '^kexalgorithms ' <<<"$SSHD" \
  | grep -qE 'group1-|group14-sha1|exchange-sha1'; }

check 1.1.1.1 "cramfs disabled" mod_off cramfs
check 1.1.1.2 "freevxfs disabled" mod_off freevxfs
check 1.1.1.3 "hfs disabled" mod_off hfs
check 1.1.1.4 "hfsplus disabled" mod_off hfsplus
check 1.1.1.5 "jffs2 disabled" mod_off jffs2
check 1.1.1.8 "udf disabled" mod_off udf
check 1.1.1.9 "usb-storage disabled" mod_off usb-storage
check 1.3.1.1 "AppArmor installed" pkg apparmor
check 1.3.1.2 "AppArmor enabled" grep -qx Y \
  /sys/module/apparmor/parameters/enabled
check 1.5.1 "ASLR (randomize_va_space=2)" \
  sysctl_is kernel.randomize_va_space 2
check 1.5.2 "ptrace_scope=1" sysctl_is kernel.yama.ptrace_scope 1
check 1.5.3 "suid_dumpable=0" sysctl_is fs.suid_dumpable 0
check 1.5.5 "apport disabled" off apport.service
check 2.2.4 "telnet client absent" no_pkg telnet
check 3.2.1 "dccp disabled" mod_off dccp
check 3.2.2 "tipc disabled" mod_off tipc
check 3.2.3 "rds disabled" mod_off rds
check 3.2.4 "sctp disabled" mod_off sctp
check 3.3.1 "ip_forward=0" sysctl_is net.ipv4.ip_forward 0
check 3.3.2 "send_redirects=0" \
  sysctl_is net.ipv4.conf.all.send_redirects 0
check 3.3.5 "accept_redirects=0" \
  sysctl_is net.ipv4.conf.all.accept_redirects 0
check 3.3.6 "secure_redirects=0" \
  sysctl_is net.ipv4.conf.all.secure_redirects 0
check 3.3.7 "rp_filter=1" sysctl_is net.ipv4.conf.all.rp_filter 1
check 3.3.8 "accept_source_route=0" \
  sysctl_is net.ipv4.conf.all.accept_source_route 0
check 3.3.9 "log_martians=1" \
  sysctl_is net.ipv4.conf.all.log_martians 1
check 3.3.10 "tcp_syncookies=1" sysctl_is net.ipv4.tcp_syncookies 1
check 4.2.1 "ufw installed" pkg ufw
check 4.2.3 "ufw active" on ufw.service
check 5.1.4 "sshd AllowGroups/AllowUsers set" \
  grep -qiE '^allow(groups|users) ' <<<"$SSHD"
check 5.1.11 "sshd IgnoreRhosts yes" sshd_is ignorerhosts yes
check 5.1.12 "sshd no weak KEX" eval '! weak_kex'
check 5.1.13 "sshd LoginGraceTime <= 60" sshd_le logingracetime 60
check 5.1.14 "sshd LogLevel INFO or VERBOSE" \
  grep -qiE '^loglevel (info|verbose)$' <<<"$SSHD"
check 5.1.16 "sshd MaxAuthTries <= 4" sshd_le maxauthtries 4
check 5.1.19 "sshd PermitEmptyPasswords no" \
  sshd_is permitemptypasswords no
check 5.1.20 "sshd PermitRootLogin no" sshd_is permitrootlogin no
check 5.1.21 "sshd PermitUserEnvironment no" \
  sshd_is permituserenvironment no
check 5.2.2 "sudo use_pty" sudo_has use_pty
check 5.2.3 "sudo logfile" sudo_has logfile
check 6.1.2.3 "journald Compress=yes" jconf Compress yes
check 6.1.2.4 "journald Storage=persistent" jconf Storage persistent
check 6.2.1.1 "auditd installed" pkg auditd
check 6.2.1.2 "auditd enabled" on auditd.service
check 6.3.1 "AIDE installed" pkg aide
check 6.3.2 "AIDE timer enabled" on dailyaidecheck.timer
printf 'CIS-mapped checks: %s pass, %s fail (%s)\n' "$pass" "$failn" \
  "$res"
