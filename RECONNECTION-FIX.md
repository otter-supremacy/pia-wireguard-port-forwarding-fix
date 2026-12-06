# WireGuard status timeout correction in v0.4.0

Both download options include this correction. Port fix only includes forwarding and recovery changes without the optional public-IP checks.

## Issue

Reconnections were observed around Steam account switching and ChatGPT/Codex startup. Timing did not establish that those applications caused a driver fault.

v0.3.0 allowed three seconds at the outer statistics read and tolerated two consecutive TaskTimedOut errors while Connected. Later review found a separate two-second deadline inside WgServiceCliTask. It killed the helper and returned WireguardNotResponding, bypassing that tolerance. The earlier v0.3.0 description overstated its coverage of slow Windows status reads.

## Correction

v0.4.0 centralizes the Windows read deadline at three seconds in vpnrecoverypolicy.h. The helper deadline rejects with TaskTimedOut before killing the process, preventing a process-error signal from winning error classification.

While Connected, two consecutive timeouts are tolerated; the third raises an error. A successful read clears the count. Missing executables, crashes, and malformed status JSON remain fatal. Non-Windows timing is unchanged. Drivers, kill-switch settings, authentication, and certificate verification are not replaced or disabled.

## Verification and limits

An isolated helper returned valid JSON after 2.1 seconds, beyond the old deadline but within the new one. A slower fixture produced TaskTimedOut. Crash, malformed-output, missing-executable, failure-count, and reset cases passed: [12 passed, 0 failed](evidence/recovery-test-results-v0.4.0.txt), including initialization and cleanup.

The fixture did not replace the installed helper or driver. Both service variants were deployed locally and forwarding recovered. This does not establish long-term reliability under every workload. Tolerance can delay recovery from an actually unresponsive helper; protection during unexpected tunnel loss remains unverified.

References: [port-only source](patches/pia-3.8.0-port-fixes.patch), [build record](evidence/build-record-v0.4.0.json), [security tradeoffs](SECURITY-PRIVACY.md).
