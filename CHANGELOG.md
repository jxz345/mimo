# Mimo changelog

## 3.3 (build 16) — 2026-12-04

- Fit the dashboard height to its content instead of restoring an oversized fixed window. Cap the entire window at 90% of usable screen width and 85% of height; small screens scroll and narrow toolbar/footer controls wrap.
- Refit when opening or changing displays. Respect manual resizing until reopening, and keep normal status changes and Settings navigation stable without initiating network checks.
- Qualify eight native layout cases locally and in mimo-vm. Proxy admission, engine, routing, firewall and installer behavior remain unchanged from build 15.

## 3.2 (build 15) — 2026-12-04

- Test candidate HTTP/SOCKS5 proxy connections and authentication in core before committing a switch or active edit. Return accurate authentication, connection and protocol errors; preserve the current proxy and provider eligibility on rejection.
- Keep approved/Direct traffic running during preflight. In blocked mode, temporarily scope permission to the candidate runtime-group TCP endpoint and restore it using mutation ownership. Direct can cancel a stalled test.
- Stop reusing completed firewall-close receipts after private-probe access has been granted. Keep bounded numeric diagnostics and replace the one-off cause-investigation helper with repeatable regression checks.
- Increase the dashboard default from 1040×640 to 1040×800, migrate the old standard frame, and preserve custom sizing and small-screen fitting.

- Preserve the already-qualified engine file during installation instead of copying it again after closure. Build 14 failed the final Brew engine check with a 2-second timeout and was withdrawn from the tap; build 15 adds precise status/timing diagnostics without relaxing the firewall or macOS security settings.

## 3.1 (build 13) — 2026-12-04

- Add bounded, credential-free exit-IP transport diagnostics: numeric TLS/URL/CFStream errors, connection metrics, proxy UUID and request ownership, plus provider-correlated engine failure categories from a read-only controller subscription.
- Identify the precise native-policy preparation check that rejects an unchanged owned snapshot. Preserve routing, TLS trust/negotiation, provider pauses, retries and firewall behavior. No engine binary or profile change.
- Retain existing log rotation and caps. This is an investigation build; it does not claim to fix the intermittent IPRaft TLS closure reported on Delta.

## 3.1 (build 12) — 2026-11-28

- Keep an unchanged approved Rule/Global path open during manual, periodic and provider observations. Close on a disallowed IPv4 result; preserve the failed address. Real network, proxy, mode and profile changes still block before verification.
- Coalesce rapid refresh and mode requests across GUI accounts. Fence obsolete completions and errors by ownership, and finish superseded requests without treating cancellation as a provider outage.
- Move serialized PF/profile/DNS and Direct release work off the status actor. Defer congested infrastructure work without starting redundant exit checks or pausing a healthy provider. Publish readback-based firewall health receipts.
- Consolidate infrastructure and peer supervision in core roles, removing the Perl launch jobs. Keep service health and maintenance commands accurate, expose bounded core logs in Event Log, and retain log rotation and caps.
- Preserve incoming TCP sessions across Direct-to-protected rejection using actual local address literals. Reconcile Direct IPv4/IPv6 address inventory without a gate closure, profile reload or exit check; full Stop and uninstall remove all owned network controls.
- Complete the 16 requested failure/race cases plus eight additional VM checks and seven new local maintenance controls. Retain historical failures and distinguish candidate validation from the published Homebrew lifecycle checks in `Design/MIMO_V3_1_RELEASE_CHECKS.md`.

## 3.0 (build 11) — 2026-11-26

- Rotate runtime logs at 5 MiB and UTC-day boundaries; expire logs every minute
  and bound each log directory to 64 MiB/128 files. Rotate launchd output in place,
  preserve installation-journal locking, and report cleanup/drop counts. Disk
  maintenance runs off UI and routing threads without network checks or restarts.

- Tighten dashboard spacing: align both card bottoms to their content height and
  trim the default window to remove the unused bottom area. Reserve a stable top status area for checks and recovery
  controls; use equal compact service rows without changing network behavior.

