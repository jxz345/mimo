# Mimo 3.2 release checks

Release target: 3.2, build 15. Build 14 was withdrawn from the tap after its Brew installation check failed. Pre-release checks precede publication; the Brew lifecycle check then exercises the published artifacts.
Delta's installed services/network configuration are read-only throughout this work.
Runtime changes and synthetic failures run only on `mimo-vm` (`mimo-test-macos`).

## Changes

- Core tests a newly selected proxy or edited active endpoint/credential before
  persisting it or changing routing. SOCKS5 method/authentication/CONNECT status
  and HTTP CONNECT/407 are classified separately from TLS/provider errors.
- The test asks the candidate to CONNECT to `1.1.1.1:443` and immediately closes;
  it does not request an exit IP or start TLS. This is connectivity qualification,
  not an allowlist approval. Normal protected verification still follows a switch.
- Direct and approved Rule/Global retain their existing path during this test.
  Already-blocked mode temporarily permits one candidate TCP endpoint to `_mimo`,
  retaining incoming/native VPN rules and blocking applications. Hostname bootstrap
  uses bounded native HTTPS to `1.1.1.1`, then replaces that permission with the
  candidate endpoint. Cleanup compares mutation ownership; later closures win.
- Failure leaves selection, credentials and revision unchanged. Inactive saves
  do not dial. None/Direct remain available; an admitted Direct intent cancels a
  pending test. Numeric reply stages and terminal outcomes enter Event Log.
- Completed firewall-close receipts cannot certify a later probe grant.
- Dashboard defaults to 1040×800, migrating the old 1040×640 default. User-sized
  windows remain respected and all windows are constrained to the visible screen.

## Focused validation: 12 planned checks

| # | Check | Location | Status |
|---|---|---|---|
| 1 | Stale gate receipt regression: close → probe grant → fresh physical close | Local isolated production queue | Passed; original failure retained in build 13 evidence |
| 2 | Protocol classification, malformed/truncated replies, byte limits, privacy; shared regression suite | Local | 259/259 shared tests passed, including 11 new handshake tests |
| 3 | Rejected selection/active edit stays atomic; inactive edits; multi-user Direct cancellation; no provider quota | Local service | Passed |
| 4 | Installed SOCKS authentication rejection retains approved Rule/Global path | mimo-vm | Passed in Rule/Global × IPv4/dual-stack; rejected selection, stored credentials, revision and PF unchanged |
| 5 | Installed HTTP 407 and upstream CONNECT refusal produce accurate errors | mimo-vm | Passed: HTTP 407 → authentication; SOCKS CONNECT reply 5 → tunnel rejection |
| 6 | Refused, closed and stalled candidates remain bounded and preserve settings | mimo-vm | Passed closed/stalled/closed-port bounds; VM closed port times out rather than returning ECONNREFUSED, reported accurately |
| 7 | Successful real-proxy selection commits only after preflight, then verifies | mimo-vm | Passed real-proxy admission in Direct and recovery from blocked; failed preflight after RPC engine Stop/network release also leaves PF released; protected verification follows |
| 8 | Post-preflight runtime failure settles blocked; retry succeeds from blocked; 35-second event/PF audit | mimo-vm | Passed: probe permission removed, 36+ seconds blocked without a loop, replacement admitted and approved |
| 9 | Rapid Direct during stalled candidate, then protected recovery; no delayed switch | mimo-vm | Passed: stalled test cancelled, old selection retained, 36+ seconds stable Direct and restored Rule |
| 10 | Native taller dashboard, small-screen fit, proxy error presentation and navigation event audit | mimo-vm | Qualified: user confirmed taller dashboard fits without scrolling on mimo-vm; automated native clicks unavailable (CUA noWindowsAvailable). Small-screen fitting reviewed in code; live resize/error-label clicks not requalified |
| 11 | Release signatures, version/build, checksums and credential/artifact audit | Build artifacts | Passed: build 15 ZIP/package hashes, app signature and 3.2/build15 identity; engine bytes unchanged; no local configuration or test helpers in archive |
| 12 | Published Brew install/reinstall/uninstall/install, cleanup, retained settings and requested VM selection | mimo-vm | Passed: published build 15 Brew reinstall, uninstall and fresh install; all three roles healthy, 35-second settled audits, complete PF/DNS/TUN cleanup and native HTTPS; final ProxySocks5/Rule restoration recorded separately |

RPC tests are not counted as UI clicks. Each failure/recovery audit correlates
core, supervisor, GUI and physical PF state where applicable. Settled failures
are observed for at least 35 seconds. Fail on unsolicited checks/reloads/gate
changes, repeated recovery, false success, stale commits or lost communication.
No unrelated historical VM campaign is rerun.

## Evidence and cleanup

