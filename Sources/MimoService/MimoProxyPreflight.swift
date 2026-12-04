import Darwin
import Foundation
import SystemConfiguration

/// One core-owned test, on the native route, before persisting a new selection.
/// Its only outbound payload is the proxy handshake (plus bounded bootstrap DoH
/// for a hostname). No IP-provider request, TLS handshake or profile reload.
enum MimoProxyPreflight {
    static func run(_ proxy: ClashProxySettings, cancellation: MimoGateRequest,
                    check: () throws -> Void, permit: (String, Int) throws -> Void,
                    status: (String, Int) -> Void) throws {
        let native = try nativeInterface(for: IPAddressValidator.normalize(proxy.server))
        let address: String
        if let literal = IPAddressValidator.normalize(proxy.server) {
            guard !literal.contains(":") else { throw DaemonFailure.proxyDNS }
            address = literal
        } else {
            try check()
            try permit(MimoFirewallPolicy.bootstrapResolver, 443)
            var url = URLComponents(string: "https://1.1.1.1/dns-query")!
            url.queryItems = [.init(name: "name", value: proxy.server), .init(name: "type", value: "A")]
            let result = BoundedProcess.run("/usr/bin/curl", ["--disable", "--silent", "--fail", "--noproxy", "*",
                "--interface", native, "--connect-timeout", "3", "--max-time", "5",
                "--header", "Accept: application/dns-json", url.url!.absoluteString], timeout: 6)
            try check()
            guard result.status == 0, let data = result.text.data(using: .utf8),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let answers = json["Answer"] as? [[String: Any]],
                  let value = answers.compactMap({ $0["type"] as? Int == 1 ? $0["data"] as? String : nil })
                    .compactMap(IPAddressValidator.normalize).first(where: { !$0.contains(":") }) else { throw DaemonFailure.proxyDNS }
            address = value
        }
        try check()
        try permit(address, proxy.port)
        let interface = try nativeInterface(for: address)
        let socket = try Socket(address: address, port: proxy.port, interface: interface, cancellation: cancellation, check: check)
        defer { socket.close() }
        try MimoProxyHandshake.run(proxy, read: { try socket.read($0, check: check) },
                                  write: { try socket.write($0, check: check) }, status: status)
        try check()
    }

    private static func nativeInterface(for address: String?) throws -> String {
        if let address {
            let route = BoundedProcess.run("/sbin/route", ["-n", "get", address])
            if route.status == 0, let line = route.text.split(separator: "\n").first(where: { $0.contains("interface:") }),
               let name = line.split(separator: ":", maxSplits: 1).last?.trimmingCharacters(in: .whitespaces),
               name != MihomoProfile.tunnelDevice, if_nametoindex(name) != 0 { return name }
        }
        guard let store = SCDynamicStoreCreate(nil, "MimoProxyPreflight" as CFString, nil, nil),
              let value = SCDynamicStoreCopyValue(store, "State:/Network/Global/IPv4" as CFString) as? [String: Any],
              let name = value["PrimaryInterface"] as? String,
              name != MihomoProfile.tunnelDevice, if_nametoindex(name) != 0 else { throw DaemonFailure.proxyNetwork }
        return name
    }

    private final class Socket {
        private var fd: Int32
        private let deadline = ContinuousClock.now.advanced(by: .seconds(5))
        private let cancellation: MimoGateRequest

        init(address: String, port: Int, interface: String, cancellation: MimoGateRequest, check: () throws -> Void) throws {
            self.cancellation = cancellation
            fd = Darwin.socket(AF_INET, SOCK_STREAM, IPPROTO_TCP)
            guard fd >= 0 else { throw DaemonFailure.proxyNetwork }
            do {
                var index = if_nametoindex(interface), one: Int32 = 1
                guard index != 0,
                      setsockopt(fd, IPPROTO_IP, IP_BOUND_IF, &index, socklen_t(MemoryLayout.size(ofValue: index))) == 0,
                      setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &one, socklen_t(MemoryLayout.size(ofValue: one))) == 0,
                      fcntl(fd, F_SETFL, O_NONBLOCK) == 0 else { throw DaemonFailure.proxyNetwork }
                var destination = sockaddr_in()
                destination.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
                destination.sin_family = sa_family_t(AF_INET)
                destination.sin_port = in_port_t(port).bigEndian
                guard inet_pton(AF_INET, address, &destination.sin_addr) == 1 else { throw DaemonFailure.proxyDNS }
                let result = withUnsafePointer(to: &destination) {
                    $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) }
                }
                if result != 0 {
                    guard errno == EINPROGRESS else { throw Self.failure(errno) }
                    try wait(POLLOUT, check: check)
                    var error: Int32 = 0, length = socklen_t(MemoryLayout<Int32>.size)
                    guard getsockopt(fd, SOL_SOCKET, SO_ERROR, &error, &length) == 0 else { throw DaemonFailure.proxyNetwork }
                    if error != 0 { throw Self.failure(error) }
                }
            } catch { close(); throw error }
        }
        deinit { close() }
        func close() { if fd >= 0 { Darwin.close(fd); fd = -1 } }
        private static func failure(_ code: Int32) -> DaemonFailure {
            switch code {
            case ECONNREFUSED: .proxyRefused
            case ETIMEDOUT: .proxyTimeout
            case ECONNRESET, EPIPE: .proxyClosed
            default: .proxyNetwork
            }
        }
        private func wait(_ event: Int32, check: () throws -> Void) throws {
            while true {
                guard !cancellation.isCancelled else { throw CancellationError() }
                try check()
                guard ContinuousClock.now < deadline else { throw DaemonFailure.proxyTimeout }
                var descriptor = pollfd(fd: fd, events: Int16(event), revents: 0)
                let result = poll(&descriptor, 1, 100)
                if result > 0 { return }
                if result < 0, errno != EINTR { throw Self.failure(errno) }
            }
        }
        func read(_ count: Int, check: () throws -> Void) throws -> [UInt8] {
            var result = [UInt8]()
            while result.count < count {
                try wait(POLLIN, check: check)
                var buffer = [UInt8](repeating: 0, count: count - result.count)
                let received = recv(fd, &buffer, buffer.count, 0)
                if received == 0 { throw DaemonFailure.proxyClosed }
                if received < 0 {
                    if errno == EAGAIN || errno == EINTR { continue }
                    throw Self.failure(errno)
                }
                result += buffer.prefix(received)
            }
            return result
        }
        func write(_ bytes: [UInt8], check: () throws -> Void) throws {
            var offset = 0
            while offset < bytes.count {
                try wait(POLLOUT, check: check)
                let sent = bytes.withUnsafeBytes { send(fd, $0.baseAddress!.advanced(by: offset), bytes.count - offset, 0) }
                if sent < 0 {
                    if errno == EAGAIN || errno == EINTR { continue }
                    throw Self.failure(errno)
                }
                guard sent > 0 else { throw DaemonFailure.proxyClosed }
                offset += sent
            }
        }
    }
}
