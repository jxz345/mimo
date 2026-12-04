# Mimo 3.3 release checks

Release target: **3.3, build 16**. The change is limited to adaptive dashboard
layout and release identity. The engine, profile, proxy admission, firewall and
installer behavior remain the build-15 implementations.

## Completed before packaging

[Native layout evidence](../Tests/MimoAppTests/Evidence/adaptive-dashboard-2026-12-04/README.md):
**8/8 local + 8/8 mimo-vm** cases passed, with real SwiftUI/AppKit windows and
synthetic monitor state. Covers content fit, small/narrow work areas, resizing,
saved oversized frames, Settings/status stability and zero service requests.
Shared tests: **259/259 passed**. Unsigned app build passed. No unrelated historical
network suites were rerun. Physical monitor hot-plugging was not performed.

## Release checks — four planned

| # | Check | Location | Status |
| --- | --- | --- | --- |
| 1 | Signed ZIP/package identity, checksums, sealed app, unchanged engine and archive privacy | Local artifacts | Passed: 3.3/build16, ZIP/pkg/manifest checksums and deep signature; pinned engine matches build 15 |
| 2 | Publish immutable GitHub tag/assets and verify uploaded manifest | GitHub | Pending |
| 3 | Publish cask version 3.3 with build-16 URL and exact ZIP SHA | Homebrew tap | Pending |
| 4 | Upgrade the published Brew cask, verify installed roles/identity and restore working ProxySocks5 in Rule | mimo-vm | Pending |

Delta's installed Mimo and network configuration remain untouched. Runtime
installation checks run only in mimo-vm. No installer logic changed; the build-15
uninstall/reinstall qualification remains applicable, while this release checks
the new published upgrade path and its terminal health.
