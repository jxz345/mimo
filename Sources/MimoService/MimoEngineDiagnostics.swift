import Darwin
import Foundation

/// One read-only controller subscription per core, independent of routing work.
/// Silent engine stdout remains silent. Raw messages never reach disk or diagnostics.
final class MimoEngineDiagnostics: @unchecked Sendable {
    typealias Emit = @Sendable (String, [String: String]) -> Void
    private struct Window {
        let fields: [String: String]
        var count = 0
        var dropped = 0
    }
    private let lock = NSLock()
    private let queue = DispatchQueue(label: "com.mimo.probe-diagnostics", qos: .utility)
    private let path: String
    private let emit: Emit
    private var running = false
    private var stopping = false
    private var windows: [UUID: Window] = [:]

    init(path: String = MimoRuntime.controller.path, emit: @escaping Emit = { RuntimeLog.shared.info($0, fields: $1) }) {
        self.path = path; self.emit = emit
    }

    func start() {
        let launch = lock.withLock { () -> Bool in
            guard !running else { return false }
            running = true; stopping = false
            return true
        }
        if launch { queue.async { [self] in readStream() } }
    }

    func stop() { lock.withLock { stopping = true; windows.removeAll() } }

    func begin(_ fields: [String: String]) -> UUID {
        let id = UUID()
        lock.withLock {
            // Bound even abandoned/cancelled callers; the normal coordinator is serial.
            if windows.count >= 4 { windows.removeAll() }
            windows[id] = Window(fields: fields)
        }
        start()
        return id
    }

    func end(_ id: UUID) {
        // Engine warnings may reach the stream just after URLSession reports closure.
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 2) { [self] in
            guard let window = lock.withLock({ windows.removeValue(forKey: id) }) else { return }
            var fields = window.fields
            fields["warnings"] = String(window.count); fields["dropped"] = String(window.dropped)
            fields["coverage"] = "best_effort_provider_window"
            emit("mimo_probe_engine_summary", fields)
        }
    }

    private func consume(_ line: Data) {
        guard let diagnostic = LookupTransportDiagnostics.engineWarning(line) else { return }
        let reports: [[String: String]] = lock.withLock {
            var reports: [[String: String]] = []
            for id in Array(windows.keys) {
                guard var window = windows[id], window.fields["provider"] == diagnostic["provider"] else { continue }
                if window.count < 8 {
                    window.count += 1
                    reports.append(window.fields.merging(diagnostic) { _, new in new })
                } else { window.dropped += 1 }
                windows[id] = window
            }
            return reports
        }
        for report in reports { emit("mimo_probe_engine_warning", report) }
    }

    private func readStream() {
        defer { lock.withLock { running = false } }
        var outcome = "unavailable", status: Int32 = 0
        defer { emit("mimo_probe_engine_stream", ["state": outcome, "errno": String(status)]) }
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let bytes = Array(path.utf8) + [UInt8(0)]
        guard bytes.count <= MemoryLayout.size(ofValue: address.sun_path) else { status = ENAMETOOLONG; return }
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: bytes) }
        address.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
        let addressLength = socklen_t(address.sun_len)
        let descriptor = socket(AF_UNIX, SOCK_STREAM, 0)
        guard descriptor >= 0 else { status = errno; return }
        defer { close(descriptor) }
        _ = fcntl(descriptor, F_SETFD, FD_CLOEXEC)
        _ = fcntl(descriptor, F_SETFL, O_NONBLOCK)
        var enabled: Int32 = 1
        _ = setsockopt(descriptor, SOL_SOCKET, SO_NOSIGPIPE, &enabled, socklen_t(MemoryLayout<Int32>.size))
        let connected = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(descriptor, $0, addressLength) }
        }
        guard connected == 0 else { status = errno; return }
        // HTTP/1.0 requests receive an unchunked, close-delimited stream from Go's server.
        let request = Data("GET /logs?level=warning HTTP/1.0\r\nHost: localhost\r\n\r\n".utf8)
        let written = request.withUnsafeBytes { write(descriptor, $0.baseAddress!, $0.count) }
        guard written == request.count else { status = errno; return }
        emit("mimo_probe_engine_stream", ["state": "connected", "coverage": "best_effort"])
        var buffer = Data(), header = true, firstLine = true, headerBytes = 0, discarding = false
        var input = [UInt8](repeating: 0, count: 4096)
        while !lock.withLock({ stopping }) {
            var pollFD = pollfd(fd: descriptor, events: Int16(POLLIN), revents: 0)
            let result = poll(&pollFD, 1, 200)
            if result < 0 { if errno == EINTR { continue }; status = errno; return }
            if result == 0 { continue }
            let count = read(descriptor, &input, input.count)
            if count == 0 { outcome = "closed"; return }
            if count < 0 { if errno == EAGAIN || errno == EINTR { continue }; status = errno; return }
            for byte in input.prefix(count) {
                if header {
                    headerBytes += 1
                    guard headerBytes <= 8192 else { outcome = "invalid_response"; return }
                }
                if byte == 10 {
                    if header {
                        if firstLine {
                            firstLine = false
                            guard String(decoding: buffer, as: UTF8.self).hasPrefix("HTTP/1.0 200 ") else {
                                outcome = "invalid_response"; return
                            }
                        }
                        if buffer == Data([13]) || buffer.isEmpty { header = false }
                    } else if !discarding { consume(buffer) }
                    buffer.removeAll(keepingCapacity: true); discarding = false
                } else if !discarding {
                    if buffer.count < 32768 { buffer.append(byte) }
                    else { buffer.removeAll(keepingCapacity: true); discarding = true }
                }
            }
        }
        outcome = "stopped"
    }
}
