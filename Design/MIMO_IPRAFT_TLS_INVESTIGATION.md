# IPRaft exit-IP TLS investigation — 4 December 2026

## Initial investigation scope

Inspect Delta's existing logs and reproduce the reported failure on `mimo-vm`
(Tart name `mimo-test-macos`). No production code, proxy credentials, allowlist,
firewall implementation or certificate trust changes. Delta was inspected only.
VM mode changes are temporary and return to its original Rule/IPv4 configuration.

Both machines report Mimo 3.1/build 12 and macOS 27.2.1 (26B131). The VM's installed
core matches the published SHA-256. The saved IPRaft descriptors have matching
server, port, SOCKS5 type and username; display names differ. Passwords were not
compared or exported. Raw state and events remain in ignored, owner-only storage.

## Located Delta failure

Times below are Singapore time (UTC+8), on 4 December 2026:

| Time | Logged action/result |
|---|---|
| 09:33:43.705–43.760 | IPWHOIS.io succeeds over `native_direct` in 55 ms. |
| 09:33:47.742 | `configureRouting` commits Rule, revision 26. The following profile event identifies IPv4 policy. |
| 09:33:50.487–50.784 | IPWHOIS.io fails over `private_proxy_probe` in 297 ms. |
| 09:33:50.800 | `lookup_failed`, provider `ipWhois`, category `transport`: “A TLS error caused the secure connection to fail.” |
| 09:33:52.525 | The subsequent `ipapiIs` request fails with the same TLS message. |
| 09:33:50–52 | Both failed providers receive a roughly ten-minute local transport pause; explicit retry remains allowed. |
| 09:34:11.492 | `selectProxy` commits revision 27. |
| 09:34:15.377 | ipapi.is succeeds and Rule traffic opens after that proxy-selection change. |
| 09:34:19.810 | A subsequent manual observation succeeds. |

The earlier ipapi.co HTTP 403 is a separate HTTP failure, not a TLS error.
The success after 09:34:11 is not evidence that the original proxy recovered:
the proxy selection changed first. Delta's selected proxy at inspection was
Miyaip-SG; the historical catalog event does not include the selected proxy ID.
The user identifies IPRaft as the failing proxy.

The saved log reports only the localized TLS error. It does not record the
underlying TLS alert, certificate chain or connection-closure reason. No specific
certificate, proxy-authentication or firewall root cause is established from this
message alone. Native-policy ownership-conflict errors also occur after the first
TLS failure; their timing does not establish that they caused that first failure.

## Targeted VM reproduction

Six new cases, using the installed public app and production RPC commands:

1. IPWHOIS.io provider test in the existing approved Rule/IPv4 session with IPRaft.
2. ipapi.is provider test in that session.
3. Direct baseline followed by Direct → Rule, retaining IPRaft and the provider pool.
4. Both failed providers tested again after the transition.
5. Direct → Rule with IPWHOIS.io temporarily selected as the only provider.
6. Direct → Rule with ipapi.is temporarily selected as the only provider.

Cases 5–6 ensure the affected provider is queried in the initial `checking` phase,
not only as an observation of an already approved connection. They temporarily
restrict the VM provider pool; the original provider and pool are restored after
these cases. No provider pause, rate limit or certificate validation is bypassed.

Every case observes the terminal result for at least 35 seconds and correlates
core events. Provider tests use the same backend as the Monitoring controls;
these are RPC tests, not native UI clicks. Existing unrelated suites are not rerun.

## Results

**6/6 targeted cases completed; zero TLS failures reproduced.** Both affected
providers succeeded through the private IPv4 proxy probe, including during
initial `checking` after Direct → Rule. Each case had a 35-second settled event
observation with no unexplained lookups, gate changes, repair loops or error events.
The six case windows contain eight successful lookups; setup/restoration lookups
are not counted as additional cases.

