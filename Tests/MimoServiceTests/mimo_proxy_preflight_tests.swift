import Foundation

enum MimoProxyPreflightTests {
    private static func require(_ passed: Bool, _ message: String) {
        if !passed { fatalError(message) }
    }
    @MainActor static func run(_ root: URL) async throws {
        let directory = root.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = try FilePreferenceStorage(url: directory.appendingPathComponent("state.plist"))
        let original = MimoSavedProxy(id: UUID(), proxy: .init(.init(name: "Original", type: .socks5, server: "192.0.2.1", port: 1080, username: "test")), hasPassword: true)
        let candidate = MimoSavedProxy(id: UUID(), proxy: .init(.init(name: "Candidate", type: .socks5, server: "192.0.2.2", port: 1080, username: "test")), hasPassword: true)
        var config = MimoConfiguration(); config.proxies = [original, candidate]; config.activeProxyID = original.id
        config = try config.validated()
        try storage.update(["service.settings": JSONEncoder().encode(MachineSettings(preferences: .init(refreshInterval: .never))),
                            "service.routing": JSONEncoder().encode(config), "service.revision": 1,
                            MimoLocalSettings.passwordsKey: JSONEncoder().encode([original.id: "original-secret", candidate.id: "candidate-secret"])])
        let probe = Probe(), client = Client()
        let service = try DaemonService(storage: storage, observeSystem: false, credentials: Credentials(), client: client,
            proxyTest: { settings, cancel, _ in try await probe.run(settings, cancel) }, authorize: { _ in true })
        defer { service.stop() }
        func request(_ command: DaemonCommand) -> DaemonRequest {
            var value = DaemonRequest(command); value.expectedRevision = service.state(for: 501).revision; return value
        }
        let before = try Data(contentsOf: directory.appendingPathComponent("state.plist"))
        var select = request(.selectProxy); select.proxyID = candidate.id
        probe.failure = .proxyAuthentication
        let denied = await service.handle(select, uid: 501)
        require(denied.failure == .proxyAuthentication, "bad password is returned as proxy authentication")
        require(service.state(for: 501).routing?.configuration.activeProxyID == original.id, "failed switch retains active proxy")
        require(try Data(contentsOf: directory.appendingPathComponent("state.plist")) == before, "failed switch does not persist credentials or revision")
        require(await client.count == 0, "failed preflight must not spend IP-provider quota")
        probe.failure = nil
        require(await service.handle(select, uid: 501).failure == nil, "accepted switch commits")
        require(service.state(for: 502).routing?.configuration.activeProxyID == candidate.id, "selection shared across users")
        let revision = service.state(for: 501).revision
        var edit = request(.saveProxy); edit.proxyID = candidate.id; edit.proxy = candidate.proxy; edit.proxyPassword = "wrong-new-secret"
        probe.failure = .proxyAuthentication
        require(await service.handle(edit, uid: 501).failure == .proxyAuthentication, "active password edit is tested")
        require(service.state(for: 501).revision == revision, "rejected edit keeps revision")
        require(try MimoLocalSettings.passwords(in: storage)[candidate.id] == "candidate-secret", "rejected edit keeps working secret")
        var inactive = request(.saveProxy); inactive.proxyID = original.id; inactive.proxy = original.proxy; inactive.proxyPassword = "inactive-secret"
        let calls = probe.calls
        require(await service.handle(inactive, uid: 501).failure == nil && probe.calls == calls, "inactive edits do not dial")
        probe.failure = nil; probe.hold = true
        select = request(.selectProxy); select.proxyID = original.id
        let switching = Task { await service.handle(select, uid: 501) }
        while !probe.started { await Task.yield() }
        var direct = request(.configureRouting); direct.requestedMode = .direct
        let release = await service.handle(direct, uid: 502)
        let cancelled = await switching.value
        require(cancelled.controlOutcome == .cancelled, "Direct cancels an in-flight test")
        require(release.failure == nil, "Direct completes after cancellation")
        require(service.state(for: 501).routing?.configuration.activeProxyID == candidate.id, "cancelled switch does not commit later")
        let wire = String(decoding: try JSONEncoder().encode(service.state(for: 502)), as: UTF8.self)
        require(!wire.contains("secret"), "no secrets in public state")
        print("PASS: proxy rejection, unchanged storage/quota, successful selection, active/inactive edits, multi-user Direct cancellation and redaction")
    }

    @MainActor private final class Probe {
        var failure: DaemonFailure?, calls = 0, hold = false, started = false
        func run(_ proxy: ClashProxySettings, _ cancellation: MimoGateRequest) async throws {
            calls += 1
            if hold {
                started = true
                while !cancellation.isCancelled { try await Task.sleep(for: .milliseconds(5)) }
                throw CancellationError()
            }
            if let failure { throw failure }
        }
    }
    private struct Credentials: CredentialBackend {
        func read(account: String) throws -> String? { nil }
        func save(_ value: String, account: String) throws {}
        func delete(account: String) throws {}
    }
    private actor Client: PublicIPLookupClientProtocol {
        var count = 0
        func lookup(configuration: LookupConfiguration) async throws -> MimoSnapshot {
            count += 1
            return .init(ipAddress: "192.0.2.10", countryCode: "SG", countryName: "Singapore", provider: configuration.provider)
        }
        func confirmCountryChange(primaryProvider: ProviderID, ipinfoToken: String?) async throws -> MimoSnapshot {
            try await lookup(configuration: .init(provider: primaryProvider, ipinfoToken: ipinfoToken))
        }
    }
}
