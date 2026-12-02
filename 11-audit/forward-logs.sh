#!/usr/bin/env bash
set -euo pipefail

# Forward syslog over mutual TLS (rsyslog ossl driver, port 6514).
#   receiver <server-name> <client-name> <client-source-cidr>
#   sender   <receiver-addr> <server-name> <bundle.tar>
# For one VM, run both roles with 127.0.0.1 as source and address.

# shellcheck source=../lib/os.sh
. "$(dirname "$0")/../lib/os.sh"
require_os any

usage() {
  printf 'Usage: %s --dry-run|--apply receiver %s\n' "$0" \
    '<server-name> <client-name> <client-cidr>'
  printf '       %s --dry-run|--apply sender %s\n' "$0" \
    '<receiver-addr> <server-name> <bundle.tar>'
  exit 1
}

APPLY=0
ARGS=()
for arg in "$@"; do
  case "$arg" in
    --apply) APPLY=1 ;;
    --dry-run) ;;
    *) ARGS+=("$arg") ;;
  esac
done
if [ "${#ARGS[@]}" -eq 0 ] && [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] receiver: CA, certs, imtcp 6514, firewall\n'
  printf '[DRY-RUN] sender: install bundle, omfwd over TLS, test\n'
  exit 0
fi
[ "${#ARGS[@]}" -eq 4 ] || usage
if [ "$DRY_RUN" -eq 0 ] && [ "$APPLY" -eq 0 ]; then
  fail "Pass --dry-run to preview or --apply to make changes."
fi
require_root

ROLE="${ARGS[0]}"
KEYS=/etc/rsyslog.d/keys
# Ubuntu's rsyslogd drops privileges to the syslog user.
GRP=root
[ "$HLS_OS" = "ubuntu" ] && GRP=syslog

install_driver() {
  if [ "$HLS_OS" = "rhel" ]; then
    # Minimal installs ship libssl but not the openssl command.
    run dnf install -y -q rsyslog-openssl openssl
  else
    run env DEBIAN_FRONTEND=noninteractive \
      apt-get install -y -q rsyslog-openssl
  fi
  run install -d -m 0750 -o root -g "$GRP" "$KEYS"
}

# new_cert <name> <cn> <eku>: key + cert signed by the local CA
new_cert() {
  run openssl req -new -newkey ec \
    -pkeyopt ec_paramgen_curve:P-256 -nodes \
    -keyout "$KEYS/$1-key.pem" -out "$KEYS/$1.csr" \
    -subj "/CN=$2" -addext "subjectAltName=DNS:$2" \
    -addext "extendedKeyUsage=$3"
  run openssl x509 -req -in "$KEYS/$1.csr" -days 825 \
    -CA "$KEYS/ca.pem" -CAkey "$KEYS/ca-key.pem" \
    -CAcreateserial -copy_extensions copy -out "$KEYS/$1.pem"
  run rm -f "$KEYS/$1.csr"
}

