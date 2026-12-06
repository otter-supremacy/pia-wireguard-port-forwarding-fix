# Security and privacy tradeoffs

Both variants replace a privileged PIA service with an unsigned community build. It is not signed or reviewed by PIA. A matching SHA-256 establishes that a download matches the published artifact; it does not establish safety. An official vendor-signed build provides stronger publisher provenance.

| Behavior | Port fix only | Port + IP fix |
| --- | --- | --- |
| Existing PIA API requests | Retained | Retained |
| Additional IP-check destinations | None | checkip.amazonaws.com and icanhazip.com |
| What extra services can observe | Not applicable | VPN exit address, request timing, ordinary connection metadata |
| PIA account credentials/cookies sent to extra services | Not applicable | None |
| WireGuard encryption or TLS verification weakened | No change in these patches | No change in these patches |
| Kill-switch or split-tunnel settings edited by installer | No | No |
| PIA signature on modified service | No | No |

The IP checks copy PIA's local SOCKS proxy, which is bound to the tunnel. Missing binding prevents the checks from starting. Each request has a seven-second deadline and bounded response buffer; redirects are refused. A closed local proxy causes failure without a direct-network fallback. Tests simulate binding, timeout, cancellation, TLS errors, and invalid responses; they are not a live kill-switch leak test.

The extra services can observe these requests even though they receive no PIA account identity. Their retention practices were not audited. Choose Port fix only to omit this privacy tradeoff.

Tolerating two slow status reads can delay recovery from an actually unresponsive helper. The third consecutive timeout still raises an error; a successful read resets the count. Other backend errors retain their failure path.

Forwarding retries reuse a still-valid signed token through transport errors. Authentication, certificate validation, expiry checks, and server-rejection handling remain in place. Persistent failure is visible after five failed recovery cycles. The patch does not add another forwarded port beyond forwarding already requested in PIA.

Raw status JSON is removed from debug output. Installers do not change the debug-logging preference or delete historical logs. The local remediation turned logging off through piactl; that personal setting is not imposed on other users.

Protection during unexpected tunnel loss, service crashes, working dual-stack IPv6, sleep/resume, boot, and network switching remains unestablished. Targeted regression results do not establish equivalence to an independently audited official release.

The personal Dota 2 bypass correction is not included. Existing bypass rules intentionally allow selected traffic outside the VPN and can expose the ISP address to those destinations. Both installers preserve those rules.

References: [source patches](patches/), [test evidence](evidence/), [IP-display design](IP-DISPLAY-FIX.md), and [recovery design](RECONNECTION-FIX.md).
