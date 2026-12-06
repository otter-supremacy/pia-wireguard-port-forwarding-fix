# Steam / ChatGPT activity and WireGuard reconnections

## What the logs showed

On the affected Windows 10 x64 PIA 3.8.0+08539 installation, the daemon logged Failed to fetch device stats: TaskTimedOut, followed by Connected -> Exiting and a WireGuard backend restart.

Two examples from the pre-fix logs:

- Steam helper process exits at 09:41:22, then a statistics timeout at 09:41:24.
- ChatGPT/Codex process activity at 10:35:04, then a statistics timeout at 10:35:06.

These are log timestamps. They establish the event order; they do not establish why the statistics command stalled. Application activity and split-tunnel process monitoring were occurring nearby. No recent watchdog disconnect command was found behind the examined events.

## Cause in the code

WireguardMethod::updateStats() calls getWireguardDevice().timeout(statFetchTimeout). In the original source, statFetchTimeout is one second. The callback passes an error straight to raiseError(), which can tear down an already connected tunnel.

A delayed statistics read is therefore sufficient to trigger recovery. The previous statistics sample in the examined ChatGPT/Codex event showed traffic counters, so the log does not establish that the tunnel had already stopped carrying traffic before the timeout.

This is a separate failure path from the port-forwarding API recovery defect addressed in v0.1.0/v0.2.0.

## v0.3.0 change

- Give Windows statistics reads three seconds instead of one. The polling interval remains five seconds.
- While the method is Connected, tolerate the first two consecutive TaskTimedOut results.
- Escalate the third consecutive timeout through the existing error path.
- Reset the timeout counter after a successful statistics read.
- Other error codes still escalate immediately. The first-handshake check remains unchanged.
- Non-Windows builds retain the one-second statistics deadline.

The change is confined to daemon/src/wireguardmethod.cpp. It does not disable split tunneling, change application routing, or replace drivers. The existing port-forwarding retry changes are included in the combined installer.

## Verification

The service compiled and was installed locally, preserving the preceding service for rollback. The user repeated the trigger test and reported that PIA stayed connected. Six sampled observations remained Connected with the same forwarded port, and transfer counters increased. The post-start log window contained zero statistics failures and zero Connected -> Exiting transitions.

This is short-term verification on one machine. It does not prove permanent recovery, establish the underlying reason for the delayed read, or separately exercise the third-timeout escalation in an automated native test.

The v0.3.0 installer transaction suite reports 13 passes and zero failures. Its service, administrator, and signature checks are mocked. The new case checks upgrading a recognized prior patch with an original backup and then restoring the original. The packaged installer itself has not undergone a separate live install/restore cycle.

PIA updates can replace a custom service.

## Source and evidence

- [Statistics timeout patch](patches/pia-3.8.0-wireguard-stats-timeout.patch)
- [Combined native patch](patches/pia-3.8.0-combined-fixes.patch)
- [Original statistics read and fatal error path](https://github.com/pia-foss/desktop/blob/13fc29e12f0374b61f18e396e7e44a39948aa27c/daemon/src/wireguardmethod.cpp)
- [Installer transaction results](evidence/installer-test-results-v0.3.0.txt)
- [Build and verification record](evidence/reconnection-build-record.json)
- [Installation and restore](INSTALLING.md)