fix_perms() {
  run chown root:"$GRP" "$KEYS"/*.pem
  run chmod 0640 "$KEYS"/*.pem
  if [ -e "$KEYS/ca-key.pem" ]; then
    run chown root:root "$KEYS/ca-key.pem"
    run chmod 0600 "$KEYS/ca-key.pem"
  fi
}

reload_rsyslog() {
  run rsyslogd -N1
  run systemctl restart rsyslog
}

receiver() {
  local name="$1" client="$2" cidr="$3"
  local conf=/etc/rsyslog.d/60-hls-receiver.conf
  install_driver
  if [ ! -s "$KEYS/ca.pem" ]; then
    run openssl req -x509 -newkey ec \
      -pkeyopt ec_paramgen_curve:P-256 -nodes -days 825 \
      -keyout "$KEYS/ca-key.pem" -out "$KEYS/ca.pem" \
      -subj "/CN=hls-log-ca"
  fi
  new_cert server "$name" serverAuth
  new_cert "$client" "$client" clientAuth
  fix_perms
  run tar -C "$KEYS" -cf "/root/hls-${client}-tls.tar" \
    ca.pem "${client}.pem" "${client}-key.pem"
  run chmod 0600 "/root/hls-${client}-tls.tar"

  backup_file "$conf"
  if [ "$DRY_RUN" -eq 1 ]; then
    printf '[DRY-RUN] write %s (imtcp 6514, x509/certvalid)\n' "$conf"
  else
    cat > "$conf" <<CONF
# Written by forward-logs.sh: TLS syslog receiver on 6514/tcp
module(load="imtcp")
input(type="imtcp" port="6514" ruleset="hls-remote"
  StreamDriver.Name="ossl" StreamDriver.Mode="1"
  StreamDriver.AuthMode="x509/certvalid"
  StreamDriver.CAFile="$KEYS/ca.pem"
  StreamDriver.CertFile="$KEYS/server.pem"
  StreamDriver.KeyFile="$KEYS/server-key.pem")
template(name="hls-remote-file" type="string"
  string="/var/log/remote/%FROMHOST-IP%.log")
ruleset(name="hls-remote") {
  action(type="omfile" dynaFile="hls-remote-file")
  stop
}
CONF
  fi
  run install -d -m 0750 -o root -g "$GRP" /var/log/remote

  case "$cidr" in
    127.*) ;;
    *)
      if [ "$HLS_OS" = "rhel" ]; then
        run firewall-cmd --permanent --add-rich-rule="rule \
family=ipv4 source address=$cidr port port=6514 protocol=tcp accept"
        run firewall-cmd --reload
      else
        run ufw allow from "$cidr" to any port 6514 proto tcp \
          comment "TLS syslog from paired host"
      fi
      ;;
  esac
  reload_rsyslog
  if [ "$DRY_RUN" -eq 0 ]; then
    ss -tlnH 'sport = :6514' | grep -q . \
      || fail "rsyslog is not listening on 6514/tcp."
    ok "Receiver listening on 6514/tcp."
    printf 'Copy /root/hls-%s-tls.tar to the sender.\n' "$client"
  fi
}

sender() {
  local addr="$1" name="$2" bundle="$3"
  local conf=/etc/rsyslog.d/60-hls-forward.conf
  [ "$DRY_RUN" -eq 1 ] || [ -r "$bundle" ] \
    || fail "Bundle not found: ${bundle}"
  install_driver
  run tar -C "$KEYS" -xf "$bundle"
  if [ "$DRY_RUN" -eq 0 ]; then
    cert="$(tar -tf "$bundle" | grep -v -e '^ca.pem$' -e -key.pem)"
    run cp -f "$KEYS/$cert" "$KEYS/client.pem"
    run cp -f "$KEYS/${cert%.pem}-key.pem" "$KEYS/client-key.pem"
  fi
  fix_perms

  backup_file "$conf"
  if [ "$DRY_RUN" -eq 1 ]; then
    printf '[DRY-RUN] write %s (omfwd %s:6514, x509/name %s)\n' \
      "$conf" "$addr" "$name"
  else
    cat > "$conf" <<CONF
# Written by forward-logs.sh: forward everything over TLS
action(type="omfwd" target="$addr" port="6514" protocol="tcp"
  StreamDriver="ossl" StreamDriverMode="1"
  StreamDriverAuthMode="x509/name"
  StreamDriverPermittedPeers="$name"
  StreamDriver.CAFile="$KEYS/ca.pem"
  StreamDriver.CertFile="$KEYS/client.pem"
  StreamDriver.KeyFile="$KEYS/client-key.pem"
  queue.type="LinkedList" queue.filename="hls-fwd"
  queue.saveOnShutdown="on" action.resumeRetryCount="-1")
CONF
  fi
  reload_rsyslog
  if [ "$DRY_RUN" -eq 0 ]; then
    tag="hls-tls-test-$(date +%s)"
    logger -t hls-forward "$tag"
    ok "Sent test event '${tag}'. On the receiver run:"
    printf '  sudo grep %s /var/log/remote/*.log\n' "$tag"
  fi
}

case "$ROLE" in
  receiver) receiver "${ARGS[1]}" "${ARGS[2]}" "${ARGS[3]}" ;;
  sender) sender "${ARGS[1]}" "${ARGS[2]}" "${ARGS[3]}" ;;
  *) usage ;;
esac
