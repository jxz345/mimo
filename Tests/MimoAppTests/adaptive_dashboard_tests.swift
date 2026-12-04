import AppKit
import SwiftUI

/// Real view/window layout with injected display work areas and an inert monitor.
/// Does not connect to or change the host or VM's installed services.
@MainActor
enum AdaptiveDashboardTests {
    static func run(output: URL) async throws {
        var requests = 0
        let monitor = PublicIPMonitor(subscribe: { _ in requests += 1; return {} },
            readStatus: { _, _, _ in requests += 1; throw NSError(domain: "Unexpected RPC", code: 1) },
            readDeactivation: { false })
        var state = fixture(); monitor.receive(state)
        let nav = MimoSettingsNavigation.shared
        nav.tab = .dashboard; nav.section = .general
        defer { nav.tab = .dashboard; nav.section = .general }
        var area = NSRect(x: 0, y: 0, width: 2560, height: 1400)
        let frameName = "MimoAdaptiveTest-\(UUID().uuidString)"
        let controller = DashboardWindowController(frameAutosaveName: frameName, visibleFrame: { area })
        controller.show(monitor: monitor)
        let window = controller.window!
        defer { window.close(); NSWindow.removeFrame(usingName: frameName) }
        var records: [[String: Any]] = []
        func record(_ name: String) throws {
            let size = window.contentRect(forFrameRect: window.frame).size
            records.append(["case": name, "width": size.width, "height": size.height,
                "idealHeight": controller.idealContentHeight, "screenWidth": area.width, "screenHeight": area.height])
            try JSONSerialization.data(withJSONObject: records, options: [.prettyPrinted, .sortedKeys])
                .write(to: output.appendingPathComponent("adaptive-dashboard.json"))
            print("PASS \(records.count)/8: \(name) · \(size.width) × \(size.height), content \(controller.idealContentHeight)")
        }
        func checkFit() {
            CredentialAppTests.require(window.frame.width <= floor(area.width * 0.9) + 1 &&
                window.frame.height <= floor(area.height * 0.85) + 1, "Window must leave screen space around it")
            CredentialAppTests.require(area.contains(window.frame), "Entire window \(window.frame) must remain within the work area \(area)")
            let content = window.contentRect(forFrameRect: window.frame)
            CredentialAppTests.require(controller.idealContentHeight > 400 && content.height <= controller.idealContentHeight + 1,
                "Automatic sizing must remove empty space beneath the cards")
        }
        try await settle(window); checkFit()
        try snapshot(window, output.appendingPathComponent("large.png")); try record("large-content-fit")
        let large = window.contentRect(forFrameRect: window.frame).size

        area = NSRect(x: 0, y: 0, width: 1366, height: 700)
        controller.fitDashboard(); try await settle(window); checkFit()
        CredentialAppTests.require(window.contentRect(forFrameRect: window.frame).height < controller.idealContentHeight,
            "Small displays must scroll instead of filling the screen")
        try snapshot(window, output.appendingPathComponent("small.png")); try record("small-scroll")

        area = NSRect(x: 0, y: 0, width: 1440, height: 840)
        controller.fitDashboard(); try await settle(window); checkFit(); try record("medium-fit")

        area = NSRect(x: 0, y: 0, width: 800, height: 550)
        controller.fitDashboard(); try await settle(window); checkFit()
        CredentialAppTests.require(window.contentMinSize.width <= 720, "The old minimum must not overflow a narrow screen")
        try snapshot(window, output.appendingPathComponent("narrow.png")); try record("narrow-wrapped-controls")

        // Inject a changed work-area size. AppKit enforces visibility on real
        // displays, so a nonexistent negative-origin monitor is not simulated.
        area = NSRect(x: 0, y: 0, width: 2560, height: 1400)
        controller.windowDidChangeScreen(Notification(name: NSWindow.didChangeScreenNotification, object: window))
        try await settle(window); checkFit()
        CredentialAppTests.require(window.contentRect(forFrameRect: window.frame).size == large,
            "Moving back to a large screen must restore the content fit")
        try record("display-change-restores-fit")

        let stable = window.frame
        var navigationMS: [Double] = []
        for phase in [MimoAccessPhase.active, .checking, .blocked, .active] {
            state.routing?.phase = phase
            state.routing?.reason = phase == .blocked ? "Exit IP 192.0.2.10 is not on the allowed list. Review Allowed IPs or choose Direct." : "Exit IP approved."
            monitor.receive(state)
            for section in MimoSettingsSection.allCases {
                let start = ProcessInfo.processInfo.systemUptime
                nav.section = section; nav.tab = .settings; try await settle(window, turns: 1)
                nav.tab = .dashboard; try await settle(window, turns: 1)
                navigationMS.append((ProcessInfo.processInfo.systemUptime - start) * 1000)
                CredentialAppTests.require(window.frame == stable, "Status delivery and hidden Settings must not resize the dashboard")
            }
        }
        // Observe beyond the service freshness boundary, without a real monitor.
        try await Task.sleep(for: .seconds(35)); try await settle(window)
        CredentialAppTests.require(window.frame == stable && requests == 0, "Health aging must not resize or request network checks")
        try JSONSerialization.data(withJSONObject: navigationMS).write(to: output.appendingPathComponent("navigation-ms.json"))
        try record("status-settings-health-stable-no-rpc")

        let legacyName = frameName + "-legacy"
        window.setContentSize(NSSize(width: 1040, height: 800)); window.saveFrame(usingName: legacyName)
        let restored = DashboardWindowController(frameAutosaveName: legacyName, visibleFrame: { area })
        restored.show(monitor: monitor); try await settle(restored.window!)
        CredentialAppTests.require(restored.window!.contentRect(forFrameRect: restored.window!.frame).height <= restored.idealContentHeight + 1,
            "Saved legacy 800-point windows must shrink to content")
        restored.window?.close(); NSWindow.removeFrame(usingName: legacyName)
        controller.fitDashboard(); try await settle(window); try record("saved-oversized-window")

        controller.windowWillStartLiveResize(Notification(name: NSWindow.willStartLiveResizeNotification, object: window))
        window.setContentSize(NSSize(width: 1040, height: 580))
        controller.windowDidEndLiveResize(Notification(name: NSWindow.didEndLiveResizeNotification, object: window))
        try await settle(window)
        CredentialAppTests.require(window.contentRect(forFrameRect: window.frame).height == 580, "Respect deliberate resizing for this open window")
        window.close(); controller.show(monitor: monitor); try await settle(window); checkFit()
        CredentialAppTests.require(window.contentRect(forFrameRect: window.frame).size == large, "Reopening should fit content again")
        try record("manual-resize-and-reopen")
        CredentialAppTests.require(requests == 0, "All layout cases must perform zero service/network requests")
    }

