# Root cause and how the retry patch works

The confirmed defect is in PIA 3.8.0's native port-forwarding recovery logic: a failed network request can exhaust its API retries and leave forwarding in a terminal Failed state while the VPN remains connected. A separate binding-error path discards the saved forwarding token. The patch changes how those errors are recovered from.

This explains the application behavior addressed by the patch. The available evidence does not establish what caused the original network request to fail, that Codex caused it, or that version 3.8.0 introduced the behavior. Establishing a version regression would require comparison with earlier versions.

## Normal forwarding lifecycle

1. Once connected to a forwarding-capable region, PIA's PortForwarder starts a PortForwardRequestModern.
2. If the account has a reusable forwarding payload and signature, PIA tries to bind that lease. Otherwise it requests them using getSignature on the connected server's HTTPS forwarding API, port 19999.
3. The server supplies a signed payload containing the port and expiry information. PIA saves the payload/signature and sends bindPort to activate it on that server.
4. A successful bind publishes the port to the client. PIA periodically rebinds it every 15 minutes to keep the forwarding active.

The saved forwarding token is distinct from the account authentication token. PIA's existing reuse check requires both saved fields, a parseable payload, and at least seven days of remaining validity. The patch retains that check. [1]

## Failure path A: fresh port allocation becomes terminal

The original constructor sends getSignature through ApiClient::getTimedRetry. That helper already makes bounded retries, configured with a three-second fast-request period and a ten-second overall attempt budget; this patch does not change those settings. [2]

The network task can abort a reply when an attempt times out. Network failures are surfaced through Error::ApiNetworkError. A QNetworkReply::OperationCanceledError in a log needs surrounding context: the code also aborts replies for other reasons, including rejected redirects. That error name alone does not prove a timeout or a WireGuard driver failure. [3]

After the API retry sequence ends, the original port-forwarding constructor handles any token-fetch error by emitting State::Failed. PortForwarder forwards that as the client-visible Failed state. That failure branch does not start its forwarding retry timer. A later successful VPN handshake does not itself restart this failed port request. [1, 4]

The result is a recovery gap: a short-lived forwarding API problem can outlast the problem itself in the client state. A connected VPN and failed port allocation can therefore coexist.

## Failure path B: binding errors discard the lease

In the original bindWithToken callback, an API error calls retryNewToken. That helper clears portForwardPayload and portForwardSignature before deciding whether another request is allowed. [1]

- For an existing saved token, the normal path can request another token after clearing it.
- Immediately after fetching a new token, _canRetry is false. A bind error can clear that new token and emit Failed.
- A network interruption does not establish that the server rejected the signed token, yet the original error path discards it.

This can turn a temporary binding problem into another token allocation request, or a terminal forwarding failure.

## How the patch changes recovery

| Situation | Original behavior | Patched behavior |
| --- | --- | --- |
| getSignature ends with ApiNetworkError | Emit Failed; no forwarding retry timer starts | Emit Retry; PortForwarder schedules another forwarding cycle |
| bindPort ends with ApiNetworkError | Call retryNewToken, clearing the saved payload/signature | Emit Retry without clearing those fields |
| Forwarding reports Retry | Use the existing fixed five-second delay | Wait 10, 20, 40, then 60 seconds on successive retries; cap subsequent waits at 60 seconds |
| Forwarding succeeds or the connection leaves the supported connected state | Existing state handling | Reset the retry delay to its five-second base |
| Token-fetch authentication or malformed-response error | Existing terminal error handling | Retain that handling |
| Server rejects a bind or a saved token fails the reuse checks | Existing rejection/reallocation handling | Retain that handling |

On Retry, the client sees Attempting rather than a terminal Failed state. The next forwarding request checks the saved token again. A still-reusable token is rebound; otherwise the normal allocation path obtains another. A successful bind publishes the confirmed port. [5]

The retry waits are between forwarding cycles. HTTP request durations and the existing internal API retries add to elapsed time, so recovery is not guaranteed within 60 seconds and this is not a limit of one HTTP request per minute.

The code schedules another port-forwarding request without issuing a VPN disconnect/connect command. It does not require a WireGuard driver reinstall. Preserving a reusable token avoids discarding it solely because of a transport error; it does not guarantee that the assigned port will never change.

## What remains unresolved

- The underlying cause of an initial timeout or failed request is not established by these source changes.
- ApiNetworkError is a broad classification. Persistent TLS/certificate failures may also be retried; retries do not repair certificates, and certificate verification remains enabled.
- An unavailable forwarding service, unsupported region, authentication failure, or server rejection can still prevent forwarding.
- This patch does not address a separate watchdog or automation that independently sends VPN reconnect commands. Such a process needs its own diagnosis.
- The changes target the shared forwarding code and were built for the exact Windows x64 PIA 3.8.0+08539 files. They do not establish that WireGuard itself is defective, that OpenVPN is necessary, or that every forwarding failure shares this cause.

## Evidence and validation limits

The added native regression cases verify that a simulated token timeout requests Retry, a token-fetch authentication failure remains Failed, and binding transport failures preserve the stored payload/signature. The full recorded QtTest run reports 10 passes and no failures, including initialization and cleanup. Those tests do not separately verify every backoff interval or long-term server recovery. [5, 6]

The installer transaction tests report 12 passes and no failures. They use real temporary file operations and mock service, administrator, and signature checks. Embedded package verification and read-only compatibility checks also passed locally. These checks validate packaging and recovery logic; the new installer has not completed a live install/restore test on a separate machine. [7]

## References

1. [Original forwarding request, token checks, and binding logic at PIA 3.8.0](https://github.com/pia-foss/desktop/blob/13fc29e12f0374b61f18e396e7e44a39948aa27c/daemon/src/portforwardrequest.cpp)
2. [Original getTimedRetry configuration](https://github.com/pia-foss/desktop/blob/13fc29e12f0374b61f18e396e7e44a39948aa27c/daemon/src/apiclient.cpp#L97) and [timed retry implementation](https://github.com/pia-foss/desktop/blob/13fc29e12f0374b61f18e396e7e44a39948aa27c/common/src/apiretry.cpp)
3. [Original network timeout, redirect, and error handling](https://github.com/pia-foss/desktop/blob/13fc29e12f0374b61f18e396e7e44a39948aa27c/common/src/networktaskwithretry.cpp#L204)
4. [Original PortForwarder state handling](https://github.com/pia-foss/desktop/blob/13fc29e12f0374b61f18e396e7e44a39948aa27c/daemon/src/portforwarder.cpp#L124)
5. [Published native patch and added regression cases](patches/pia-3.8.0-wireguard-port-forwarding-retry.patch)
6. [Recorded native test results](evidence/native-test-results.txt)
7. [Installer tests](installer/Test-Installer.ps1), [recorded results](evidence/installer-test-results.txt), and [installation validation limits](INSTALLING.md#verification-and-limits)
## v0.4.0 update

This document records the original port-recovery analysis. Both v0.4.0 download options include that recovery path, the corrected WireGuard inner timeout, persistent failure reporting, and reduced raw status logging. The optional IP-display correction is a separate issue. See [current downloads](README.md#choose-a-download), [WireGuard timeout correction](RECONNECTION-FIX.md), [IP-display explanation](IP-DISPLAY-FIX.md), and [security/privacy tradeoffs](SECURITY-PRIVACY.md). Historical v0.2.0/v0.3.0 hashes and test counts below do not identify the v0.4.0 artifacts; use [the current build record](evidence/build-record-v0.4.0.json).
