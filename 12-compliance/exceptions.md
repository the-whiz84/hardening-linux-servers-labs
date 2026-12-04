# Compliance exceptions register

Log every failed rule you decide not to fix this window. Keep this
file next to the scan results and review it at each monthly window.

Decision is one of:

- **Exception:** the rule conflicts with how this host must work.
- **Compensating:** another control meets the intent; name it.
- **Next window:** the fix is approved for a later patch window.

## Entry template

```text
Rule:      <rule-id from fails.txt>
Host:      <hostname>
Decision:  Exception | Compensating | Next window
Reason:    <one sentence>
Owner:     <name>
Review by: <YYYY-MM-DD>
```

## Example: rhel-labs, CIS Level 1 Server, 2026-12-02

The first scan after Chapters 3-11 and 14 failed 90 rules. Reviewed fixes
for 39 rules were applied, which moved the score from 78.5% to 84.3%.
The entries below cover the other 51. Owner: ops. Review by:
2027-01-06.

Exceptions:

- `package_httpd_removed`: the host serves the Chapter 8 app.
- `sysctl_net_ipv4_conf_default_rp_filter`: loose mode (2) was
  chosen in Lesson 10.2 for multi-homed routing.
- `ensure_journald_and_rsyslog_not_active_together` and
  `journald_disable_forward_to_syslog`: Lesson 11.3 keeps the
  journal locally and uses rsyslog for TLS forwarding.
- `no_files_or_dirs_ungroupowned`: rootless Podman layers in
  `~/.local/share/containers` use subordinate GIDs (Lesson 14.1).
  Never `chgrp` them. Hosts without rootless Podman pass this rule.
- `partition_for_tmp`: needs a new disk layout; revisit at the
  next reinstall.
- `ensure_root_password_configured`: root is locked by design;
  admins use sudo (Chapter 4).

Compensating controls:

- `package_systemd-journal-remote_installed`: logs leave the host
  over rsyslog mutual TLS (Lesson 11.3).
- `aide_periodic_cron_checking`: `aide-check.timer` runs AIDE
  daily (Lesson 11.2); the rule looks only for a cron job.

Next window:

- `grub2_password`: needs console access to test.
- `sshd_set_idle_timeout`, `sshd_set_keepalive`,
  `sshd_set_max_sessions`, `sshd_set_maxstartups`,
  `sshd_enable_warning_banner_net`: can drop long admin sessions;
  announce first.
- `accounts_password_pam_*` (10 rules),
  `accounts_maximum_age_login_defs`,
  `accounts_password_set_max_life_existing`,
  `account_disable_post_pw_expiration`,
  `accounts_password_last_change_is_in_past`: password aging can
  expire the sudo password; set dates with `chage` first.
- `use_pam_wheel_group_for_su`, `ensure_pam_wheel_group_empty`:
  confirm nobody relies on `su`.
- `mount_option_dev_shm_nodev`, `_noexec`, `_nosuid`: need a
  remount and an app test.
- `firewalld_loopback_traffic_trusted`: check local services.
- Low-risk batch: banners (2), umask (3), `accounts_tmout`,
  cron and at allow files (3), `rsyslog_filecreatemode`,
  `sudo_custom_logfile`, `service_bluetooth_disabled`,
  `disable_users_coredumps`, `aide_check_audit_tools`,
  `configure_custom_crypto_policy_cis`,
  `file_permission_user_init_files`.