Retain the sanitized Delta authentication trace and the pre-fix gate reproduction
in `Design/MIMO_IPRAFT_TLS_INVESTIGATION.md` and build 13 release evidence.
Replace the one-off cause-investigation driver with the focused repeatable tests;
keep useful bounded diagnostic logging and the read-only reply tracer. Private VM
backups never leave the guest; synthetic catalog entries and temporary files must
be removed after restoring the original catalog, passwords and monitoring settings. The user requested the final VM selection be the working ProxySocks5 in Rule/IPv4; the saved IPRaft closes the preflight connection and remains available for editing.

## Observed results and test corrections

[Sanitized pre-release evidence](../Tests/ReleaseEvidence/v3.2-build14/proxy-preflight.json)
records 259 passing shared tests (11 new handshake cases), core atomicity and
cancellation controls, the stale-receipt regression, installed admission outcomes
and settled event audits. The working engine binary and profiles are unchanged.

- A proxy fixture accepted admission and then rejected every later authentication.
  Provider rotation completed, temporary probe permission was removed, and the
  blocked state settled without the former native-policy error loop. A working
  replacement passed preflight from that blocked state and regained approval.
- The initial blocked-retry admission was too strict: a retained verification cycle
  during provider cooldown looked busy despite no active profile IO. Admission now
  checks pending operations/IO and preserves generation and mutation ownership.
- The first closed-port fixture expected a refusal, but this VM suppresses the
  reset and times out. The test now checks the actual bounded socket result; no
  VM ECONNREFUSED observation is claimed.
- The first settled-policy snapshot read PF and its receipt without the mutation
  lock and crossed a legitimate native-policy refresh. The repeat uses the same
  lock as production; it passed. No error suppression or PF weakening was added.
- UI confirmation is explicitly user-operated. RPC operations are not represented
  as native clicks. No claim is made for an automated small-screen resize or
  Settings error-label click campaign in this release.

### Brew failure reproduced before installer change

Four public-build Brew attempts failed the pinned-engine check and rolled back.
A diagnostic-only candidate reproduced it and logged status 124 after 2,139 ms.
The staged engine had passed before mutation; the copied final-path engine timed
out after closure. Preserving the qualified file by rename let the next real Brew
installation complete and verify all services. No timeout, firewall permission,
certificate trust or Gatekeeper setting was changed. Build 14 remains available
as a prerelease with failed qualification evidence; the tap reverted to build 13
while build 15 is qualified.

Isolated engine execution experiments did not reproduce the full installer
failure and are not counted as fixes or release passes. The first such experiment
had PF disabled after uninstall; the corrected enabled-PF experiment also passed.
The before/after Brew runs, not those isolated experiments, qualify promotion.

### Published build 15 lifecycle

[Lifecycle evidence](../Tests/ReleaseEvidence/v3.2-build15/homebrew-lifecycle.json)
records successful Brew reinstall, uninstall and fresh install using the published
ZIP. Both installed checks verified the matching core/engine hashes and sealed
app, all three launchd roles, fresh healthy PF/heartbeat/launchd evidence, and
35 seconds of stable Direct with no error events or unsolicited gate changes.
Uninstall removed the app, helpers/jobs, current/legacy Mimo PF rules/references,
DNS override and TUN. Two independent native HTTPS destinations worked. Shared
configuration, local credentials, hosts file and certificate trust were retained.
All temporary authenticated Brew helpers were removed after each operation.

Three additional local installer controls passed: executable identity survives
promotion, a missing staged file leaves the installed file unchanged, and the
prior engine backup remains usable for rollback. The 259 shared tests passed
again before packaging. The earlier proxy protocol/core/VM evidence is retained;
those unchanged behaviors were not rerun as an unrelated campaign.

Artifact identity: [build 15 audit](../Tests/ReleaseEvidence/v3.2-build15/artifact-audit.json).
Installer before/after: [reproduction](../Tests/ReleaseEvidence/v3.2-build15/installer-reproduction.json).

Final restoration uses ProxySocks5 in Rule/IPv4, as requested (the saved IPRaft
entry remains available). The final-state checker compares decoded settings; its
first byte comparison rejected JSON key-order changes even though every setting
was identical. The sudo-launched GUI open attempt also failed; launching as the
logged-in GUI account through SSH succeeded. These are test-harness corrections,
not evidence of lost settings or a Mimo service failure.

**Completed: 12/12 planned check groups — 11 passed and one user-confirmed/qualified
UI group.** [Final VM state](../Tests/ReleaseEvidence/v3.2-build15/final-vm-state.json)
records active Rule/IPv4 with ProxySocks5, running GUI, healthy heartbeat/PF/launchd,
retained settings/passwords and a 38.1-second, 18-sample audit with zero unexpected
events. Live small-screen resize and native error-label clicks remain unqualified.

[Cleanup evidence](../Tests/ReleaseEvidence/v3.2-build15/cleanup.json): the owner-only
VM test workspace and private backups, four candidate archive/cache copies, and
five failed-Brew temporary directories were removed. All nine temporary Brew
authentication scopes were absent. The VM tap matches the published build 15 cask;
the trusted test certificate remains installed for future tests.
