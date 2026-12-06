# Hardening Linux Servers: Companion Labs

Patch Faster and Lock Down RHEL 10 and Ubuntu 26.04 LTS Against AI-Accelerated Exploits. Working scripts and configurations for *Hardening Linux Servers* by Radu Chiriac.

Book hub, release updates, and errata: [https://the-whiz.dev/hls](https://the-whiz.dev/hls)

Get the book: [Amazon (Kindle & paperback)](https://www.amazon.com/dp/B0HV2D5F4Y)

Lab errata & release alerts: [buttondown.com/the-whiz](https://buttondown.com/the-whiz)

Cited CVEs, vendor advisories, directives, and primary sources (clickable link directory for paperback and eBook readers): [REFERENCES.md](REFERENCES.md)

## Quick start

Clone the repository and check out the release tag matching your edition (`v1.0` once published):

```bash
git clone https://github.com/the-whiz84/hardening-linux-servers-labs.git
cd hardening-linux-servers-labs
git checkout v1.0
```

## Pinned software versions

### Operating systems

| Component | Pinned version | Official docs URL |
| :-- | :-- | :-- |
| Red Hat Enterprise Linux | 10.3 (kernel `6.12.0-264.22.1.el10_3` on `rhel-labs` for the book's captures; final reboot pass validated on `6.12.0-264.24.1.el10_3`, `RHSA-2026:109164`, 2026-12-05) | https://access.redhat.com/support/policy/updates/errata ; https://access.redhat.com/kb/red-hat-enterprise-linux-release-dates |
| RHEL access for readers | Red Hat Developer Subscription for Individuals: no cost, 16 physical or virtual systems, full updates and errata, self-support. For individuals only, not corporate use | https://developers.redhat.com/articles/faqs-no-cost-red-hat-enterprise-linux |
| Ubuntu Server | 26.04.1 LTS "Resolute Raccoon" (kernel `7.0.0-44-generic` / `linux 7.0.0-44.44`) | https://ubuntu.com/about/release-cycle ; https://documentation.ubuntu.com/release-notes/26.04/ |
| AlmaLinux / Rocky Linux | 10.3 rebuilds, named once as expected to work but untested | https://almalinux.org ; https://rockylinux.org |

### Packages by chapter

| Component (chapter) | RHEL 10.3 | Ubuntu 26.04 |
| :-- | :-- | :-- |
| dnf / dnf-automatic (Ch 2–3) | `4.20.0-28.el10` | — |
| yum-utils / needs-restarting (Ch 3) | `yum-utils 4.7.0-12.el10` (`/usr/bin/needs-restarting`); `dnf-plugins-core 4.7.0-12.el10` (`dnf needs-restarting`) | — |
| unattended-upgrades (Ch 3) | — | `2.12ubuntu9` |
| needrestart (Ch 3) | — | `needrestart 3.11-1ubuntu2.26.04.1` (not installed by default) |
| Ubuntu Pro client (Ch 2) | — | `ubuntu-pro-client 38ubuntu0~26.04` (preinstalled; transitional `ubuntu-advantage-tools` is absent) |
| kpatch (Ch 3, 10) | `0.9.10-20.el10` (+ `kpatch-patch` per kernel) | Canonical Livepatch (snap client, supports Ubuntu 26.04 `7.0` x86_64/arm64 kernels) |
| sudo (Ch 4) | `1.9.17-10.p2.el10_3.13` (1.9.17p2) | default `sudo` is **sudo-rs** `0.2.13-0ubuntu1.2` (`/usr/lib/cargo/bin/sudo` + `visudo-rs`, alternatives auto mode); `sudo 1.9.17p2-1ubuntu3.2` stays installed as `sudo.ws` / `visudo.ws` / `sudoreplay.ws` |
| PAM (Ch 4) | `pam 1.6.1-11.el10`, `authselect 1.5.3-1.el10`, `libpwquality 1.4.5-13.el10` | `libpam-modules 1.7.0-5ubuntu3.2`, `libpam-pwquality 1.4.5-5build1` |
| OpenSSH (Ch 5) | `openssh-server 9.9p1-34.el10_3` | `openssh 1:10.2p1-2ubuntu3.8` |
| crypto-policies (Ch 5) | `20260811-1.git4dcd294.el10` | — |
| firewalld / nftables (Ch 6) | `firewalld 2.4.3-4.el10_2`, `nftables 1.1.5-6.el10_2` | `ufw 0.36.2-9build1`, `nftables 1.1.6-1` |
| Brute-force throttling (Ch 6.4) | `fail2ban` **not in RHEL repos** (EPEL only) | `fail2ban 1.1.0-9` (universe); `crowdsec 1.4.6-10.1` in universe is years behind upstream |
| SELinux (Ch 7–8) | `selinux-policy 42.1.27-2.el10_3.2`, `policycoreutils 3.11-1.el10`, `policycoreutils-python-utils 3.11-1.el10` (`semanage`, `audit2why`), `setools-console 4.7.1-1.1.el10_3` (`sesearch`), `setroubleshoot-server 3.3.37-2.el10` | — |
| AppArmor (Ch 7–8) | — | `apparmor 5.0.2-0ubuntu1~26.04.1`; `apparmor-utils 5.0.2-0ubuntu1~26.04.1` (not installed by default) |
| PHP / php-fpm (Ch 8) | `php 8.3.37-1.el10_3` (default stream); `php8.4 8.4.28-1.el10_3` | `php8.5-fpm 8.5.4-0ubuntu1.6` (`universe`; keep `libapache2-mod-php8.5` uninstalled) |
| Apache httpd (Ch 8) | `httpd 2.4.63-13.el10_2.8` | `apache2 2.4.66-2ubuntu2.9` |
| fapolicyd (Ch 8) | `2.0.1-1.el10` | (`1.3.6-1` in `universe`; not used in labs) |
| systemd (Ch 9) | `257-33.el10` | `259.9-0ubuntu0.1` |
| Kernel & procps (Ch 10) | `6.12.0-264.22.1.el10_3` (captures); `6.12.0-264.24.1.el10_3` (final reboot pass 2026-12-05: relabel, cold boot, `kernel-status`, `sysctl-verify`, `boot-check`; `initcall_blacklist` carried to the new BLS entry) | `7.0.0-44-generic` (`linux 7.0.0-44.44`), `procps 2:4.0.4-9ubuntu1` |
| audit (Ch 11) | `audit 4.2.1-3.el10` | `auditd 1:4.1.2-1ubuntu0.1` (not installed by default) |
| AIDE (Ch 11) | `0.19.2-7.el10` | `aide 0.19.2-3` + `aide-common 0.19.2-3` (not installed by default) |
| rsyslog (Ch 11) | `rsyslog 8.2604.0-5.el10_3.4`, `rsyslog-openssl 8.2604.0-5.el10_3.4`, `openssl 3.5.9-1.el10_3` (the CLI is not in a minimal install) | `8.2512.0-1ubuntu4.4`; `rsyslog-openssl 8.2512.0-1ubuntu4.4` (4.3 tested 2026-12-04; 4.4 forwarding re-tested 2026-12-05) (not installed by default) |
| Podman / crun (Ch 14) | `podman 6.1.4-1.el10_3`, `crun 1.30.1-2.el10_2`, `container-selinux 2.250.0-1.el10`, `netavark 2.1.0-1.el10`, `passt 0^20260728.gf8df3f1-1.el10` (installed on `rhel-labs` 2026-12-02; rootless, cgroups v2, subuid `524288:65536` preassigned) | `podman 5.7.0+ds2-3build1` (universe) |
| Image scanner (Ch 14.2) | Trivy `v0.77.0` (2026-12-01) | Trivy `v0.77.0` (2026-12-01) |
| cosign (Ch 14.2) | upstream `v3.1.6` (`2026-11-25`, `cosign-linux-amd64` SHA-256 `318a99ade4156a0c4113aa983b46c0a0830fa7896a096c63121ee47b610a94c6`; no `cosign` RPM in RHEL 10) | `cosign 2.6.2-1` (`universe`, verified `OK` against `trivy_0.77.0_checksums.txt.sigstore.json`) |
| Script dependencies (Ch 2, 10, 13) | `jq 1.7.1-13.el10_3`, `curl 8.12.1-9.el10_3`, `mokutil 0.7.2-7.el10_3` (preinstalled; `bzip2 1.0.8-25.el10` not installed on minimal and not needed on RHEL) | `jq 1.8.1-4ubuntu2.1`, `curl 8.18.0-1ubuntu2.8`, `bzip2 1.0.8-6ubuntu0.1`, `mokutil 0.7.2-2`, `python3 3.14.4` (all preinstalled) |
| Core utilities (all labs) | GNU coreutils | **Rust coreutils** `rust-coreutils 0.10.0-1ubuntu2~26.04.1` via `coreutils-from-uutils` (`ls --version` prints `uutils coreutils`); GNU kept for `cp`, `df`, `mv`, `rm`, `true` |
| OpenSCAP / SSG (Ch 12) | `openscap-scanner 1.4.6-1.el10_3`, `scap-security-guide 0.1.82-2.el10_2` | `openscap-scanner 1.4.3+dfsg-1ubuntu1`, `ssg-debderived 0.1.79-1` (universe) |
| Ansible (Ch 13.3 fleet note, not a lab) | `ansible-core 1:2.16.19-2.el10`, `rhel-system-roles 2.4.2-0.1.el10` (AppStream, not installed) | `ansible-core 2.20.1-1`, `ansible 13.1.0+dfsg-1ubuntu1` (universe, not installed) |
| glibc / OpenSSL (context) | `glibc 2.39-147.el10_3`, `openssl 3.5.9-1.el10_3` | `glibc 2.43-2ubuntu2.7`, `openssl 3.5.5-1ubuntu3.7` |

### Book 1 stack baseline (Ubuntu host A)

| Component | Book 1 launch pin | Book 2 updated pin | Package or immutable `@sha256` digest |
| :-- | :-- | :-- | :-- |
| Docker Engine | `29.10.1` | `29.10.1` | `docker-ce 5:29.10.1-1~ubuntu.26.04~resolute` (`containerd.io 2.4.2-4~ubuntu.26.04~resolute`) |
| Docker Compose plugin | `v5.8.0` | `v5.8.1` | `docker-compose-plugin 5.8.1-1~ubuntu.26.04~resolute` |
| Tailscale | `v1.104.7` | `v1.104.7` | `tailscale 1.104.7` |
| Restic | `v0.20.0` | `v0.20.0` | `restic 0.20.0` (`go1.27.4`) |
| SQLite CLI | `3.46.1-9ubuntu0.4` | `3.46.1-9ubuntu0.5` | `sqlite3 3.46.1-9ubuntu0.5` (`resolute-security`) |
| Traefik | `traefik:v3.7.19` | `traefik:v3.8.0` | `sha256:00c9734983e74ae35a1fc18eaee9e9da13f3dde95c4e45b3b8c3b60e0dbd2d17` |
| Traefik whoami | `traefik/whoami:v1.11` | `traefik/whoami:v1.12.0` | `sha256:c4717a8d1f0134a7444e24f881160e033991f23027c6c5a9a3f8fd22e70d1d44` |
| PostgreSQL | `postgres:18.7-alpine` | `postgres:18.7-alpine` | `sha256:0115267ab5a509022df9319c77be365cef335adb71556c75f60f5360ee247e71` |
| Valkey | `valkey/valkey:9.2.0-alpine` | `valkey/valkey:9.2.1-alpine` | `sha256:3ad5a213cb1bc2fd4a113c89b6248a88655a6bf1dda69519d04e03cd3e3d2742` |
| Miniflux | `miniflux/miniflux:2.3.5` | `miniflux/miniflux:2.3.6` | `sha256:80e9be0525e4aa9f73af94eeead7aa95bbbde719539ca0622ff9c344c6c7e4bf` |
| Vaultwarden | `vaultwarden/server:1.37.5` | `vaultwarden/server:1.37.5` | `sha256:4fe17f415f90087377d37c755e0ea3cf189dcc6794e49cdd2a9adbb4937d9e1f` |
| Uptime Kuma | `louislam/uptime-kuma:2.5.1-rootless` | `louislam/uptime-kuma:2.5.13-rootless` | `sha256:26b0f4875aba3fb320be37e797bf1f510c79354bf14e722d15146cb7fdf4de50` |
| Dozzle | `amir20/dozzle:v11.5.0` | `amir20/dozzle:v11.6.0` | `sha256:1c9b6b9f6b020482ad79059733b78105dd4e66e349fe451e00e140e20462fc8c` |

## Chapter lab directories

| Lab | Lesson | Files | Expected result |
| :-- | :-- | :-- | :-- |
| lib | all | `lib/os.sh` | Guards behave per the contract on both OSes and in CI |
| 01-preflight | 1.3 | `check-env.sh`, `versions.sh` | OS, version, kernel, RHEL subscription status, SELinux/AppArmor mode, Book 1 stack yes/no; `versions.sh` prints every `version-register.md` package |
| 02-intel | 2.2–2.3 | `kev-pull.sh`, `kev-pull.service`, `kev-pull.timer`, `advisory-check-rhel.sh`, `advisory-check-ubuntu.sh`, `kev-match.sh` | Daily KEV copy refreshed by timer; pending Critical/Important advisories listed (`dnf updateinfo` on RHEL; `pro security-status --format json` pocket summary + Canonical USN OVAL on Ubuntu); unpatched host CVEs intersected with KEV `cveID`s |
| 03-patch | 3.2–3.4 | `patch-run-rhel.sh`, `patch-run-ubuntu.sh`, `prepost-check.sh`, `livepatch-status-rhel.sh`, `livepatch-status-ubuntu.sh`, `automatic.conf`, `50unattended-upgrades`, `book1-image-update.sh` | Staged patch run with before/after versions and reboot detection (`needs-restarting -r` on RHEL; installs `needrestart` for `needrestart -b` + `/var/run/reboot-required` on Ubuntu); livepatch state; `dnf history undo` rollback; `50unattended-upgrades` verified `-security`-only; Book 1 `restic-backup.service` + Compose digest refresh run cleanly inside the monthly host reboot window |
| 04-accounts | 4.1–4.3 | `account-audit.sh`, `ops-sudoers`, `io-logging-rhel`, `sudo-audit.sh`, `faillock.conf`, `authselect-rhel.sh`, `pam-faillock-ubuntu`, `pam-faillock-notify-ubuntu`, `pam-ubuntu.sh` | Account table with password-field state; `visudo -cf ops-sudoers` clean on both `visudo.ws` (RHEL) and `visudo-rs` (Ubuntu), plus `io-logging-rhel` session replay on RHEL; faillock + pwquality configured cleanly via `authselect` (RHEL) and custom `/usr/share/pam-configs/` profiles + `pam-auth-update` (Ubuntu) |
| 05-ssh | 5.1–5.4 | `00-hardening.conf`, `verify-sshd.sh`, `ca-setup.sh`, `sign-user.sh`, `sign-host.sh`, `20-crypto-ubuntu.conf`, `crypto-check.sh`, `book1-ssh-tailnet.sh`, `book1-policy.hujson` | Drop-ins installed `0600 root:root` (CIS `file_permissions_sshd_drop_in_config`); `sshd -T` shows no password auth (`00-hardening.conf` beats `01-permitrootlogin.conf` and `50-cloud-init.conf`) and reconciles `sshusers` with Book 1's `99-ops-ssh.conf` without lockout; cert login works and expired cert fails; KEX list matches policy; Book 1 SSH moves from UFW-only filtering to socket-level `<TAILSCALE_IP>:22` (`sshd_config.d/20-book1-tailnet.conf` + `sshd-socket-generator` + built-in `FreeBind=yes`, with zero boot ordering cycles) and User CA principal checks; `sign-user.sh` gives each cert a unique serial so a KRL entry (`ssh-keygen -k`, later `-k -u`) revokes one cert; `book1-policy.hujson` is Book 1's `grants` policy plus a `tag:server` → `tag:server:22` deny test |
| 06-network | 6.1–6.4 | `listen-audit.sh`, `firewalld-setup-rhel.sh`, `ufw-setup-ubuntu.sh`, `nft-inspect.sh`, `nftables.conf` (fresh Ubuntu option), `scan-patterns.sh`, `firewalld-ratelimit-rhel.sh`, `nft-ratelimit.conf` (fresh Ubuntu option), `jail.local` (optional fail2ban), `book1-ports-check.sh`, `book1-ratelimit.yaml` | Every listener mapped to a unit; default-deny verified; ruleset annotated; `PerSourcePenalties` active and scan sources dropped by the firewalld rich rule (replacing plain `ssh`), `ufw limit`, or nftables meter; Book 1 ports still bound correctly; Miniflux switched to `public-chain@file` with login `inFlightReq` + `rateLimit` returning 429 over the limit; `ufw-setup-ubuntu.sh` keeps Book 1 hosts on `22/tcp on tailscale0` only; `nft-ratelimit.conf` meters IPv4 and IPv6; `jail.local` matches `sshd-session` journal lines and bans through UFW (`firewallcmd-rich-rules` on RHEL) |
| 07-mac | 7.1–7.3 | `selinux-check-rhel.sh`, `selinux-fix-demo-rhel.sh`, `apparmor-check-ubuntu.sh`, `usr.local.bin.demo` | SELinux enforcing; denial diagnosed with `audit2why` and fixed without permissive mode; AppArmor profile in enforce mode |
| 08-web | 8.1–8.4 | `php-inventory.sh`, `httpd-confine-rhel.sh`, `apache2-confine-ubuntu.sh`, `usr.sbin.php-fpm8.5`, `www-app.conf`, `apache-limits.conf`, `zz-php-mitigations.conf`, `fapolicyd-rhel.sh`, `book1-traefik-entrypoints.sh`, `book1-traefik-security.yaml`, `book1-headers-check.sh` | Every PHP on the host found and compared with PHP2Shell fixed builds (`mod_php` absent on both); webroot writes and outbound connects denied and logged under SELinux `httpd_t` (RHEL) and AppArmor `usr.sbin.php-fpm8.5` (Ubuntu); oversized requests rejected (`<If>` `Content-Length` rule returns 413 for PHP-FPM too, since `LimitRequestBody` skips proxied requests; Ubuntu installs it as `zz-hls-limits.conf` so `ServerTokens Prod` beats `security.conf`) and `zz-php-mitigations.conf` `php_admin_value[session.upload_progress.enabled]=0` active after full php-fpm restart; fapolicyd blocks an untrusted binary; Book 1's static `traefik.yaml` updated with `aliasHeadersStrategy: reject` on all four entrypoints and `dynamic/book1-traefik-security.yaml` adds `buffering.maxRequestBodyBytes`, `Permissions-Policy`, and explicit TLS 1.2 cipher suites |
| 09-systemd | 9.1–9.3 | `exposure-report.sh`, `httpd-sandbox.conf`, `php-fpm-sandbox.conf`, `book1-restic-sandbox.conf`, `book1-backup-verify.sh` | Exposure scores drop; services healthy after restart and cold boot (`CAP_CHOWN` for Ubuntu `apachectl`, `CAP_KILL` so RHEL `httpd` stops in ~1 s, not 90 s); Book 1 `restic-backup.service` (and `restic-check.service` when present) sandboxed with `/var/run/docker.sock` (`AF_UNIX`), `ReadWritePaths=/srv/backups/staging -/srv/data/vaultwarden -/srv/backups/repo` (preserving SQLite WAL `-shm` writes and local Restic repos), `CacheDirectory=restic`, and `AF_INET`/`AF_INET6`, with backup and test restore verified |
| 10-kernel | 10.1–10.3 | `kernel-status.sh`, `90-hardening.conf`, `sysctl-verify.sh`, `blacklist-hardening.conf`, `boot-check.sh` | Running vs installed kernel and livepatch state; sysctl drop-in values match across `sysctl --system`, `systemd-sysctl`, and reboot once `apport.service` is disabled on Ubuntu (it rewrites `fs.suid_dumpable=2` at boot) (`/etc/sysctl.d/`, since `systemd-sysctl` on Ubuntu 26.04 ignores `/etc/sysctl.conf`); `esp4`, `esp6`, and `ebtables` (plus `algif_aead` on Ubuntu) disabled via paired `blacklist` + `install <module> /bin/false` lines, while RHEL 10's built-in `algif_aead` (`=y`) uses `initcall_blacklist=algif_aead_init` per `RHSB-2026-002`; AF_ALG `aead` bind probe refused on both after reboot; Secure Boot and lockdown state reported |
| 11-audit | 11.1–11.3 | `50-hardening.rules`, `audit-verify.sh`, `aide-verify.sh`, `aide-rebaseline.sh`, `99_aide_hls_exclusions`, `journald-retention.conf`, `forward-logs.sh` | Rules loaded via `augenrules --load` with keys; same-mode `chmod` test event (logs on both; GNU `touch -c` calls only `utimensat` and does not log on RHEL) and `root-cmd` records found by `ausearch --input-logs -k`; AIDE (`aide --init` + distro `aide-check.timer` on RHEL; `aideinit -y -f` + `aide.wrapper --check` + distro `dailyaidecheck.timer` on Ubuntu) detects a planted change without duplicate timers, with container layers and `/snap` excluded on Ubuntu and sudo I/O logs on RHEL; journal persistent on both; logs arrive over mutual TLS (`rsyslog-openssl`, keys under `/etc/rsyslog.d/keys/`) at the paired lab VM (Ubuntu sender → RHEL receiver), and a client without a certificate is refused |
| 12-compliance | 12.1–12.3 | `scan-rhel.sh`, `scan-ubuntu.sh`, `remediate-triage.sh`, `remediate-apply.sh`, `remediate-rollback.sh`, `exceptions.md` | CIS server profile HTML report on RHEL; Ubuntu 26.04 report combining `oscap oval eval` against Canonical's `com.ubuntu.resolute.usn.oval.xml.bz2` feed with a CIS-mapped host-control check (explaining why `ssg-debderived 0.1.79` stops at 24.04 and `usg` offers CIS profiles only up to 24.04); re-scan after reviewed fixes (`remediate-triage.sh`, `remediate-apply.sh` splits result-based fixes per rule, backs up `/etc`, gates on `sshd -t`; RHEL CIS L1 78.5% → 84.3%); USN hits tagged `[esm]` when the fix ships only in Ubuntu Pro |
| 13-incident | 13.1–13.3 | `triage.sh`, `post-patch-check.sh` | One-page triage per host (affected via `dnf updateinfo` / USN OVAL, exposure via process maps + listening sockets with cgroup-based container detection, Chapter 2 KEV, FIRST EPSS, decision line: `EMERGENCY` = KEV + exposed, patch within 3 days; `EXPEDITE` = KEV only, or exposed with EPSS >= 0.10); post-patch verification (kernel, replaced files, re-triage) and compromise check (audit keys, journal logins, setuid/authorized_keys/unit changes, optional AIDE) with a report template |
| 14-containers | 14.1–14.3 | `podman-rootless-rhel.sh`, `trivy-install.sh`, `image-scan.sh`, `book1-image-audit.sh`, `book1-daemon.json`, `book1-compose-hardening.yaml`, `book1-stack-check.sh` | Rootless Podman with SELinux labels; Trivy checksum and Sigstore bundle verified with `cosign` before install; image scan report; Book 1 Alpine images show no sshd or password-capable accounts; `book1-daemon.json` preserves Book 1 log rotation and `live-restore` while adding daemon-wide `"no-new-privileges": true`; Compose overrides add `cap_drop: [ALL]`, targeted `cap_add`, `pids_limit`, and `read_only: true` + `tmpfs` on `db`/`valkey`, and `book1-stack-check.sh` verifies Docker 29.10.1's default seccomp returns `EPERM` on `AF_ALG` (AppArmor `EACCES` behind it); on RHEL, `trivy-install.sh` adds the binaries to a fapolicyd trust file |

## License

Companion scripts, configuration files, and templates in this repository are licensed under the MIT License; see [LICENSE](LICENSE). Book prose and diagrams remain Copyright 2026 Radu Chiriac, all rights reserved.
