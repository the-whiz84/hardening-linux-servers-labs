# References: CVEs, Vendor Advisories, and Primary Sources

Clickable link directory for *Hardening Linux Servers* by Radu Chiriac (*Practical Systems Field Guides*, Book 2). Paperback readers can use this page to open every CVE vendor advisory, official directive, feed, and primary research report cited across Chapters 1 through 14.

---

## Critical CVEs cited in the book

| CVE | Nickname / topic | Chapters / Lessons | CVSS & CISA KEV | Primary vendor and upstream links |
| :-- | :-- | :-- | :-- | :-- |
| `CVE-2026-109618`, `CVE-2026-109619` | PHP2Shell (PHP engine memory corruption / RCE) | 1.2, 2.1, 8.1, 8.3 | `CVSS v4.0 9.2` upstream (`v3.1 9.8` / `8.1` NVD); KEV 2026-10-26 (due 2026-10-29) | [PHP release](https://www.php.net/archive/2026.php#2026-10-20-1) · [GHSA-6wmf-4rv5-p3rp](https://github.com/php/php-src/security/advisories/GHSA-6wmf-4rv5-p3rp) · [NVD 109618](https://nvd.nist.gov/vuln/detail/CVE-2026-109618) · [NVD 109619](https://nvd.nist.gov/vuln/detail/CVE-2026-109619) · [Red Hat 109618](https://access.redhat.com/security/cve/CVE-2026-109618) · [Red Hat 109619](https://access.redhat.com/security/cve/CVE-2026-109619) · [RHSB-2026-013](https://access.redhat.com/security/vulnerabilities/RHSB-2026-013) · [Ubuntu 109618](https://ubuntu.com/security/CVE-2026-109618) · [Ubuntu 109619](https://ubuntu.com/security/CVE-2026-109619) · [USN-8948-1](https://ubuntu.com/security/notices/USN-8948-1) · [Unit 42 PAN-OS chain](https://unit42.paloaltonetworks.com/cve-2026-109618-cve-2026-109619/) |
| `CVE-2026-123158` | \*sshole (OpenSSH musl password-auth bypass) | 1.1, 2.1, 4.1, 5.1, 14.2 | Red Hat `CVSS v3.1 9.8` / Ubuntu `8.1` (both Not affected); KEV 2026-11-09 | [OpenSSH 10.6p2 release notes](https://www.openssh.org/txt/release-10.6p2) · [Red Hat](https://access.redhat.com/security/cve/CVE-2026-123158) · [Ubuntu](https://ubuntu.com/security/CVE-2026-123158) · [Orca Security analysis](https://orca.security/resources/research/sshole-openssh-authentication-bypass-gives-attackers-root-on-alpine-linux/) |
| `CVE-2026-46300` | Fragnesia (Linux kernel XFRM ESP-in-TCP LPE, Dirty Frag follow-on) | 1.2, 8.1, 10.1, 10.3 | `CVSS v3.1 7.8`; KEV 2026-10-28 (chained with PHP2Shell) | [Red Hat](https://access.redhat.com/security/cve/CVE-2026-46300) · [RHSA-2026:19569](https://access.redhat.com/errata/RHSA-2026:19569) · [Ubuntu](https://ubuntu.com/security/CVE-2026-46300) · [Unit 42 chain](https://unit42.paloaltonetworks.com/cve-2026-109618-cve-2026-109619/) |
| `CVE-2026-43284`, `CVE-2026-43500` | Dirty Frag (Linux kernel ESP and RxRPC page-cache LPEs, disclosed 2026-05-07) | 8.1, 10.1 | Red Hat `CVSS v3.1 7.8` (kernel.org CNA `8.8` for 43284) | [Red Hat 43284](https://access.redhat.com/security/cve/CVE-2026-43284) · [Red Hat 43500](https://access.redhat.com/security/cve/CVE-2026-43500) · [Ubuntu 43284](https://ubuntu.com/security/CVE-2026-43284) · [Ubuntu 43500](https://ubuntu.com/security/CVE-2026-43500) · [Ubuntu Dirty Frag post](https://ubuntu.com/blog/dirty-frag-linux-vulnerability-fixes-available) |
| `CVE-2026-92709`, `CVE-2026-93404` | `rsyslog` `RHSA-2026:106286` (`dynaFile` path traversal & ClickHouse SQL escaping) | 2.3 | Red Hat Important (`CVSS v3.1 8.1`); not on KEV | [Red Hat 92709](https://access.redhat.com/security/cve/CVE-2026-92709) · [Red Hat 93404](https://access.redhat.com/security/cve/CVE-2026-93404) |
| `CVE-2026-53362` | IPv6 frag escape (kernel LPE, kpatch livepatch example) | 3.3 | `CVSS v3.1 7.8`; KEV 2026-08-27 | [Red Hat](https://access.redhat.com/security/cve/CVE-2026-53362) · [Ubuntu](https://ubuntu.com/security/CVE-2026-53362) |
| `CVE-2026-46333` | Linux kernel `__ptrace_may_access()` LPE (`yama.ptrace_scope` case) | 10.2 | Red Hat Important (`CVSS v3.1 7.8`); non-KEV exception | [Qualys advisory](https://blog.qualys.com/vulnerabilities-threat-research/2026/05/20/cve-2026-46333-local-root-privilege-escalation-and-credential-disclosure-in-the-linux-kernel-ptrace-path) · [Red Hat](https://access.redhat.com/security/cve/CVE-2026-46333) · [RHSA-2026:19569](https://access.redhat.com/errata/RHSA-2026:19569) · [Ubuntu](https://ubuntu.com/security/CVE-2026-46333) |
| `CVE-2026-31431` | Copy Fail (`algif_aead` / `AF_ALG` page-cache write LPE) | 10.3, 14.3, 13.1 | `CVSS v3.1 7.8`; KEV 2026-05-01 | [Red Hat](https://access.redhat.com/security/cve/CVE-2026-31431) · [RHSB-2026-002](https://access.redhat.com/security/vulnerabilities/RHSB-2026-002) · [Ubuntu](https://ubuntu.com/security/CVE-2026-31431) · [Ubuntu Copy Fail post](https://ubuntu.com/blog/copy-fail-vulnerability-fixes-available) |
| `CVE-2026-35385` | OpenSSH `scp` legacy-protocol privilege escalation (triage exposure demo) | 13.1, 13.3 | `CVSS v3.1 7.5`; not on KEV | [Red Hat](https://access.redhat.com/security/cve/CVE-2026-35385) · [Ubuntu](https://ubuntu.com/security/CVE-2026-35385) · [USN-8222-1](https://ubuntu.com/security/notices/USN-8222-1) |
| `CVE-2026-33634` | Trivy supply-chain compromise (`v0.69.4`–`0.69.6` & GitHub Actions tags) | 14.2 | KEV 2026-03-26 (due 2026-04-09) | [GHSA-69fq-xp46-6x23](https://github.com/advisories/GHSA-69fq-xp46-6x23) · [Aqua Security report](https://www.aquasec.com/blog/trivy-supply-chain-attack-what-you-need-to-know/) |
| `CVE-2026-25832` | Mbed TLS (non-KEV / ESM triage contrast example) | 13.1 | Ubuntu Medium (`USN-9281-1`, ESM Apps); not on KEV | [NVD](https://nvd.nist.gov/vuln/detail/CVE-2026-25832) · [USN-9281-1](https://ubuntu.com/security/notices/USN-9281-1) |

---

## Official directives, registries, and primary reports (Chapters 1–2)

- **National Vulnerability Database (NVD):** [https://nvd.nist.gov/](https://nvd.nist.gov/)
- **CVE Program (CVE Numbering Authorities):** [https://www.cve.org/](https://www.cve.org/)
- **ENISA European Vulnerability Database (EUVD, NIS2):** [https://euvd.enisa.europa.eu/](https://euvd.enisa.europa.eu/)
- **CISA Known Exploited Vulnerabilities (KEV) Catalog:** [Catalog page](https://www.cisa.gov/known-exploited-vulnerabilities-catalog) · [JSON feed](https://www.cisa.gov/sites/default/files/feeds/known_exploited_vulnerabilities.json)
- **CISA Binding Operational Directive 26-04 (2026-06-10):** [BOD 26-04](https://www.cisa.gov/news-events/directives/bod-26-04-prioritizing-security-updates-based-risk) · [Implementation guidance](https://www.cisa.gov/news-events/directives/bod-26-04-implementation-guidance-prioritizing-security-updates-based-risk)
- **FIRST Mid-Year Vulnerability Forecast (2026-06-15):** [https://www.first.org/newsroom/releases/20260615](https://www.first.org/newsroom/releases/20260615)
- **NIST NVD Operations Update (2026-04-15):** [https://www.nist.gov/news-events/news/2026/04/nist-updates-nvd-operations-address-record-cve-growth](https://www.nist.gov/news-events/news/2026/04/nist-updates-nvd-operations-address-record-cve-growth)
- **Google Threat Intelligence (2026):** [Vulnerability Discovery and Exploitation Trends in the AI Era](https://cloud.google.com/blog/topics/threat-intelligence/vulnerability-discovery-and-exploitation-trends-in-the-ai-era)
- **UK NCSC (May 2025):** [Impact of AI on the Cyber Threat: Now to 2027](https://www.ncsc.gov.uk/report/impact-ai-cyber-threat-now-2027)
- **Anthropic (2026-04-07):** [Project Glasswing](https://www.anthropic.com/glasswing)
- **OpenSSH 10.6p2 Release Notes (2026-11-05):** [https://www.openssh.org/txt/release-10.6p2](https://www.openssh.org/txt/release-10.6p2)
- **FIRST CVSS v4.0 Specification:** [https://www.first.org/cvss/v4.0/specification-document](https://www.first.org/cvss/v4.0/specification-document)
- **FIRST EPSS:** [https://www.first.org/epss/](https://www.first.org/epss/)

---

## Post-quantum cryptography (Chapters 1 and 5)

- **Executive Order 14412, Securing the Nation Against Advanced Cryptographic Attacks (2026-06-22):** [https://www.whitehouse.gov/presidential-actions/2026/06/securing-the-nation-against-advanced-cryptographic-attacks/](https://www.whitehouse.gov/presidential-actions/2026/06/securing-the-nation-against-advanced-cryptographic-attacks/)
- **NIST FIPS 203, Module-Lattice-Based Key-Encapsulation Mechanism Standard (ML-KEM, 2024-08-13):** [https://csrc.nist.gov/pubs/fips/203/final](https://csrc.nist.gov/pubs/fips/203/final)
- **NIST Post-Quantum Cryptography project:** [https://csrc.nist.gov/projects/post-quantum-cryptography](https://csrc.nist.gov/projects/post-quantum-cryptography)
- **ONCD, NSA, and CISA joint statement on recent advances in cryptographic and cybersecurity capabilities (2026-12-02):** [https://www.cisa.gov/news-events/news/joint-statement-recent-advances-cryptographic-and-cybersecurity-capabilities](https://www.cisa.gov/news-events/news/joint-statement-recent-advances-cryptographic-and-cybersecurity-capabilities)
- **Amazon, Anthropic, Apple, Cloudflare, Google, Microsoft, OpenAI, and Oracle joint statement on the transition to post-quantum cryptography (2026-12-02):** [https://www.anthropic.com/news/joint-statement-post-quantum-cryptography](https://www.anthropic.com/news/joint-statement-post-quantum-cryptography)

---

## Vendor security feeds and platform references

- **Red Hat Developer Subscription for Individuals FAQ:** [https://developers.redhat.com/articles/faqs-no-cost-red-hat-enterprise-linux](https://developers.redhat.com/articles/faqs-no-cost-red-hat-enterprise-linux)
- **Red Hat Security Data (CSAF Advisories & VEX for RHEL 10):** [Security Data index](https://access.redhat.com/security/data) · [CSAF v2 advisories](https://security.access.redhat.com/data/csaf/v2/advisories/) · [CSAF v2 VEX](https://security.access.redhat.com/data/csaf/v2/vex/)
- **Ubuntu Security Priority Scale:** [https://ubuntu.com/security/cves/about](https://ubuntu.com/security/cves/about)
- **Ubuntu Security Notices (USN):** [`ubuntu-security-announce` mailing list](https://lists.ubuntu.com/mailman/listinfo/ubuntu-security-announce) · [USN RSS feed](https://ubuntu.com/security/notices/rss.xml) · [Ubuntu 26.04 (Resolute) USN OVAL feed](https://security-metadata.canonical.com/oval/com.ubuntu.resolute.usn.oval.xml.bz2)
- **Ubuntu 26.04 `sudo-rs` Reference (Lesson 4.2):** [https://ubuntu.com/server/docs/reference/other-tools/sudo-rs/](https://ubuntu.com/server/docs/reference/other-tools/sudo-rs/)
- **Traefik v3 EntryPoints Reference (Lesson 8.4):** [https://doc.traefik.io/traefik/routing/entrypoints/](https://doc.traefik.io/traefik/routing/entrypoints/)
- **ComplianceAsCode SCAP Security Guide `v0.1.83` (Lesson 12.2):** [https://github.com/ComplianceAsCode/content/releases/tag/v0.1.83](https://github.com/ComplianceAsCode/content/releases/tag/v0.1.83)
- **CIS Ubuntu Linux Benchmark (Lesson 12.2):** [https://www.cisecurity.org/benchmark/ubuntu_linux/](https://www.cisecurity.org/benchmark/ubuntu_linux/)
- **OpenSSH `ssh-keygen(1)` Key Revocation Lists (Lesson 5.3):** [https://man.openbsd.org/ssh-keygen#KEY_REVOCATION_LISTS](https://man.openbsd.org/ssh-keygen#KEY_REVOCATION_LISTS)
- **Tailscale policy file `tests` (Lesson 5.4):** [https://tailscale.com/docs/reference/syntax/policy-file](https://tailscale.com/docs/reference/syntax/policy-file)
- **firewalld rich language, `limit` and rule chains (Lesson 6.4):** [https://firewalld.org/documentation/man-pages/firewalld.richlanguage.html](https://firewalld.org/documentation/man-pages/firewalld.richlanguage.html)
- **fail2ban `1.1.0` `sshd` filter vs. current `master` (`sshd-session`, Lesson 6.4):** [1.1.0](https://github.com/fail2ban/fail2ban/blob/1.1.0/config/filter.d/sshd.conf) · [master](https://github.com/fail2ban/fail2ban/blob/master/config/filter.d/sshd.conf)
- **Apache httpd `2.4.66`, `LimitRequestBody` skipped for proxied requests (Lesson 8.3):** [`modules/http/http_filters.c`](https://github.com/apache/httpd/blob/2.4.66/modules/http/http_filters.c) · [`<If>`](https://httpd.apache.org/docs/2.4/mod/core.html#if) · [`Redirect`](https://httpd.apache.org/docs/2.4/mod/mod_alias.html#redirect)
