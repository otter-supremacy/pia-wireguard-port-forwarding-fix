# PIA WireGuard port recovery and optional IP display fix

Unofficial Windows x64 patches for **Private Internet Access 3.8.0+08539**. v0.4.0 provides two installers. Both replace the privileged PIA service with an **unsigned community build** and briefly interrupt the VPN during installation.

## Choose a download

| Option | Download | Included | Additional IP-check services |
| --- | --- | --- | --- |
| **Port fix only** | [Windows x64 installer](https://github.com/otter-supremacy/pia-wireguard-port-forwarding-fix/releases/download/v0.4.0/pia-wireguard-port-fix-v0.4.0-windows-x64-setup.exe) | Port-fetch/bind retries, WireGuard status-timeout correction, persistent failure reporting, reduced status logging | None added |
| **Port + IP fix** | [Windows x64 installer](https://github.com/otter-supremacy/pia-wireguard-port-forwarding-fix/releases/download/v0.4.0/pia-wireguard-port-and-ip-fix-v0.4.0-windows-x64-setup.exe) | Everything in Port fix only, plus public IPv4 display verification | Amazon Check IP and icanhazip, through the VPN |

Download [SHA256SUMS.txt](https://github.com/otter-supremacy/pia-wireguard-port-forwarding-fix/releases/download/v0.4.0/SHA256SUMS.txt), verify the installer hash, and follow [installation, switching, and restore instructions](INSTALLING.md). Both variants require the exact supported PIA version and dependency hashes. Later versions are refused.

The IP option changes the displayed outbound address. It does not provide a dedicated IP or alter PIA's server-side mappings. Choose Port fix only to omit the extra requests. Read the [security and privacy tradeoffs](SECURITY-PRIVACY.md).

## Issues addressed

### Port stuck at Failed after a temporary network error

PIA already retries individual API requests. Once a fresh getSignature request exhausts those retries, the original forwarding code reports Failed; its controller does not schedule another cycle. A bindPort transport error can also discard a reusable signed token and reach a terminal failure.

The patch routes ApiNetworkError into recovery, keeps reusable tokens through transport failures, and retries after 10, 20, 40, then at most 60 seconds. Success or disconnect resets the policy. Authentication and invalid token-fetch responses remain terminal; rejected tokens retain the existing refresh path. Forwarding retries do not request a tunnel reconnect. [Root-cause details](ROOT-CAUSE.md).

### Unnecessary WireGuard reconnects under load

v0.3.0 changed the outer statistics timeout but missed a separate two-second deadline inside WgServiceCliTask. That inner deadline returned WireguardNotResponding, bypassing the new TaskTimedOut tolerance.

v0.4.0 aligns both Windows deadlines at three seconds and classifies a helper deadline as TaskTimedOut before killing the process. While Connected, the first two consecutive timeouts are tolerated; the third still raises an error. A successful read resets the count. Crashes, missing executables, and malformed responses remain fatal. [Reconnection diagnosis and limits](RECONNECTION-FIX.md).

### VPN IP differs from IPLocation and other websites

The dashboard uses an address from PIA's status API. Fresh local checks found that API returning one address while IPLocation and independent services agreed on another.

The optional IP variant uses the observed address only when two HTTPS services agree on a valid public IPv4 address different from the stored ISP address. Requests stay bound to PIA's local VPN proxy, use normal certificate validation, and send no PIA account credentials or cookies. Failure or disagreement retains PIA's value. Connection-health and port-binding decisions remain separate. [IP-display implementation](IP-DISPLAY-FIX.md).

## Other v0.4.0 changes

- After five consecutive forwarding recovery cycles fail, the app reports Failed while background retries continue. Short failures remain Attempting.
- Raw WireGuard status JSON is replaced by its byte count in debug output.
- Installer replacement stages and checks the binary before an atomic file replacement. Both variants share the original-vendor backup.
- Installers preserve drivers, vendor DLLs, account data, split-tunnel rules, debug-logging preferences, and other VPN settings. The personal Dota 2 rule correction is not distributed.

## Verification and limits

| Check | Recorded result |
| --- | --- |
| Port-forwarding native suite | 10 passed, 0 failed |
| WireGuard recovery native suite | 12 passed, 0 failed |
| Optional IP-display native suite | 26 passed, 0 failed |
| Installer transaction suite | 15 passed, 0 failed; real temporary files, mocked service/admin/signature checks |
| Local service deployments | Both variants deployed locally; forwarding recovered; combined dashboard matched fresh external observations |

Native totals include initialization and cleanup. Network error fixtures are simulated. These results do not establish protection during unexpected tunnel loss, long-term reliability, or security equivalent to PIA's signed build. The packaged wrappers have not undergone a live installation/restore cycle on a second machine.

Server outages, unsupported forwarding regions, authentication failures, and certificate errors can still prevent forwarding. No claim is made that Codex caused the original errors. A PIA update may replace the custom service; the updater is not disabled.

## Source and references

- [v0.4.0 release and matching source archives](https://github.com/otter-supremacy/pia-wireguard-port-forwarding-fix/releases/tag/v0.4.0)
- [Build instructions and variant selection](BUILDING.md)
- [Version-pinned upstream source](https://github.com/pia-foss/desktop/tree/13fc29e12f0374b61f18e396e7e44a39948aa27c)
- [Native tests and build records](evidence/)
- [Release notes](RELEASE-NOTES-v0.4.0.md)

This project is not affiliated with Private Internet Access. Modified PIA source and installer sources are distributed under GPL-3.0-or-later; see [LICENSE](LICENSE). Source archives include the upstream snapshot with the selected changes applied. Upstream LFS dependencies remain pointers and must be retrieved as documented.

When reporting an issue, include the version, protocol, region, and a short redacted excerpt. Remove public IPs, account details, tokens, payloads, and signatures. Do not upload account.json or complete diagnostic archives.
