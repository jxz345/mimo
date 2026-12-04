import Darwin
import Foundation

final class Records: @unchecked Sendable {
    private let lock = NSLock()
    private var rows: [[String: String]] = []
    func add(_ event: String, _ fields: [String: String]) {
        lock.withLock { rows.append(fields.merging(["event": event]) { _, new in new }) }
    }
    func snapshot() -> [[String: String]] { lock.withLock { rows } }
}

// Only the sink is substituted; transport, controller subscriber and sanitizers are production sources.
enum RuntimeLog {
    static let shared = Sink()
    struct Sink: Sendable { func info(_ event: String, fields: [String: String]) {} }
}

@main enum DiagnosticProbe {
    static func main() async throws {
        let args = CommandLine.arguments
        let records = Records()
        let capture = MimoEngineDiagnostics(path: args[2], emit: { records.add($0, $1) })
        let id = capture.begin(["provider": "ipWhois", "lookup": "fixture"])
        var outcome = "stream"
        if args[1] == "request" {
            let process = Process(), pipe = Pipe()
            process.executableURL = URL(fileURLWithPath: "/usr/sbin/sysctl")
            process.arguments = ["-n", "hw.model"]; process.standardOutput = pipe
            try process.run(); let model = pipe.fileHandleForReading.readDataToEndOfFile(); process.waitUntilExit()
            guard String(decoding: model, as: UTF8.self).hasPrefix("VirtualMac") else { fatalError("VM only") }
            try await Task.sleep(for: .milliseconds(250))
            let session = try MimoLookupSession.make(probePassword: String(repeating: "a", count: 64),
                probePort: Int(args[3])!, family: .ipv4, diagnostics: { records.add($0, $1) })
            do {
                _ = try await PublicIPLookupClient(session: session).lookup(configuration: .init(provider: .ipWhois, ipinfoToken: nil, family: .ipv4))
                outcome = "succeeded"
            } catch { outcome = "failed" }
            session.invalidateAndCancel()
        } else {
            try await Task.sleep(for: .seconds(1))
        }
        capture.end(id)
        try await Task.sleep(for: .milliseconds(2300))
        capture.stop()
        try await Task.sleep(for: .milliseconds(300))
        let data = try JSONSerialization.data(withJSONObject: ["outcome": outcome, "events": records.snapshot()], options: [.sortedKeys])
        print(String(decoding: data, as: UTF8.self))
    }
}
