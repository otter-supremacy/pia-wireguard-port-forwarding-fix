# Windows patch installer

The v0.3.0 installer includes both the forwarding retry and statistics-timeout fixes. It replaces only the native PIA service executable. It requires **PIA 3.8.0+08539, Windows x64**, installed in the default Program Files directory, with the exact supported vendor DLLs. Other versions and architectures are refused.

The executable and patched service are **unsigned community builds**. They are not released or signed by Private Internet Access. Windows may show an unknown-publisher warning. Do not disable antivirus or system-wide security policies to install them.

## Install

1. Download [pia-wireguard-port-forwarding-fix-v0.3.0-windows-x64-setup.exe](https://github.com/otter-supremacy/pia-wireguard-port-forwarding-fix/releases/download/v0.3.0/pia-wireguard-port-forwarding-fix-v0.3.0-windows-x64-setup.exe) and SHA256SUMS.txt from the same release.
2. Compare the executable's SHA-256 with the checksum file:

   ```powershell
   Get-FileHash .\pia-wireguard-port-forwarding-fix-v0.3.0-windows-x64-setup.exe -Algorithm SHA256
   ```

3. Run the executable, read its description, type `y`, and approve the administrator prompt if you choose to install.
4. Wait for completion. The PIA service restarts, briefly interrupting VPN connectivity. Check the protocol, connection, and forwarded port in PIA afterward.

The installer checks the version, original service hash/signature, packaged service hash, registered service path, and supported dependency hashes. It retains the original service under `%ProgramFiles%\PIA WireGuard Port Retry\backup`. It attempts automatic rollback if replacement or service startup fails.

A service being Running does not establish that port forwarding works. The patch retries transient forwarding transport errors; it cannot guarantee a port or repair all forwarding failures.

The installer leaves login information, account.json, forwarding cache, VPN settings, vendor DLLs, and drivers alone. It does not install a watchdog or reconnect task.

## Restore

1. Run the same installer from a terminal with `--restore`:

   ```powershell
   .\pia-wireguard-port-forwarding-fix-v0.3.0-windows-x64-setup.exe --restore
   ```

2. Approve the administrator prompt. The installer validates and restores its original service backup, then restarts PIA.
3. If the PIA version has changed, the backup is missing, or recovery fails, reinstall PIA using an official installer.

A PIA update can replace the patched service. The restore operation refuses to overwrite an unrecognized or newer service. Keep the installer and original backup while using this patch.

## Verification and limits

- Native port-forwarding suite: 10 passes, 0 failures, including initialization and cleanup.
- Installer transaction tests: 13 passes, 0 failures under Windows PowerShell 5.1. They use real temporary files and mock the service, administrator, and signature functions.
- Embedded package verification and read-only compatibility checks passed locally against the installed PIA files.
- The new packaged installer has not been run through a live installation/restore cycle on a separate machine. Long-term production recovery has not been established.

Use `--verify-package` to verify and list the embedded payload without changing the system. `--install` starts installation without the console confirmation; administrator approval still applies.

## Source and build

The same release provides `pia-wireguard-port-forwarding-fix-v0.3.0-corresponding-source.zip`: the complete upstream source snapshot with all local build changes overlaid, plus installer sources and build instructions. No PDB files or private build logs are distributed.

The source snapshot retains upstream Git LFS pointer files for dependencies/assets. The included build instructions explain how to obtain the version-pinned upstream dependencies. The service build uses the existing, matching installed vendor libraries; those DLLs and the WireGuard drivers are not redistributed in the installer.

See [installer source](installer/), [test results](evidence/installer-test-results-v0.3.0.txt), and [source build instructions](installer/SOURCE-BUILD.md).

Upgrading from the recognized v0.2.0 service is supported when the original vendor backup is present. Restore returns that original vendor service. See [reconnection verification](RECONNECTION-FIX.md) for the local native deployment results and remaining limits.