| Case | Recorded lookup results | TLS error |
|---|---|---|
| Existing Rule: IPWHOIS.io | 1 success | None |
| Existing Rule: ipapi.is | 1 success | None |
| Direct → Rule, original provider pool | Direct IPinfo Lite and Rule ipapi.co succeed | None |
| Post-transition IPWHOIS.io + ipapi.is | 2 successes | None |
| Direct → Rule: IPWHOIS.io selected | Initial private IPv4 check succeeds | None |
| Direct → Rule: ipapi.is selected | Initial private IPv4 check succeeds | None |

The original settings/provider pool and Rule/IPv4 IPRaft configuration are restored.
No application build or implementation change was made. Delta's log identifies a
real reported failure; successful VM reproduction attempts do not resolve its cause.
The host and guest network paths, historical proxy session and password equality
are not fully controlled by these comparisons.

Sanitized evidence: [IPRaft TLS reproduction](../Tests/ReleaseEvidence/v3.1-build12/ipraft-tls-20261204.json).

After restoration, 18 further snapshots over more than 34 seconds all reported
ready/active Rule with the original settings. Temporary VM helpers were removed
only after their private archive and individual file hashes were verified.

## VM-only follow-up

At the user's direction, all further runtime testing is confined to `mimo-vm`.
Delta's application, services, routing, firewall, trust and configuration are not
changed. The follow-up uses the VM's existing IPRaft selection in active
Rule/IPv4; no app build, installation, restart or profile change is required.

The six bounded diagnostic cases are:

| Case | Path and variation | Planned HTTPS requests |
|---|---|---:|
| F1 | Installed app: five alternating pairs of IPWHOIS.io and ipapi.is provider checks | 10 |
| F2 | Isolated URLSession using the unchanged production session factory and request headers; a fresh session for every request | 10 |
| F3 | Same helper, with TLS capped at 1.2 for comparison only | 4 |
| F4 | curl through Mimo's authenticated private HTTP CONNECT listener, default HTTP negotiation and forced HTTP/1.1 | 4 |
| F5 | curl directly through the saved IPRaft SOCKS5 endpoint, proxy-side DNS, both HTTP variations | 4 |
| F6 | Same SOCKS5 endpoint with real IPv4 answers obtained from the engine's DNS controller and pinned locally, both HTTP variations | 4 |

F6 does not use fake-IP answers or an unprotected public resolver. Diagnostic
requests retain normal system certificate validation; no insecure TLS option is
used. Proxy credentials stay inside owner-only VM storage and temporary curl
configuration files, never in arguments or the sanitized report. The temporary
credential files are removed after each comparison. Provider restrictions stop
the campaign; no quota or server cooldown is reset.

Each case includes a 35-second settled core-event observation. These are RPC and
transport diagnostics, not GUI clicks or the unrelated release regression suite.
The earlier six cases remain separate evidence and are not counted again here.

The first pass exposed a test-path problem in F5–F6: the VM's route to the
configured proxy endpoint uses Mimo's `utun239`, while its default physical route
uses `en0`. Those unbound curl sockets therefore did not provide an independent
direct-to-proxy control. Both stopped with curl code 97, “connection to proxy
closed,” before a TLS handshake; neither is a reproduction of Delta's TLS error.
They remain recorded as unqualified comparisons. Two additional cases repeat
only these comparisons with the socket bound to the verified physical interface
(`--interface en0`), without changing routes, firewall rules or Mimo settings.

### Follow-up results

**8/8 diagnostic cases completed: six qualified cases passed; the two original
unbound comparisons remain unqualified.** The six valid cases contain **36
successful exit-IP HTTPS checks**. The two unqualified attempts stopped before
TLS. Neither Delta's reported TLS failure nor an abnormal event loop was
reproduced. Every case's 35-second settled window remained active and had no
unexpected lookups, gate closures, repair events or error-level records.

