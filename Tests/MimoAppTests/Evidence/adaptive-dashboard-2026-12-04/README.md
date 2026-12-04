# Adaptive dashboard — 4 December 2026

GUI validation after 3.2 build 15, included in 3.3 build 16. These layout tests
preceded release packaging; release artifact/install checks are recorded separately.
Delta's installed app and both machines' service/network settings were untouched.
Temporary test executables on mimo-vm were removed after collecting these results.

## Reproduction before the fix

Instrumented the existing dashboard's natural cards/toolbar/footer height without
changing window sizing. Its default content height was 800 points and its measured
requirement was 681: **119 points unused**. The regression assertion
`Default window must not leave empty space below the cards` failed. See
[`before.json`](before.json). Instrumentation was added before changing sizing.

## Results

**8/8 local and 8/8 mimo-vm cases passed**, using the real DashboardView and
DashboardWindowController with synthetic monitor state and injected screen work
areas. These are GUI layout tests, not a new installed-network qualification.
Shared suite: **259/259 passed**. Unsigned macOS app build: **passed**.

| Case | Result on both machines |
| --- | --- |
| Large work area, 2560×1400 | 1040×681 content; no unused height |
| Small work area, 1366×700 | 1040×563; content scrolls, toolbar/footer remain visible |
| Medium work area, 1440×840 | 1040×681; content fits |
| Narrow work area, 800×550 | 720×435; toolbar wraps and cards stack/scroll |
| Work area changes back to large | Returns to 1040×681 |
| Active/checking/blocked/active and all six Settings sections | 48 tab changes; frame stays stable; zero injected service requests; 35-second health-aging observation |
| Saved legacy 1040×800 window | Reopens at measured content height |
| Manual resize, close and reopen | Respects 1040×580 while open, then returns to measured fit |

The cap applies to the entire frame, including the title bar: 90% of usable width
and 85% of usable height. Values in the table exclude the title bar. Screenshots
are cached native view renders; window-backdrop/material compositing is not part
of this capture. Both columns align at the bottom in the large render.

[`local.json`](local.json) and [`vm.json`](vm.json) contain final measurements.
The event summaries contain only fixture GUI events; no lookup, gate or routing
events were observed. An early harness attempt used a nonexistent negative-origin
monitor; AppKit constrained its window to a real display. The final harness changes
the injected work-area size on an existing display instead. Physical multi-monitor
hot-plugging was not performed.

## Reproduce

From the repository root, compile and run only this targeted group:

```bash
mkdir -p .build/adaptive-dashboard
xcrun swiftc -swift-version 6 -parse-as-library -D MIMO_TEST_HOST \
  Sources/MimoShared/*.swift Sources/MimoCore/*.swift Sources/MimoApp/*.swift \
  Tests/MimoAppTests/*.swift -o .build/adaptive-dashboard/controls
MIMO_TEST_APP_GROUP=group.com.mimo.tests.adaptive \
MIMO_LOG_DIRECTORY="$PWD/.build/adaptive-dashboard/results/logs" \
  .build/adaptive-dashboard/controls .build/adaptive-dashboard/results --adaptive-dashboard-only
```

Run in a logged-in graphical macOS session. This opens fixture windows but does
not start a monitor subscription or call installed services. The same binary and
command were run in mimo-vm under its logged-in test user. No previously qualified
network failure suites were rerun.
