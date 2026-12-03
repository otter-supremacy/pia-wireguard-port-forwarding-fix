# v0.1.0 — PIA 3.8.0 WireGuard port forwarding retry patch

Unofficial, source-only patch for the Windows PIA 3.8.0 port-forwarding failure path.

- Retry token-fetch transport errors without requesting a tunnel reconnect.
- Preserve a valid signed lease after binding transport failures.
- Back off retries up to 60 seconds.
- Keep authentication and invalid token-fetch responses terminal.

The native QtTest run recorded 10 passes and no failures, including initialization and cleanup. Regression coverage includes token timeout, authentication failure, and lease preservation. A local x64 service build completed; long-term production recovery has not been established.

Download the standalone patch or source bundle. Read README.md and BUILDING.md before use. There is no prebuilt executable or installer in this release. PIA server outages, unsupported regions, and authentication failures can still prevent port forwarding.

Search terms: Private Internet Access, PIA VPN 3.8.0, WireGuard, Windows port forwarding failed, failed to fetch port, getSignature, bindPort, ApiNetworkError.