| Case | Result |
|---|---|
| F1: installed app repetition | 10/10 provider lookups succeed. |
| F2: production URLSession configuration | 10/10 HTTP 200 responses with IP answers; HTTP/2, proxy connection, no reused connection in every recorded transaction. |
| F3: TLS maximum 1.2 | 4/4 HTTP 200 responses with IP answers; HTTP/2 through the proxy. |
| F4: curl through private CONNECT | 4/4 HTTP 200 responses; CONNECT 200, certificate verification succeeds, HTTP/2 and forced HTTP/1.1 both work. |
| F5–F6: unbound SOCKS5 controls | One pre-TLS code-97 failure each; remaining requests stopped. Not independent controls because the endpoint route entered Mimo's TUN. |
| F7: corrected F5, physical-interface binding and proxy-side DNS | 4/4 HTTP 200 responses, certificate verification succeeds, both HTTP variations work. |
| F8: corrected F6, physical-interface binding and pinned real IPv4 answers | 4/4 HTTP 200 responses, certificate verification succeeds, both HTTP variations work. |

The helper's negotiated-TLS and cipher enum serialization was opaque. Exact
negotiated TLS versions are therefore **not qualified** by this capture. F3
qualifies the configured TLS 1.2 maximum; it does not establish a negotiated
version from that metrics field. The usable HTTP/2, proxy and connection-reuse
fields are recorded in the evidence. This limitation does not change the
successful HTTPS/certificate-validation results.

These results do not justify changing TLS negotiation, disabling verification,
or attributing Delta's failure to a certificate, DNS or SOCKS5 incompatibility.
The saved Delta timeline also places the explicit failed-check block after the
first TLS failure, so that later block is not evidence of its cause. The root
cause remains open; a recurrence needs the underlying error domain/code and TLS
details captured at the time it fails. No production behavior was changed.

Final verification sampled the VM 18 times over more than 39 seconds: active
Rule/IPv4 with IPRaft, unchanged settings and routing configuration, and the same
installed core binary. All 95 campaign-owned helper/evidence files were removed
from the VM after archive/hash verification. No temporary curl credential file
remained or entered that archive. The VM remains running. The sanitized follow-up
results and cleanup proof are included in the evidence file linked above.

## Delta recurrence — 11:06 Singapore time, 4 December

The user reported another occurrence and confirmed the sequence: selecting
IPRaft around 11:06, followed by switching back to Miyaip-SG around 11:07.
Inspection was read-only: existing XPC state/events and macOS unified logs.
No services, preferences, firewall rules, routes, trust settings or proxy
selections were changed, and no provider request was triggered on Delta.

| Singapore time | Evidence |
|---|---|
| 11:06:45.723 | `selectProxy` commits Rule/IPv4 revision 28; user confirms IPRaft. |
| 11:06:47.924 | ipapi.co lookup fails with the TLS message; private probe duration 314 ms. |
| 11:06:49.513 | IPWHOIS.io fails identically; private probe duration 333 ms. |
| 11:06:50.967 | ipapi.is fails identically; private probe duration 310 ms. |
| 11:06:51.683–11:07:52.348 | 54 `mimo_native_policy_failed` events, each paired with `mimo_blocked_native_transport_failed`. Span 60.665 seconds; median interval 1.135 seconds. |
| 11:07:53.305 | Another `selectProxy` commits revision 29; user confirms Miyaip-SG. |
| 11:07:57.605–11:07:58.027 | ipapi.is succeeds, traffic opens, lookup completes successfully. |

### Newly captured TLS detail

The unified log supplies the underlying error missing from the application log:

- `NSURLErrorDomain`, code `-1200`.
- CFStream error domain `3`, SSL code `-9816`.
- Apple's SDK names `-9816` **`errSSLClosedNoNotify`**, with the description
  “server closed session with no notification.”
- The failed connections stop in `TLS client read_server_hello`. There are three
  failed URLSession task records and six connection-close records through the
  local private probe on port 17891.
- The successful connection after selecting Miyaip-SG progresses through the
  TLS 1.3 certificate and finished states and logs `TLS handshake complete`.

This establishes an early connection close during the handshake. It does **not**
identify the component that closed the connection, or establish a certificate
trust failure. The PQ-TLS fallback message accompanies the close; it is not
proof that PQ-TLS caused it.