- Audit GUI/core/supervisor triggers and reproduce redundant pre/post-commit
  closure on family changes. Reuse only the same edit's confirmed, current block;
  preserve fresh IPv4 verification for every effective protected family edit.
  Add eight outcome/direction/mode cases and four invalid-barrier regressions.
  Qualify native family changes with rejected and approved exits in Rule/Global;
  approved Dashboard/all-six-Settings navigation produces no network work.

- Consume supervisor recovery when a fresh verification attempt starts, so a
  rejected exit does not cause a new lookup every infrastructure audit. Add a
  failing-before-fix installed regression and event-correlated navigation checks
  spanning multiple audit intervals; retain health checks and explicit recovery.

- Extend navigation diagnostics through the subsequent AppKit window update, with current-event age and animation metadata. Keep the reported Settings → Dashboard display delay open until reproduced and fixed; passing selection timings alone do not close it.

- Navigation follow-up: reproduce the inactive Settings sidebar consuming its
  first click; use explicit row buttons with window-activation events on macOS
  15 and later. Confirm one-click inactive-window navigation, focused-field
  navigation, draft retention and arrow keys in the installed mimo-vm app.

- Coalesce native menu updates from completed status deliveries and avoid remeasuring unchanged labels or rewriting unchanged fallback monitoring preferences. Add failing-before-fix regressions and retained-window navigation checks across all Settings sections. Track the reported intermittent slowdown separately from eliminated duplicate work in `Design/MIMO_NAVIGATION_RESPONSIVENESS.md`.

- Require one fresh allowlisted IPv4 exit in Rule and Global, for both strict IPv4 and Dual-stack traffic. IPv6 transport failure no longer discards a successful IPv4 result or pauses its provider. Keep capture/proxy/no-native-fallback protections unchanged.
- Preserve the actual rejected IPv4 and timestamped display-only last-known results on later request failures. Remove IPv6 approval UI and migrate legacy IPv6 allowlist entries in core, retaining IPv4 settings and credentials.
- Qualify the revised installed candidate across Rule/Global × IPv4/Dual-stack, 16 active fault/recovery cases and 22 Direct/Stop/Start assertions. Preserve 429/Retry-After restrictions and verify zero native IPv6 escape in the rejecting-proxy fixture. Record the remaining live failed-state UI qualification in `Design/MIMO_IPV4_APPROVAL_RESULTS.md`.

- Record millisecond timestamps, process identity, lookup/verification IDs and ordered supervisor commands. Show private IP-request outcomes, retry restrictions, skipped duplicate closes and the actual blocking reason in Event Log. Copy All includes core/supervisor source availability; routine ignored Wi-Fi telemetry remains in full diagnostics.
- Allow an explicit retry after a local connection failure without waiting for the automatic ten-minute backoff. Preserve provider Retry-After, rate limits and daily budgets. Avoid duplicate failure closes and fence queued notifications from newer verification attempts.
- First reproduce the blocked-session cooldown lockout on unchanged build 10 and the three-close scheduler regression. Pass installed Rule/Global × IPv4/dual-stack repair tests, preserve real HTTP 429/Retry-After and verify actual log correlation. Record evidence and the still-unproven initial HTTP failure trigger in `Design/MIMO_BLOCKED_VERIFICATION_RECOVERY.md`.

## 3.0 (build 10) — 2026-11-26

- Preserve peer-initiated TCP service replies and tracked incoming sessions while rejecting an exit IP. Keep outgoing grants and loopback stateless; selectively revoke original outbound states in core, the independent guard and cleanup.
- Retain verified native VPN transport during a settled block without granting application egress. Keep recovery under the shared core/supervisor ownership.
- Explain empty, IPv4 and IPv6 exit rejection accurately, preserve paired observations, offer explicit recovery actions, avoid focus-stealing warnings, and distinguish a successful lookup from denied access in Refresh now and Event Log.
- Align the native dashboard with the approved mock's address rows, typography, spacing, compact service controls and Stop/uninstall layout. Show provider pause deadlines and recovery choices; test failure stability, repair and explicit Direct escape in both protected modes.
- Pass 60 failure/recovery simulations, four pending-lookup Direct cancellation cases and 22 installed exception/repair cases. Record incoming TCP, fault regression and remaining qualification scope in `Design/MIMO_V3_INBOUND_ACCESS_FIX.md`.

## 3.0 (build 9) — 2026-11-25