    private static func settle(_ window: NSWindow, turns: Int = 5) async throws {
        for _ in 0..<turns {
            window.contentView?.layoutSubtreeIfNeeded(); window.displayIfNeeded()
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    private static func snapshot(_ window: NSWindow, _ path: URL) throws {
        let host = window.contentView!
        guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { fatalError("Missing image") }
        host.cacheDisplay(in: host.bounds, to: bitmap)
        let image = NSImage(size: host.bounds.size)
        image.lockFocus()
        NSColor.windowBackgroundColor.setFill(); host.bounds.fill()
        bitmap.draw(in: host.bounds)
        image.unlockFocus()
        let opaque = NSBitmapImageRep(data: image.tiffRepresentation!)!
        try opaque.representation(using: .png, properties: [:])!.write(to: path)
    }

    private static func fixture() -> DaemonState {
        var settings = MachineSettings(); settings.allowlist = .init(addresses: ["192.0.2.10"])
        var preferences = UserPresentationPreferences(); preferences.imported = true
        var state = DaemonState(instanceID: UUID(), build: "Adaptive layout fixture", initialized: true, revision: 1,
            settings: settings, presentation: preferences,
            snapshot: MimoSnapshot(ipAddress: "192.0.2.10", countryCode: "SG", countryName: "Singapore", provider: .ipWhois, checkedAt: .now),
            status: .ready, indicators: MonitorIndicatorState(), authorizationState: .allowed,
            providerHealth: [:], budget: LookupBudget(), nextProvider: .ipWhois, cooldowns: [:], hasIPinfoToken: false)
        var routing = MimoRoutingState()
        routing.configuration.proxy = MimoProxy(ClashProxySettings(name: "Example proxy", type: .socks5, server: "192.0.2.20", port: 1080))
        routing.configuration.mode = .rule; routing.effectiveMode = .rule; routing.phase = .active
        routing.reason = "Exit IP approved."; routing.observedIP = .init(address: "192.0.2.10", checkedAt: .now)
        routing.infrastructure = .init(pf: .healthy, launchd: .healthy, checkedAt: .now)
        routing.heartbeatHealth = .healthy; routing.heartbeatCheckedAt = .now
        routing.services = MimoServiceID.allCases.map { .init(id: $0, health: .running, transport: "Local service", checkedAt: .now) }
        state.routing = routing
        return state
    }
}
