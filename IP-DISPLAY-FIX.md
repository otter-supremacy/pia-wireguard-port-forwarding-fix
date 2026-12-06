# Optional public IPv4 display correction

## Issue and evidence

The dashboard reads Daemon.state.externalVpnIp. Daemon::loadVpnIp() obtained that value from PIA's api/client/status endpoint. Fresh local requests reproduced the mismatch: PIA's API and the original app agreed, while IPLocation, Amazon Check IP, icanhazip, and Cloudflare reported a different outbound address.

The mismatch persisted after a normal reconnect, with a new pair of addresses. The combined patch then displayed the address agreed on by IPLocation and both independent observers. Personal addresses and raw logs are not published.

This establishes a difference between API-reported and externally observed addresses. Server-side egress aliasing is consistent with it; PIA's internal mapping implementation was not established. The user's Chrome profile was not inspected; IPLocation was compared using a fresh local HTTPS request.

## How it works

The Windows-only addition in daemon/src/vpnipdisplay.h runs after PIA confirms a connection:

1. Require PIA's local SOCKS proxy and copy it into a dedicated request manager. The tunnel binding remains fixed if a disconnect changes the shared API transport.
2. Request https://checkip.amazonaws.com/ and https://icanhazip.com/ once each, with normal HTTPS verification, no PIA account authentication or cookies, and no redirects.
3. Limit each request to seven seconds and accept only a small, canonical public IPv4 response.
4. Update externalVpnIp only if both responses agree and differ from the stored ISP address. Otherwise retain PIA's API value.

This changes the dashboard and piactl get vpnip. It cannot mark a connection healthy: PIA's API still makes that decision. Port binding retains the tunnel's remote address and signed forwarding token. The Linux firewall's use of externalVpnIp is unaffected because the addition is Windows-only.

## Limits and privacy

Checks run once per successful connection lookup. Later egress changes during an uninterrupted session may leave the display stale. Unavailable or disagreeing services cause fallback to PIA's value, which may retain the original mismatch.

The outbound address may differ from an inbound port-forwarding endpoint. This patch does not change PIA's server mappings, provide a dedicated IP, force all destinations to see one address, or cover IPv6. Excluded applications or browser proxies may report another address.

The extra services see the VPN exit IP and request timing. Read [security and privacy tradeoffs](SECURITY-PRIVACY.md), or choose Port fix only to omit these requests.

## Verification and references

The [26-case native result](evidence/ip-display-test-results-v0.4.0.txt) covers malformed/private/ISP addresses, agreement/disagreement, TLS/HTTP failures, redirect refusal, absent VPN binding, timeout, and cancellation. Transport is simulated. The combined service was deployed locally; its visible dashboard matched fresh external observations while forwarding remained active.

See [the combined source patch](patches/pia-3.8.0-port-and-ip-fixes.patch), [build record](evidence/build-record-v0.4.0.json), and [downloads](README.md#choose-a-download).
