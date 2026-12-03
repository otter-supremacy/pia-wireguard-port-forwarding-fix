# v0.2.0 — Windows x64 patch installer

Adds a self-contained installer for the existing PIA 3.8.0 native port-forwarding retry patch.

- Requires PIA 3.8.0+08539 Windows x64 and the exact supported dependency hashes.
- Backs up the signed original service before replacement.
- Restarts PIA and attempts rollback if replacement or startup fails.
- Supports --restore and read-only --verify-package.
- Includes matching corresponding source, installer sources, and SHA-256 checksums.

Download **pia-wireguard-port-forwarding-fix-v0.2.0-windows-x64-setup.exe** and follow [INSTALLING.md](https://github.com/otter-supremacy/pia-wireguard-port-forwarding-fix/blob/main/INSTALLING.md).

The installer and patched service are unsigned community software. Installation briefly interrupts VPN connectivity. The installer does not modify account data, settings, DLLs, or drivers.

Validation: native suite 10 passes / 0 failures; installer transaction suite 12 passes / 0 failures with service, signature, and administrator checks mocked; embedded package verification and local read-only compatibility checks passed. The new installer has not been validated through a live install/restore cycle on a separate machine.

This patch retries transient token-fetch and bindPort transport errors, preserves valid leases, and backs off retries up to 60 seconds. Authentication failures, unsupported regions, or unavailable PIA forwarding servers can still prevent forwarding. Long-term production recovery is not established.

Search terms: Private Internet Access, PIA VPN 3.8.0, WireGuard, Windows port forwarding failed, failed to fetch port, getSignature, bindPort, ApiNetworkError.

## Root cause and how the patch solves it

The original PIA 3.8.0 forwarding request emits Failed when a fresh getSignature request ends in error after its bounded API retries. PortForwarder does not schedule a new forwarding cycle from Failed. Separately, bindPort errors call retryNewToken, which discards the saved lease and can terminate immediately after a fresh allocation. These paths allow a transient forwarding API problem to leave the port failed while the VPN remains connected.

The patch converts ApiNetworkError results into Retry, keeps the saved payload/signature after binding transport failures, and schedules another forwarding cycle after 10, 20, 40, then up to 60 seconds. The next cycle rechecks token validity and rebinds or reallocates normally. A successful bind publishes the port. No tunnel reconnect is requested.

This addresses recovery handling; it does not establish the original transport-error cause or guarantee forwarding during server, certificate, authentication, or region-support failures. The evidence does not establish that Codex caused the issue or that 3.8.0 introduced it.

Read the [full root-cause analysis and source references](https://github.com/otter-supremacy/pia-wireguard-port-forwarding-fix/blob/main/ROOT-CAUSE.md).
