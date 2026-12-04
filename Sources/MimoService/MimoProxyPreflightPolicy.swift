import Foundation

/// A blocked-mode test borrows only one runtime-group TCP endpoint at a time.
/// Incoming/native VPN rules remain intact. Cleanup uses mutation ownership:
/// a newer close, Direct release or repair must never be overwritten.
final class MimoProxyPreflightPolicy {
    private let directory = MimoRuntime.directory
    private let cancellation: MimoGateRequest
    private let group: UInt32
    private let state: String
    private let original: String
    private var epoch: String
    private var borrowed = false

    init(group: UInt32, cancellation: MimoGateRequest) throws {
        self.group = group
        self.cancellation = cancellation
        let values = try MimoFirewallLock.read {
            let state = try String(contentsOf: MimoRuntime.directory.appendingPathComponent("gate.state"), encoding: .utf8)
            let epoch = try String(contentsOf: MimoRuntime.directory.appendingPathComponent("pf-mutation.epoch"), encoding: .utf8)
            let expected = try String(contentsOf: MimoRuntime.directory.appendingPathComponent("guard.expected"), encoding: .utf8)
            guard ["active", "direct", "released", "blocked"].contains(state) else { throw DaemonFailure.proxyTestBusy }
            if state == "blocked" {
                let live = BoundedProcess.run("/sbin/pfctl", ["-a", MimoFirewallPolicy.anchor, "-sr"])
                guard live.status == 0, live.text == expected,
                      expected.hasSuffix("block drop out quick all label \"mimo:transition:deny\"\n") else {
                    throw DaemonFailure.proxyTestBusy
                }
            }
            return (state, epoch, expected)
        }
        (state, epoch, original) = values
    }

    func check() throws {
        guard !cancellation.isCancelled else { throw CancellationError() }
        guard try current(),
              !FileManager.default.fileExists(atPath: directory.appendingPathComponent("maintenance").path),
              !FileManager.default.fileExists(atPath: directory.appendingPathComponent("infrastructure-repair").path) else {
            throw DaemonFailure.proxyTestBusy
        }
    }

    func permit(address: String, port: Int) throws {
        try check()
        guard state == "blocked" else { return }
        guard IPAddressValidator.normalize(address) == address, !address.contains(":"),
              (1...65535).contains(port), group != UInt32.max else { throw DaemonFailure.invalidRequest }
        let rules = "pass out quick inet proto tcp from any to \(address) port \(port) group \(group) no state label \"mimo:preflight:proxy\"\n" + original
        try MimoFirewallLock.mutate(admitting: { try self.check() }) {
            // Capture ownership even if pfctl fails so finally can undo our write.
            self.epoch = try self.read("pf-mutation.epoch")
            self.borrowed = true
            try self.load(rules)
        }
    }

    func restore() throws {
        guard borrowed else { return }
        try MimoFirewallLock.mutateIfNeeded(when: { try self.current() }) {
            self.epoch = try self.read("pf-mutation.epoch")
            try self.load(self.original)
        }
        borrowed = false
    }

    private func current() throws -> Bool {
        try read("gate.state") == state && read("pf-mutation.epoch") == epoch
    }
    private func read(_ name: String) throws -> String {
        try String(contentsOf: directory.appendingPathComponent(name), encoding: .utf8)
    }
    private func load(_ rules: String) throws {
        let result = BoundedProcess.run("/sbin/pfctl", ["-a", MimoFirewallPolicy.anchor, "-f", "-"], timeout: 3, input: Data(rules.utf8))
        guard result.status == 0 else { throw DaemonFailure.proxyTestBusy }
        let live = BoundedProcess.run("/sbin/pfctl", ["-a", MimoFirewallPolicy.anchor, "-sr"])
        guard live.status == 0 else { throw DaemonFailure.proxyTestBusy }
        // Normalize only pfctl's optional equality spelling on our first rule;
        // every pre-existing rule must remain byte-identical.
        if rules == original {
            guard live.text == original else { throw DaemonFailure.proxyTestBusy }
        } else {
            let parts = live.text.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false)
            guard parts.count == 2, String(parts[1]) == original,
                  parts[0].replacingOccurrences(of: " port = ", with: " port ")
                    .replacingOccurrences(of: " group = ", with: " group ") == rules.split(separator: "\n", maxSplits: 1)[0] else {
                throw DaemonFailure.proxyTestBusy
            }
        }
        let path = directory.appendingPathComponent("guard.expected")
        try Data(live.text.utf8).write(to: path, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: path.path)
    }
}