The pinned Mihomo source at commit
`0455d0d28c4526937380505153e65a843d8612e8` provides an important qualification:
`listener/http/proxy.go` writes HTTP CONNECT success **before** calling
`tunnel.HandleTCPConn`. `tunnel/tunnel.go` subsequently performs DNS/dial work
and closes the inbound connection on failure. Consequently, an upstream
SOCKS5 connection/authentication/destination failure can surface at URLSession
as a TLS close even if the IP provider never receives a TLS handshake. None of
those upstream causes is individually established yet. The generated profile's
`log-level: silent` also prevents relying on the ordinary engine log for the
missing upstream error.

### Separate failure handling defect

The repeated native-policy errors begin **after** all three TLS lookups have
failed. They do not explain the first TLS failure, but violate the expected
quiet settled-failure workflow and need their own regression coverage.

Source inspection identifies the relevant boundary:

- `MimoSupervisor`'s one-second watchdog calls `refreshBlockedNativeTransport`
  whenever protected mode remains blocked, logging each thrown error.
- `MimoSystemRuntime.prepareNativePolicyUpdate` requires the live/expected PF
  rules to match an accepted blocked snapshot; a mismatch throws the generic
  shared-settings conflict seen in the log.
- A failed initial verification closes through the application-gate path after
  the private-probe grant. Whether that path retained a probe policy or an old
  gate receipt must be reproduced with PF/epoch snapshots on the VM; the logs
  captured after recovery cannot establish the failing physical rules.

The next targeted VM cases should cover active protected-mode proxy selection
into IPRaft, a controlled early upstream close with simultaneous engine/client
diagnostics, and the initial-probe → failed-check → settled-blocked boundary.
For the last case, capture the live PF readback, expected rules, gate and mutation
epochs; observe at least 35 seconds; fail on repeated reconciliation errors and
verify explicit retry and Direct recovery. Do not rerun unrelated passing suites.

The recorded recurrence now fails both log assertions—absence of TLS lookup
errors and absence of repeated native-policy errors—while recovery following
the user's proxy change passes. These are audits of an observed Delta failure,
not claims of a new VM reproduction or a repaired build.

Sanitized recurrence evidence:
[Delta TLS recurrence](../Tests/ReleaseEvidence/v3.1-build12/ipraft-tls-recurrence-20261204.json).


## Build 13 diagnostics release — 4 December 2026

The requested release keeps marketing version 3.1 and advances build 12 to 13.
Routing, profile content, engine binary, TLS negotiation/trust, cooldown/retry
policy and firewall transactions are unchanged. Added instrumentation records:

- Numeric NSError/CFStream/SSL causes before provider error wrapping.
- Bounded URLSession transaction metrics, with lookup/attempt, selected proxy UUID,
  mode, revision and network generation. No proxy names/endpoints, credentials,
  request headers or URLs are recorded.
- A read-only Unix-controller warning subscription, independent of lookup and
  routing actors. It classifies relevant provider failures, at most eight per
  window, discards all raw messages, and uses existing rotated runtime logs.
- The exact native-policy preparation rejection check and owned-snapshot digests,
  without changing the retry loop.

### Targeted release checks (eight planned)

| Check | Result | Where / method |
|---|---|---|
| 1. Numeric-error/redaction and token/redirect controls | PASS — 6/6 | Local shared tests; three new diagnostics tests and three IPinfo privacy controls |
| 2. Bounded stream, privacy and unavailable controller | PASS | Local Unix-socket fixture; fragmented input, oversized lines, exact provider filtering, 8 retained/32 dropped warnings, EOF and missing socket |
| 3. Required portable suite | PASS — 248/248 | `xcrun swift test` before packaging |
| 4. Package identity/signature | PASS | Release arm64 app, sealed ad-hoc signature, package/ZIP manifest version 3.1/build 13 |
| 5. Engine upstream failure diagnostics | PASS with explicit engine limitation | mimo-vm isolated loopback fixture: SOCKS auth rejection captured; CONNECT rejection reproduced but not reported by unchanged engine |
| 6. TLS closure diagnostics | PASS | mimo-vm isolated loopback fixture: SOCKS success, ClientHello observed, then closure; numeric -1200/-9816 captured, credentials absent |
| 7. Installed candidate / healthy IPRaft / event audit | PASS | mimo-vm build 13: Direct and private-proxy TLS 1.3 metrics, 37.4 seconds / 16 settled samples, zero abnormal events; original Rule/IPv4 IPRaft, settings and credentials preserved |
| 8. Published Homebrew reinstall and health | PASS | mimo-vm: public cask reinstall exits 0 in 71.59 s; build/signature/core hashes verified; all three services running, fresh firewall/launchd health and healthy heartbeat; 35.2 s / 15 settled samples with zero abnormal events; original settings, credentials and Rule/IPRaft restored |