- Add strict IPv4 and dual-stack traffic policies for Rule and Global, using a bundled, pinned Mihomo engine. Capture IPv6 in both policies; strict IPv4 rejects public IPv6 destinations, while dual-stack carries supported IPv6 TCP/UDP through the selected proxy. Block public ping/ping6 silently while preserving native LAN/Tailnet echo and necessary network-control traffic.
- Replace the dynamic utun provider with native route handling and scoped private DNS. Preserve native search domains, keep Tailnet/private names off public DoH, and use the proxy explicitly for public DNS.
- Use a flat firewall policy for closed transitions, verification and active fallback containment. Active protection remains effective during engine/process/route faults; Direct and full Stop release owned controls. Permit verified native VPN startup transport before its private tunnel exists, retaining private wrong-path denials.
- Update the dashboard and Settings for paired exit observations, stable IPv6 layout, country flags, consistent service rows, full Stop/Activate controls and a firewall/maintenance reference. Preserve core ownership across multiple GUI accounts.
- Qualify real dual-stack Tailscale disconnect/reconnect in Rule and Global and a corrected 32-case baseline/fault rerun with zero measured native bypass or public echo replies. Preserve historical failures and the old ICMP harness limitation. VM sleep/wake was skipped after the VM did not sleep; physical/native-UI qualification remains separately documented.

## 2.1 (build 8) — 2026-11-23

- Save a system-wide list of HTTP/SOCKS5 proxies with one active selection or None. Inactive edits save without reloading; active protected edits reload and verify. None or active deletion restores Direct. Preserve revisions and drafts across accounts; do not automatically fail over proxies.
- Store proxy passwords and the IPinfo token in core-owned local data outside the app bundle. Migrate machine Keychain credentials once, deleting only after durable save; retain explicit read-only personal import. Keep secrets out of public state and diagnostics. Use IPinfo HTTPS Bearer authentication and reject redirects.
- Change ordinary provider failure cooldown to ten minutes, preserving longer server restrictions and daily budgets. Migrate identifiable local pauses while preserving ambiguous old HTTP/rate-limit deadlines.
- Default periodic monitoring to one hour, migrate existing 15-minute preferences once, and add Never. Preserve manual/startup/event/recovery checks; Never removes only periodic scheduling and interval-derived stale status.
- Report shared Refresh now progress and outcomes, including cooldown deferral, same-IP timestamp updates and coalesced requests. Remove routine proxy setup/routing prose from the dashboard to fit its standard size.
- Preserve a newly selected 15-minute interval after Stop. Allow startup cleanup to finish before installer health verification times out, and acknowledge redundant Direct requests without reloading the profile.

## 2.0 (build 7) — 2026-11-23

- Make install/reinstall/upgrade restore all Mimo services and endpoints, overriding full Stop and individual service-stop preferences. Resume inactive installations in Direct and preserve active protected modes/settings. Always check conflicting engines/ports and obtain confirmation before replacing competitors.
- Require fresh core-owned service, provider, controller and infrastructure health verification. Propagate setup failure through Homebrew and the standalone installer.
- Record shared installation, conflict replacement, verification and rollback events in mimo-core's bounded machine journal, served to every GUI account through the existing Event Log API.
- Authenticate Homebrew and standalone installer cleanup so reinstall after full Stop can close verified Mimo clients still open in other accounts, even after the service manager has been removed. Document one-time cleanup when Homebrew still has an older uninstall hook cached.

## 2.0 (build 6) — 2026-11-22

- Let the profile own steady Rule/Global routing, bypasses, DNS and IPv6 rejection. Use PF only for startup, verification and detected transitions/failures; Direct releases Mimo packet filtering. Restore older macOS IPv6 changes rather than disabling IPv6 system-wide.
- Label every generated packet rule with `mimo:` and its purpose; document anchor ownership and manual inspection. Keep a persistent boot barrier until Stop/uninstall.
- Publish immutable build tags while keeping Homebrew's version at `2.0`. Use `brew reinstall` to receive a newer build of the same version; the app and release manifest retain the separate build number.

