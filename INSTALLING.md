# Windows patch installation and rollback

Requires **PIA 3.8.0+08539, Windows x64**, in the default Program Files directory, with the exact supported vendor DLL hashes. Other versions and architectures are refused. Both installer and service are unsigned community builds. Do not disable antivirus or system-wide security protections to install them.

## Choose one variant

| Option | Installer |
| --- | --- |
| Port fix only | [pia-wireguard-port-fix-v0.4.0-windows-x64-setup.exe](https://github.com/otter-supremacy/pia-wireguard-port-forwarding-fix/releases/download/v0.4.0/pia-wireguard-port-fix-v0.4.0-windows-x64-setup.exe) |
| Port + IP fix | [pia-wireguard-port-and-ip-fix-v0.4.0-windows-x64-setup.exe](https://github.com/otter-supremacy/pia-wireguard-port-forwarding-fix/releases/download/v0.4.0/pia-wireguard-port-and-ip-fix-v0.4.0-windows-x64-setup.exe) |

Both include forwarding recovery and the corrected WireGuard status timeout. The second also contacts Amazon Check IP and icanhazip through the VPN to verify the displayed IPv4 address. Those services can observe the VPN IP and request timing. Read [security/privacy tradeoffs](SECURITY-PRIVACY.md).

## Install

1. Download the chosen installer and [SHA256SUMS.txt](https://github.com/otter-supremacy/pia-wireguard-port-forwarding-fix/releases/download/v0.4.0/SHA256SUMS.txt).
2. Run Get-FileHash on the downloaded executable with -Algorithm SHA256 and compare it with the matching checksum entry.
3. Run the installer, read its variant description, type y, and approve the Windows administrator prompt if you choose to install.
4. Wait for completion. The installer restarts PIA, briefly interrupting VPN connectivity. Check the connection, WireGuard protocol, and forwarded port. For the IP variant, refresh an external IP-check page after the display lookup finishes.

The installer verifies the supported version, service registration path, service hash, original vendor signature where applicable, dependency hashes, and packaged binary hash. It stages and validates the replacement before File.Replace, retains the original service under %ProgramFiles%\\PIA WireGuard Port Retry\\backup, and attempts rollback on replacement/startup failure.

The installer preserves account.json, credentials, forwarding cache, VPN settings, debug-logging preferences, vendor DLLs, drivers, and split-tunnel rules. It adds no watchdog or scheduled reconnect task. Removing raw status JSON from debug output is part of the service patch; turning debug logging off is a separate user preference.

## Switch variants or upgrade

1. Run the desired v0.4.0 installer.
2. Allow its checks and restart to complete.
3. Verify the connection and forwarding again.

Recognized v0.2.0/v0.3.0 builds and either v0.4.0 variant can be replaced when a verified original vendor backup exists. Switching to Port fix only removes the extra IP checks and restores the PIA API address display. It does not restore the unmodified vendor service.

An already-patched installation without that original backup is refused. Reinstall the exact supported official PIA build first rather than bypassing the check. Never edit manifests to force acceptance of different PIA versions.

## Restore the official service

1. Run the same installer from a terminal with --restore.
2. Approve the administrator prompt and wait for the original backup to be restored and PIA restarted.
3. Verify the connection. If the backup is missing, PIA has been updated, or recovery fails, use an official PIA installer.

Restore refuses an unrecognized/newer installed service. A PIA update can replace this patch; updates are not disabled.

## Verification and source

--verify-package verifies and lists the embedded payload without installation or elevation. --install skips the installer's console confirmation, while administrator approval still applies.

Both packaged payloads passed verification. The 15 installer transaction cases include staged-validation failure, rollback, and switching variants; temporary-file operations are real and service/admin/signature checks are mocked. Packaged live installation/restore on a second machine remains untested.

Each installer has a matching corresponding-source archive in the [release](https://github.com/otter-supremacy/pia-wireguard-port-forwarding-fix/releases/tag/v0.4.0). Source snapshots include upstream LFS pointer files, not vendor dependency binaries. See [source build instructions](installer/SOURCE-BUILD.md), [manifests](installer/variants/), and [test evidence](evidence/installer-test-results-v0.4.0.txt).
