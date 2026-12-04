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