- Use one verified full network-release routine for uninstall and Dashboard Stop, including old/nested PF filter/NAT rules and tables, saved IPv6 restoration, removal of Mimo DNS and a system cache refresh. Explicitly verify native Tailnet route/MagicDNS when connected; report failures and retain recovery data.
- Continue anonymous exit IP monitoring in the active account's open GUI after Stop, with services removed. Pause it on account switch/quit and end it before activation.
- Make Stop/Activate visually actionable and permit cleanup when shared-service communication is lost. Add readable cleanup stages and local monitoring lifecycle to Event Log.
- Remove version 1 release narratives from README; archive legacy manual recovery separately.

## 2.0 (build 5) — 2026-11-22

- Build version 2 on the version 1 build 4 UI: restore the top-toolbar mode picker, in-card route summary, existing service buttons, native Settings forms and footer. Add Bypass and Stop/Activate within that layout. Proxy and Bypass use distinct icons. Use “Stop the engine and release network controls.” on one line at normal width.
- Add shared, editable Rule-only bypass blocks with exact/suffix domains, enable switches, Apply/Cancel drafts and revision conflict handling. Preserve existing defaults and managed Tailnet/LAN rules; Global ignores website bypass blocks.
- Extend **Stop engine and use Direct** to full installer deactivation: remove all Mimo services/login items and restore network controls, retaining app/settings. Confirmed completion changes the same button to **Activate Mimo**, which restores all daemons in Direct and reuses installation conflict confirmation. Installed VM checks cover all three modes, app deletion, other-engine coexistence, explicit conflict consent and reboot. Reinstall preserves inactive state; activation failures restore inactive networking before returning an error.
- Persist released intent through service restart and guard repair. Check competing engines and TCP/UDP listener conflicts before explicit startup; preserve released networking when a conflict is found. Use control protocol 6 so older clients receive an explicit compatibility error.
- Document manual version 1 recovery and provide an inspection-first cleanup script that archives owned components, with confirmed removal and scoped network restoration.
- Validate real HTTPS routing after bypass Apply/disable, unchanged Global routing and retained MagicDNS. Release validation is recorded in `Tests/ReleaseEvidence/mimo-build-5-v2.json`; earlier engine-only evidence remains separate.

## 1.0 (build 4) — 2026-11-22

- Keep login-item status/registration calls off the GUI thread, cache their results and serialize/coalesce requests. Pause inactive-account GUI subscriptions and reconnect immediately on return; suppress inactive-window repositioning and deferred activation.
- Isolate optional WindowServer display queries from kernel session sampling, with one outstanding query, a stable-console delay and rejection of old-session replies. Lock/account observation and firewall protection remain in the background supervisor.
- Distinguish GUI communication loss from service failure or overdue inspections. Show the last reply age and Reconnect; preserve independently received supervisor health without treating a running process as a working core connection. Read-only probes use 3 seconds instead of the 75-second service-operation deadline.
- The reported physical login-screen freeze is not reproduced; this release hardens identified blocking paths and does not claim a proven root cause.

- Ask before stopping a competing Clash/mihomo engine during service installation. Identify matching launchd jobs, disable and unload only approved jobs to prevent KeepAlive and login/reboot restart, and verify exit before continuing. Cancel or unavailable confirmation leaves those engines running; changed/restarted processes require a new attempt.
- Allow a downloaded installer to repair an existing sealed app with `install --app`, without building or replacing the app. Finish signature/checksum/staging checks before requesting the interruption; retain the other proxy's app, settings and startup files. Report stopped competitors if later installation fails.
- Treat declining the stop prompt as cancellation in the GUI and allow the package deadline to include confirmation time.

## 1.0 (build 3) — 2026-11-21

- Permit root TCP DNS to Quad100 through the verified native Tailscale policy before the generic DNS group block. Both the root-only and integrated-candidate tests restored full-name answers on the affected physical Mac, including repeated fresh queries and macOS resolution; clearing the native policy revokes the exception. Ordinary direct DNS remains blocked.
- Provide a temporary test of the integrated correction through the live native anchor, with repeated uncached full-name queries and TCP/UDP listener checks. Automatic restoration preserves failure exit status; no owner-independent fallback or app build is required.
- Recognize configd’s native DNS interface-index metadata on Tailnet reconnect only when it matches the current native interface. Preserve verification for wrong/unknown indices, changed DNS servers and unknown fields.
- Use `Healthy(n secs)` consistently for all six dashboard monitoring rows, based on retained inspection timestamps. Show stale or unavailable reports without resetting their age on redraw; retain stopped and failure states.
- Add a bounded, read-only service snapshot script for conflicting dashboard, launchd and controller observations.

