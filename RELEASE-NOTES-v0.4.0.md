# v0.4.0: choose Port fix only or Port + IP fix

Unofficial pre-release for **PIA 3.8.0+08539, Windows x64**. Installers and modified services are unsigned community software.

| Option | Installer |
| --- | --- |
| **Port fix only** | [Download installer](https://github.com/otter-supremacy/pia-wireguard-port-forwarding-fix/releases/download/v0.4.0/pia-wireguard-port-fix-v0.4.0-windows-x64-setup.exe) |
| **Port + IP fix** | [Download installer](https://github.com/otter-supremacy/pia-wireguard-port-forwarding-fix/releases/download/v0.4.0/pia-wireguard-port-and-ip-fix-v0.4.0-windows-x64-setup.exe) |

Both include forwarding transport retries with reusable signed tokens and bounded backoff, corrected inner/outer WireGuard timeout handling, visible persistent failure with continuing recovery, reduced status logging, and staged atomic installer replacement. A missed inner timeout in v0.3.0 could still trigger unnecessary reconnects; v0.4.0 corrects its classification and aligns both Windows deadlines.

The IP option addresses the dashboard using PIA's API address when independent websites see a different outbound IPv4 address. It uses two agreeing HTTPS observations through the VPN without PIA account credentials or cookies. Failed or disagreeing checks retain PIA's value. Connection-health and port-binding decisions remain separate. Amazon Check IP and icanhazip can observe the VPN IP and request timing. Port fix only omits those additional requests.

Install only one variant. Switching is supported when the installer has a verified original PIA backup. --restore returns that vendor service. Installation restarts PIA and briefly interrupts the VPN. Drivers, settings, account data, and vendor DLLs are not replaced.

Recorded passes: forwarding **10**, recovery **12**, optional IP display **26**, installer transactions **15**; no failures. Native counts include initialization/cleanup. Failures are simulated; live tunnel-failure leak protection and a packaged installation/restore cycle on a second machine remain unverified.

Each installer has a matching corresponding-source archive. Verify [SHA256SUMS.txt](https://github.com/otter-supremacy/pia-wireguard-port-forwarding-fix/releases/download/v0.4.0/SHA256SUMS.txt) before running a download.

- [Port fix only corresponding source](https://github.com/otter-supremacy/pia-wireguard-port-forwarding-fix/releases/download/v0.4.0/pia-wireguard-port-fix-v0.4.0-corresponding-source.zip)
- [Port + IP fix corresponding source](https://github.com/otter-supremacy/pia-wireguard-port-forwarding-fix/releases/download/v0.4.0/pia-wireguard-port-and-ip-fix-v0.4.0-corresponding-source.zip)

References: [installation and rollback](INSTALLING.md), [issue explanations](README.md#issues-addressed), [IP implementation](IP-DISPLAY-FIX.md), [security/privacy tradeoffs](SECURITY-PRIVACY.md), [test evidence](evidence/).
