# v0.3.0 — WireGuard reconnection fix for statistics timeouts

Adds a native fix for the recovery path observed when Steam account switching or ChatGPT/Codex startup coincided with PIA reconnections.

The logs showed TaskTimedOut while fetching WireGuard device statistics, immediately followed by Connected -> Exiting. The original code gave the read one second and treated one failure as fatal.

On Windows, v0.3.0 allows three seconds and tolerates the first two consecutive statistics timeouts while Connected. A third timeout still triggers recovery; a successful read resets the counter. Other errors and first-handshake checks retain their handling. The original port-forwarding retry fix is also included.

[Read the diagnosis, patch behavior, and verification limits](https://github.com/otter-supremacy/pia-wireguard-port-forwarding-fix/blob/main/RECONNECTION-FIX.md).

## Downloads

- Windows x64 setup executable for the exact supported PIA 3.8.0+08539 installation.
- Separate statistics patch and combined native patch.
- Corresponding source snapshot, including all service build changes and installer source.
- SHA256SUMS.txt.

The installer accepts the recognized v0.2.0 service when its original vendor backup is present. Unknown builds are refused. --restore returns the original vendor service. Keep the original backup.

## Validation

The native service built and was deployed locally. The user repeated the trigger test and reported that the connection stayed up. Six observations stayed Connected with an unchanged forwarded port; traffic counters increased. The post-start log window contained no statistics failures or disconnect transitions.

The installer transaction suite passed 13 cases, including upgrade and restore; service, administrator, and signature checks are mocked. Embedded package verification passed.

These are short-term results on one machine. The packaged installer has not completed a separate live install/restore cycle, and there is no automated native test of the new third-timeout threshold. The underlying reason the statistics command stalled is still unknown.

This is an unsigned community prerelease. Installation restarts PIA and briefly interrupts the VPN. Read [INSTALLING.md](https://github.com/otter-supremacy/pia-wireguard-port-forwarding-fix/blob/main/INSTALLING.md) before use. An official PIA update can replace the patch.

Search terms: Private Internet Access, PIA 3.8.0, WireGuard reconnecting, Steam account switch VPN disconnect, ChatGPT Codex VPN reconnect, Failed to fetch device stats, TaskTimedOut, port forwarding failed.