- Carry the native search domains in the protected resolver. It becomes the system default in Rule/Global, which previously left no search list, so short names such as `peer` no longer expanded to `peer.<tailnet>.ts.net`. Direct was unaffected. All queries still go only to Mimo's listener.

## 1.0 — DNS recovery and provider-port fallback

- Read the live tailnet provider from a root-owned file, independent of HTTP ports and obsolete pollers. Its diagnostic HTTP listener falls back to a kernel-assigned loopback port if 18766 is occupied; display the actual port. Missing data starts with Reject.
- Recheck the protected DNS entry during active status/heartbeat handling, block on loss or change, and report the cause independently of the full background audit.
- Move the refresh interval and Configure link beside the IP-check details.

## 1.0 — transition classification and calmer dashboard

- Resolve early network callbacks before approving a protected cycle. Owned tunnel setup no longer leaves a false follow-up flag; unresolved or external changes still keep traffic blocked.
- Keep Allowed status/icon stable during successful background audits. Failed audits still block and report their cause.
- Move the uninstall command/deletion note into a separate block below proxy details. Confirm all copy actions with a temporary checkmark or “Copied” label.

## 1.0 — AirPort timestamp correction and proxy card spacing

- Ignore `AutoJoinTimestamp` changes before early PF revocation. The prior filter missed this field, so periodic timestamp updates still caused Rule/Global block/open cycles. Preserve power, association, unknown-field and non-AirPort protection.
- Move the routing summary and LAN/Tailscale note from the dashboard’s bottom row into the space below the proxy details. Keep uninstall instructions together in the footer.
- Show the installed app’s version and build number beside Event Log in the bottom bar.

## 1.0 — AirPort notification filtering and compact dashboard

- Compare AirPort values before the supervisor's early PF callback. Ignore unchanged/known scan and radio telemetry; retain Wi-Fi power/association, unknown changes and read-failure protection. Non-AirPort notifications keep their existing behavior.
- Record ignored telemetry and meaningful Wi-Fi field changes without SSID/BSSID values.
- Put Dashboard/Settings, Refresh now and Direct/Rule/Global in one top row. Put the clean-uninstall command and shorter app-deletion note in one bottom row.

## 1.0 — copyable event diagnostics

- Use one native, selectable Event Log document with multiline copying, ⌘A/⌘C, stable selection during updates, and Pause/Resume.
- Add Copy Diagnostics (⌥⌘C) for bounded, already-redacted GUI/core/supervisor records, preserving trigger and audit fields. Copy All (⇧⌘C) keeps readable events.
- Record selected mode, effective mode, routing phase and reason with GUI status changes. Firewall and event-handling behavior is unchanged; GUI-only records do not establish a repeated Rule cycle's cause.

## 1.0 — country metadata and event handling

- Serialize protected cycles and queue human controls. Hold external events for one fresh check without opening stale traffic; ignore ordinary system/network events in Direct.
- Pause failed lookup providers for eight hours, rotate to the next eligible provider, and show reason/retry time in Monitoring.

- Keep a valid exit IP when its country is unknown; show a globe and a white Allowed shield. Country-only changes never start secondary confirmation or retries. IP allowlist and external-event protection remain unchanged.
- Include supervisor triggers and audit failure reasons in the Event Log; show interface/route details and wrap longer messages.

## 1.0 — 2026-11-20

- Publish the accepted Apple silicon build through `brew install --cask jxz345/tap/mimo`, with pinned mihomo 1.19.34 and Mimo.app. Put complete Homebrew installation and preview-reinstallation steps at the top of README.
- Cancel obsolete IP lookups, serialize one pending follow-up and join tailnet-provider changes without an extra standalone close. Final focused VM checks pass; warm route opening took 3.708 seconds and tailnet on/off took 6.547/8.252 seconds.

- Recover automatically from native Tailscale firewall-update failures only after a successful native update and fresh protected verification; keep the final opening blocked while native-rule health is failed.

