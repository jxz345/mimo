import Foundation

/// Regression oracle: a completed close must not certify a later probe grant.
/// Uses the production request queue; simulated permission isolates its receipt
/// lifetime from PF. Exits 1 on the unfixed bug, after recording the control.
final class Permission: @unchecked Sendable {
    private let lock = NSLock()
    private var probe = false
    private var closes = 0
    func close() -> Bool { lock.withLock { closes += 1; probe = false; return true } }
    func grantProbe() { lock.withLock { probe = true } }
    var snapshot: (probe: Bool, closes: Int) { lock.withLock { (probe, closes) } }
}

@main enum GateReceiptReproduction {
    static func main() async throws {
        let gate = MimoApplicationGate(), permission = Permission()
        let first = gate.request { _ in permission.close() }
        _ = try await gate.confirm(first)
        permission.grantProbe()
        let second = gate.request { _ in permission.close() }
        let claimedClosed = try await gate.confirm(second)
        let failedState = permission.snapshot
        let fresh = gate.request(replacing: true) { _ in permission.close() }
        _ = try await gate.confirm(fresh)
        let control = permission.snapshot
        let passed = !failedState.probe && failedState.closes == 2
        let report: [String: Any] = [
            "required_invariant_passed": passed,
            "token_reused_after_probe_grant": first === second,
            "reported_closed": claimedClosed,
            "probe_permission_retained": failedState.probe,
            "physical_close_calls": failedState.closes,
            "fresh_request_control_closed": !control.probe,
            "fresh_request_control_close_calls": control.closes,
        ]
        print(String(decoding: try JSONSerialization.data(withJSONObject: report, options: [.sortedKeys]), as: UTF8.self))
        exit(passed ? 0 : 1)
    }
}
