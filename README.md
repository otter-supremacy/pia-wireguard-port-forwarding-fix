# PIA WireGuard port forwarding retry patch

Community source patch for **Private Internet Access (PIA) 3.8.0** on Windows. It addresses a port-forwarding failure path where a transient network error fetching a port token leaves the request in `Failed` instead of retrying.

If you are searching for **PIA port forwarding failed**, **WireGuard failed to fetch port**, **PIA 3.8.0 port forwarding not working**, or a port stuck at **Failed**, this patch may address your failure path. It does not resolve every cause of those symptoms.

## Root cause and how it is fixed

PIA 3.8.0 already retries its forwarding API requests for a bounded time. If a fresh getSignature request still ends with an error, the original code emits Failed; the forwarding controller does not schedule another cycle from that state. A temporary network problem can therefore leave port allocation failed while the VPN remains connected.

A second path calls retryNewToken after a bindPort error, clearing the saved forwarding payload/signature. If that error happens immediately after obtaining a new token, the original code can stop with Failed rather than recover.

This patch changes ApiNetworkError handling to emit Retry. For binding transport errors it also preserves the saved token. The forwarding controller waits 10, 20, 40, then up to 60 seconds between subsequent cycles, checks whether the token remains reusable, and tries again without requesting a tunnel reconnect. It publishes the port after a successful bind. Existing authentication, token-validity, and server-rejection checks remain in place.

These changes repair the recovery path. They do not establish the initial network-error cause, that Codex caused the issue, or that 3.8.0 introduced it. Persistent server, certificate, authentication, or region-support problems can still prevent forwarding.

See the [full root-cause analysis, before/after table, and source references](ROOT-CAUSE.md).

## WireGuard reconnection fix in v0.3.0

Also addresses the statistics-timeout recovery path observed during Steam account switching and ChatGPT/Codex startup. Windows gets a three-second statistics-read deadline; while Connected, the first two consecutive timeouts are tolerated and the third still triggers recovery. [Diagnosis, patch, and verification](RECONNECTION-FIX.md).

## What changes

- Token-fetch `ApiNetworkError` transitions to `Retry`.
- `bindPort` transport failures retain the valid signed forwarding payload and signature for the next attempt.
- Retry delays increase to 10, 20, 40, then at most 60 seconds. Success or disconnect resets the delay.
- Authentication and invalid token-fetch responses remain terminal errors.
- The change does not request a VPN reconnection, switch to OpenVPN, or reinstall WireGuard drivers.

The change is in the shared native port-forwarding code. WireGuard on Windows motivated it; other protocols and operating systems have not been validated here.

## Download and use

**A Windows x64 patch installer is available in v0.3.0.** It requires the exact supported PIA 3.8.0+08539 files. See [installation and restore instructions](INSTALLING.md). It is an unsigned community build. The original v0.1.0 release remains source-only.

For the source patch:

1. Download this repository or a [release](https://github.com/otter-supremacy/pia-wireguard-port-forwarding-fix/releases).
2. Follow [BUILDING.md](BUILDING.md) to check out the exact upstream revision and apply the patch.
3. Build, test, and install your own matching build using the upstream build instructions.

An official PIA upgrade can replace a custom build. Do not apply this version-specific patch blindly to later PIA versions.

## Scope and verification

| Item | Evidence / limit |
| --- | --- |
| Base | PIA tag `3.8.0`, commit `13fc29e12f0374b61f18e396e7e44a39948aa27c` |
| Native tests | QtTest reports **10 passed, 0 failed**, including initialization and cleanup |
| Added regression cases | Token timeout requests retry; authentication remains terminal; binding transport failure retains the lease |
| Build | A local Windows x64 service build completed |
| Live behavior | Long-term recovery against production PIA servers has not been established |
| Distribution | Source patch, Windows x64 patch installer, and matching corresponding-source archive |

See [native test results](evidence/native-test-results.txt) and [build record](evidence/build-record.json). Unit tests simulate network failures; they do not prove server availability or permanent recovery.

This is an unofficial community patch. It cannot guarantee a port when the selected region does not support forwarding, authentication fails, or the forwarding service remains unavailable. It does not bypass certificate validation or change credentials.

## Diagnosing a matching failure

Relevant code and log terms include `PortForwardRequestModern`, `getSignature`, `bindPort`, `ApiNetworkError`, `QNetworkReply::OperationCanceledError`, and `Unable to obtain PF token`. An operation-cancelled error alone does not establish that this patch applies: inspect the surrounding port-forwarding request and error classification.

When filing an issue, include the PIA version, Windows version, protocol, region, and a short redacted error excerpt. Remove account details, tokens, forwarding payloads/signatures, and public IP addresses. Do not upload `account.json` or complete diagnostic archives.

## License and attribution

The patch modifies the PIA desktop client. Upstream authors retain their copyright; the patch and installer sources are distributed under GPL-3.0-or-later. See [LICENSE](LICENSE) for upstream licensing text and component notices. The v0.2.0 installer includes the modified PIA service executable; unchanged vendor DLLs and WireGuard drivers are not included.

## References

- [Upstream PIA desktop source at the exact base commit](https://github.com/pia-foss/desktop/tree/13fc29e12f0374b61f18e396e7e44a39948aa27c)
- [Upstream build instructions at that commit](https://github.com/pia-foss/desktop/blob/13fc29e12f0374b61f18e396e7e44a39948aa27c/README.md)
- [Native patch and regression tests](patches/pia-3.8.0-wireguard-port-forwarding-retry.patch)
