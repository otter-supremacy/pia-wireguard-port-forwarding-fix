# v0.1.0 — PIA 3.8.0 WireGuard port forwarding retry patch

Unofficial, source-only patch for the Windows PIA 3.8.0 port-forwarding failure path.

- Retry token-fetch transport errors without requesting a tunnel reconnect.
- Preserve a valid signed lease after binding transport failures.
- Back off retries up to 60 seconds.
- Keep authentication and invalid token-fetch responses terminal.

The native QtTest run recorded 10 passes and no failures, including initialization and cleanup. Regression coverage includes token timeout, authentication failure, and lease preservation. A local x64 service build completed; long-term production recovery has not been established.

Download the standalone patch or source bundle. Read README.md and BUILDING.md before use. There is no prebuilt executable or installer in this release. PIA server outages, unsupported regions, and authentication failures can still prevent port forwarding.

Search terms: Private Internet Access, PIA VPN 3.8.0, WireGuard, Windows port forwarding failed, failed to fetch port, getSignature, bindPort, ApiNetworkError.

## Root cause and how the patch solves it

The original PIA 3.8.0 forwarding request emits Failed when a fresh getSignature request ends in error after its bounded API retries. PortForwarder does not schedule a new forwarding cycle from Failed. Separately, bindPort errors call retryNewToken, which discards the saved lease and can terminate immediately after a fresh allocation. These paths allow a transient forwarding API problem to leave the port failed while the VPN remains connected.

The patch converts ApiNetworkError results into Retry, keeps the saved payload/signature after binding transport failures, and schedules another forwarding cycle after 10, 20, 40, then up to 60 seconds. The next cycle rechecks token validity and rebinds or reallocates normally. A successful bind publishes the port. No tunnel reconnect is requested.

This addresses recovery handling; it does not establish the original transport-error cause or guarantee forwarding during server, certificate, authentication, or region-support failures. The evidence does not establish that Codex caused the issue or that 3.8.0 introduced it.

Read the [full root-cause analysis and source references](https://github.com/otter-supremacy/pia-wireguard-port-forwarding-fix/blob/main/ROOT-CAUSE.md).