### Preserved failed oracle and newly identified limitation

The first fixture required a SOCKS CONNECT reply 5 to appear in engine warnings.
It failed: the installed engine logged the connection as successful and the
client received NSURLError -1200 / SSL -9816. A temporary **isolated fixture**
with verbose engine output confirmed the path; production engine/profile logging
was not changed. The pinned source's `transport/socks5/socks5.go:ClientHandshake`
reads the three-byte VER/REP/RSV header but does not inspect REP before reading the
bound address. Authentication rejection is handled and logged correctly.

This is a concrete engine diagnostic blind spot, not proof that IPRaft returned
that reply on Delta. It is deliberately not fixed in this minimal release. The
fixture retains the limitation as an explicit result instead of claiming that
no warning proves upstream success. The injected post-CONNECT TLS close also
produces -1200/-9816. URLSession may omit connect/TLS start metrics for these
failed requests, so absence of a timestamp is not proof that no handshake began.

The report still does **not** identify the exact Delta root cause. New logs can
distinguish emitted upstream authentication/connect/DNS failures from generic TLS
errors and identify the blocked native-policy rejection. Delta remains unmodified.

Reproducible controls: [shared sanitizers](../Tests/MimoSharedTests/LookupTransportDiagnosticsTests.swift),
[stream harness](../Tests/MimoServiceTests/TransportDiagnostics/run.py),
[VM fixtures](../Tests/MimoServiceTests/TransportDiagnostics/vm-fixtures.py).

Build-13 sanitized evidence: [transport diagnostics](../Tests/ReleaseEvidence/v3.1-build13/transport-diagnostics.json).

All **8/8 targeted release checks completed**. Homebrew still reports marketing
version 3.1; the app and manifest report build 13. Release source: `ff1c293`;
tap update: `dc4d4fec42fb8a3abb7e7e4a6135cb60da751535`. All five GitHub artifact
digests match the local release. The engine hash remains
`6925603de8a31decb3919c607a97cee2845afc5ea70aa4c2797620e775f143ca`.
No unrelated VM matrix was rerun. Delta's app still reports build 12 after
qualification; no Delta install, service, network or trust operation was performed.