- Generate and syntax-check immutable restricted PF rules on a background worker, then install them immediately after blocking is confirmed. Keep the private-probe barrier closed through profile preparation and connection cleanup; release it as the last privileged preparation action before the IP request. Record generation, validation, installation and permission spans separately.

- Run connection cleanup, profile reuse checks and runtime inspection alongside PF closure and probe-policy preparation. Use two explicit joins before IP probing and final opening; fence cancelled controller work, retain the atomic final check, and skip unchanged DNS mutation bookkeeping.

- Retry protected verification after controller startup/cleanup failure once the infrastructure check is healthy; keep traffic blocked and require a fresh IP approval.

- Run PF closure concurrently with local preparation and installation inspection; share the event/prepare closure and fence cancellation under the firewall lock. Reuse unchanged profiles in the same engine process while still requiring fresh runtime and exit-IP checks. Manual Reload and engine changes force loading. Record monotonic spans to show concurrency.

- Load changed protected profiles once behind PF and reuse unchanged profiles in the same engine process; overlap exit-IP verification with mandatory installation/profile/TUN/DNS checks. Use a small blocking barrier before one probe-policy installation, retain old-flow cleanup, fence late results, and show approved-IP/readiness progress without opening early. Keep watchdog inspection off the supervisor's main executor. Exact-build VM qualification is tracked separately.

- Reduce redundant protected recheck work: prepare streams confirmed blocking, supervisor events avoid a second core close request, and unchanged protected DNS is retained. Add per-stage timing while keeping fresh verification and stale-approval protection.

- Detect lock/unlock, login/logout, user switching and display sleep/wake in the root supervisor, independently of the GUI. Revoke old protected approvals and close PF before rechecking; keep Direct open. Re-establish the barrier on wake/cancelled sleep and preserve the sleep hold across session events.

- Enable Rule/Global through real profile validation, private exit-IP verification and the saved allowlist. Empty or mismatched allowlists remain blocked.
- Load an independent saved PF boot policy and monitor PF, launchd registrations and IPv6 policy; show their health and last-check timers on the dashboard.
- Permit installed-app controls without administrator prompts after setup, using the installer-pinned app signature. Keep root-only traffic approval separate.
- Require confirmed PF closure before protected service actions, show progress immediately, and reject stale Allowed displays. Direct selection releases IPv4 before TUN/DNS teardown; normal Direct events check the IP without blocking or allowlist approval.
- Use proxied encrypted public DNS in both Rule and Global, while retaining private MagicDNS and explicit encrypted bootstrap.
- Follow native Tailscale connectivity automatically, repair relay recovery, and report a stopped provider as a failure only when the tailnet is expected.
- Use Dashboard/Settings tabs, stable layout, consistent service typography, compact Monitoring controls, menu shortcuts and the Finder app icon in the Dock. Retain the colored live menu indicators and triggering blocked IP.
- Record exact-build installed tests in [VM acceptance evidence](Tests/ReleaseEvidence/MIMO_NORMAL_RELEASE_ACCEPTANCE.md). Early traffic before the independent PF loader, actual macOS sleep/wake, peer UDP and simultaneous logged-in GUI sessions are not qualified. The user confirms physical mode/Quit shortcuts and sequential account sign-in checks. The final release replaces the earlier 1.0 preview.

## 1.0 — 2026-11-18 (preview)

First Mimo release, with a new source repository and release history.

- Apple silicon and IPv4-only networking; IPv6 stays disabled while installed and its saved service flags are restored on uninstall.
- Compact native dashboard, Settings, menu-bar routing state, login-item control, Refresh now and background-service lifecycle controls.
- Pinned mihomo 1.19.34 dependency, independent supervisor, private profile delivery, exit-IP validation and fail-closed preparation.
- Separate `jxz345/tap/mimo` cask with checksum/signature checks, runtime cleanup and retained settings/Keychain credentials.
- **Preview:** Direct works; Rule/Global activation remains blocked pending protected-routing qualification. Intermittent relay, real sleep/wake and live UI acceptance remain outstanding.

The earlier Exit IP Monitor history remains in https://github.com/jxz345/exit-ip-widget.