[Published release](https://github.com/jxz345/mimo/releases/tag/v3.1-build.13).
For this same-marketing-version update, run `brew update` then
`brew reinstall --cask jxz345/tap/mimo`.

Temporary VM fixtures/helpers were removed after archiving evidence. The local
credential backup was deleted on the VM without export. Temporary Homebrew
authentication files and its scoped sudo setting were removed and sudo syntax
validated. The existing VM and trusted test certificate were retained.


## Reported build-13 recurrence: Delta actually reinstalled build 12

Read-only inspection at 12:05–12:08 Singapore time on 4 December found:

- `/Applications/Mimo.app` reports 3.1/build **12**. Its core, installed privileged
  core, supervisor and heartbeat copies all match the published build-12 hash
  `49e2f183814021f35d7fcbfccc44386bbbdd26cced49fbb86b6fbf231ab6495f`.
- Homebrew's receipt records installation at **12:04:01**, using tap commit
  `f6afe69205be4a083b53bab5ae25ca4addcde893` (build 12). The clean local `main`
  checkout and `origin/main` still point there; its FETCH_HEAD was last updated
  November 30. Published build 13 uses tap commit `dc4d4fe`. The reinstall
  therefore used stale local metadata. Why the tap was not refreshed is not
  established; no shell-history inspection or update was performed.
- Four protected IPv4 checks fail: ipapi.co at **12:04:28**, IPWHOIS.io at
  **12:04:30**, ipapi.is at **12:04:31**, then its manual retry at **12:04:39**.
  Unified logs show NSURLError **−1200**, SSL **−9816**, with closure before the
  server hello. Each provider failure gets the existing ~599-second local pause.
- Ten native-policy preparation failures / blocked-native-transport failures
  follow. Another proxy selection at **12:04:45** precedes success and traffic
  opening at **12:04:49**. The captured state is active Rule/IPv4, Miyaip-SG.
- **Zero build-13 transport/engine/native-rejection diagnostic events** are
  available because this recurrence ran build 12. The component that closed
  the upstream connection remains unproven.

All three inspection checks completed: binary identity, correlated logs, and
Homebrew receipt/tap state. No runtime tests, installation, service restart,
network/trust edits or Homebrew/Git updates were performed on Delta.

Before another reproduction, the user needs to refresh the tap, reinstall, and
verify that `CFBundleVersion` prints `13`; marketing version `3.1` alone cannot
distinguish the builds.

[Sanitized evidence](../Tests/ReleaseEvidence/v3.1-build12/ipraft-tls-reinstalled12-20261204.json).

## Confirmed build-13 recurrence — 12:12 Singapore time, 4 December

The subsequent read-only check supersedes the installation state above. At
12:13:24, the app reports **3.1/build 13**. The app's core, privileged core,
supervisor and heartbeat copies all match the published core SHA-256
`3c0f52423ce661f515d4bc36d7066dd58167211823492f55801377779ea10e69`.
Homebrew records installation at 12:12:11 using build-13 tap commit `dc4d4fe`.
The new diagnostic events originate from supervisor PID 30517.

| Singapore time | Observed result |
|---|---|
| 12:12:09–10 | Miyaip-SG: ipapi.is completes TLS 1.3, HTTP/2, HTTP 200; lookup succeeds. |
| 12:12:28.854 | Selecting IPRaft - SG commits Rule/IPv4 revision 34. |
| 12:12:31.105 | ipapi.is fails: NSURLError −1200, CFStream domain 3, SSL −9816; request duration 325 ms. |
| 12:12:32.590 | Automatic provider rotation to ipapi.co fails identically in 319 ms. |
| 12:12:36.451 | Manual refresh of ipapi.co fails identically in 247 ms. |
| 12:12:38.724 | Another manual refresh fails identically in 327 ms. |
| 12:12:33.251–44.950 | Nine native-policy rejections, each paired with preparation and blocked-native-transport errors. |
| 12:12:44.382 | Selecting Miyaip-SG commits revision 35. |
| 12:12:48.263–48.645 | ipapi.co completes TLS 1.3, HTTP/2, HTTP 200; traffic opens and lookup succeeds. |
| 12:12:51.147–51.396 | Manual observation also succeeds without closing the active gate. |

### What the added transport logs establish

All four failures use `private_proxy_probe`, IPRaft's proxy UUID, and IPv4.
Both the numeric underlying errors and unified-log handshake states agree:
the connection closes while the TLS client is waiting for the server hello.
This is not evidence of a certificate-trust failure. URLSession reports no
completed TLS transaction and omits connect/TLS start metrics on these failures;
its `proxy=false` field here does **not** establish native bypass. The isolated
build-13 qualification fixture already demonstrated the same incomplete metrics
for a connection routed through the local proxy.

The engine warning stream is connected before the failed requests. All four
correlated windows contain **zero matched warnings and zero dropped warnings**.
That is a real diagnostic limit: it does not prove upstream SOCKS connection
success. The previously recorded pinned-engine SOCKS reply handling gap can
produce this signature, but these logs do not establish the reply received from
IPRaft. The closing component and initial TLS root cause remain unproven.

### What the added firewall logs establish

Every rejection reports `state=blocked`, `check=blocked_shape`, and identical
`expectedDigest` / `liveDigest`. Mimo read the exact rules it had saved, then
rejected their shape as an acceptable blocked policy. This identifies an
internal lifecycle/validator mismatch; the generic “Another user changed the
shared settings” message does not describe the observed check failure.

The first TLS failure precedes this rejection loop. The loop therefore does not
explain the initial TLS failure. A source-supported candidate remains reuse of
a completed application-gate receipt after installing private-probe permission:
`MimoApplicationGate.request(replacing: false)` returns a retained token,
`confirm` retains its completed result, and `permitPrivateProbeOnline` changes
the rules without invalidating that token. A subsequent failure close can then
report blocked without freshly revoking the probe policy. The captured digests
do not include the failing rule body, so this precise mechanism still requires
the targeted VM snapshot/reproduction described above; it is not a completed fix.

All **3/3 read-only inspection checks** are complete: installed identity,
correlated transport/unified logs, and native-policy failure attribution.
**No runtime tests were run and no Delta runtime settings were changed.**
The captured final state is active Rule/IPv4 using Miyaip-SG. Raw captures stay
in ignored, owner-only local storage; the evidence below excludes proxy
addresses, usernames, passwords, tokens and exit IPs.

[Sanitized build-13 evidence](../Tests/ReleaseEvidence/v3.1-build13/ipraft-tls-delta-20261204.json).

## Cause isolation on mimo-vm — December 4

Four targeted diagnostic checks completed; no application or engine behavior was
changed. Delta remained read-only. These are diagnoses, not four successful
product acceptance tests.

1. **Configuration comparison:** matching build-13 core/engine and matching
   IPRaft server, port, SOCKS type and username. Passwords were not compared or
   exported, so complete credential equality is not claimed.
2. **Real upstream protocol:** from the VM's physical interface, IPRaft returned
   authentication status 0 and SOCKS CONNECT reply 0 for ipapi.co and api.ipapi.is.
   These probes stop after SOCKS negotiation; they do not qualify TLS/HTTP.
3. **Controlled installed-app failure:** a temporary VM-local SOCKS fixture
   accepts authentication and returns CONNECT reply 5. Selecting it through the
   production RPC reproduces SSL −9816 with zero engine warnings, plus 24
   `blocked_shape` rejections. Of 35 PF snapshots over 35.8 seconds, 33 contain
   `mimo:probe:deny` and two contain transition rules during provider rotation.
   The logical gate is blocked in all snapshots. At each rejection, live and
   expected hashes match. This confirms retained probe permission in the
   failure lifecycle. The observation begins before all provider rotation has
   finished; it is not a qualified 35-second *settled* failure window.
4. **Restoration:** selecting the original proxy and immediately removing the
   inactive fixture exposed another conflict. The initial return-to-active
   deadline of 60 seconds failed; a later periodic check recovered at
   04:28:01.403 UTC. This failure is retained, not counted as a clean first-pass
   recovery. A final independent 35.7-second / 17-sample audit confirms active
   Rule/IPv4, original settings, catalog and credentials, with zero abnormal
   events. Temporary VM helpers, fixture and private backup were removed after
   evidence verification; the credential backup was never exported.

### Established code defects

The pinned engine's `transport/socks5/socks5.go:ClientHandshake` reads the three
bytes `VER, REP, RSV` but does not test `REP`. The fixture demonstrates the
consequence using the installed engine: a known SOCKS rejection becomes a
misleading TLS failure. This establishes a diagnostic/error-handling defect;
it does **not** prove IPRaft sent reply 5 to Delta.

The [gate receipt regression](../Tests/MimoServiceTests/TransportDiagnostics/gate-receipt-repro.swift)
uses the production `MimoApplicationGate` and `MimoBlockingWorkQueue`, with a
small simulated permission state. Close → grant probe → request close reuses
the original token, reports success and calls the physical close only once.
The required invariant fails (exit status 1). A fresh replacing request runs
the close a second time and removes the probe permission. Together with the
installed VM PF snapshots, this establishes the stale-receipt mechanism for
the repeated blocked-native-policy errors.

A correction should scope a completed close receipt to the permission generation
it actually closed, invalidate it when probe/open permission changes, and still
coalesce genuinely concurrent close requests. The blocked-state worker should
operate only on a freshly confirmed blocked policy. It should not merely accept
verification rules as a valid blocked snapshot or suppress the error log.
The engine should validate SOCKS version, reserved/status bytes and surface a
nonzero reply as an upstream proxy failure before reporting TLS. Neither
correction is implemented in this investigation.

### Delta's initial TLS cause: upstream authentication rejected

The new [read-only SOCKS reply trace](../Scripts/diagnose-socks-replies.py) captures
only incoming proxy packets, emits numeric protocol outcomes and saves no raw
payload. Fragmented replies 0–8 and a coalesced domain-bound reply/TLS record
passed parser controls. A live VM trace decoded three successful SOCKS replies
and three incoming TLS handshake records; no runtime settings were changed by
the tracer. The user was asked to run it on Delta during one reproduction.
Delta's event log confirms another recurrence at 12:32:02 and 12:32:03 Singapore
time, followed by success after changing proxy. The trace's terminal output
was then supplied by the user and resolves that distinction.

All four captured Delta flows report SOCKS method 2 (username/password),
authentication response version 1 / **status 1**, and server resets. Authentication
failure is recorded at 04:32:02.102, 04:32:02.203, 04:32:03.616 and 04:32:03.718
UTC. No SOCKS CONNECT response is observed. These fall within the two logged
failed provider request windows; this is timing correlation, not a separate
socket-to-lookup identity proof. By [RFC 1929 section 2](https://www.rfc-editor.org/rfc/rfc1929.html#section-2),
status zero means authentication success; any other value means failure and
requires the server to close the connection.

The immediate failure is therefore **IPRaft rejecting authentication on Delta**,
before destination CONNECT or the provider's TLS handshake. Mihomo's local HTTP
listener has already acknowledged CONNECT, so upstream rejection/closure appears
to URLSession as SSL −9816 / NSURLError −1200. This is not evidence of an IP
provider certificate or TLS-version defect. The ignored CONNECT-REP defect found
in the separate fixture is **not** the cause demonstrated by this Delta trace:
authentication failed earlier.

The VM's matching server/type/port/username succeeds with authentication status 0.
The trace does not establish *why* Delta's authentication is refused: the saved
password was not compared, and a provider-side account or source-IP restriction
can also reject authentication. Verify Delta's saved credential against the
working configuration, then check IPRaft's account/access restrictions if the
credential is correct. Do not relax TLS validation or change DNS to address this
authentication failure.

Two Mimo fixes remain separate from the credential/provider issue: show an
upstream authentication failure instead of blaming provider TLS, and invalidate
the stale gate receipt so failed verification settles without a repeated firewall
reconciliation error. The reason the production engine warning was absent despite
the wire-level authentication failure remains a diagnostic coverage gap; it must
not be inferred to be the CONNECT-REP bug.

[Sanitized cause investigation](../Tests/ReleaseEvidence/v3.1-build13/ipraft-cause-investigation-20261204.json).


### 3.2 implementation following password confirmation

The user confirmed that the rejected Delta credential was a password error.
Mimo 3.2 tests a candidate's native TCP connection and SOCKS5 authentication /
CONNECT status (or HTTP CONNECT / 407) before saving an active change. Failure
retains the working selection and does not spend IP-provider quota. The engine
binary is unchanged; a proxy that changes behavior after admission can still
fail during normal verification. TLS validation remains enabled.

Completed gate requests now relinquish their reusable receipt. The original
failed reproduction and before/after evidence remain; the redundant one-off
cause-investigation driver was replaced by the repeatable
[installed admission/recovery tests](../Tests/MimoServiceTests/TransportDiagnostics/proxy-preflight-vm.py).
See [3.2 release checks](MIMO_V3_2_RELEASE_CHECKS.md) for current qualification.
