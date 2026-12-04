import Foundation

/// Bounded, payload-free CONNECT test. A proxy acceptance is not exit-IP approval.
/// RFC 1928/1929 status bytes are checked before any TLS or provider request.
/// Never return or log raw headers, credentials or remote response text.
public enum MimoProxyHandshake {
    public static func run(_ proxy: ClashProxySettings,
                           read: (Int) throws -> [UInt8], write: ([UInt8]) throws -> Void,
                           status: (String, Int) -> Void = { _, _ in }) throws {
        switch proxy.type {
        case .socks5:
            let user = Array(proxy.username.utf8), password = Array(proxy.password.utf8)
            guard user.count <= 255, password.count <= 255 else { throw DaemonFailure.proxyCredentialFormat }
            let method: UInt8 = user.isEmpty ? 0 : 2
            try write([5, 1, method])
            let chosen = try read(2)
            guard chosen.count == 2, chosen[0] == 5 else { throw DaemonFailure.proxyProtocol }
            status("method", Int(chosen[1]))
            guard chosen[1] == method else { throw DaemonFailure.proxyMethod }
            if method == 2 {
                try write([1, UInt8(user.count)] + user + [UInt8(password.count)] + password)
                let reply = try read(2)
                guard reply.count == 2, reply[0] == 1 else { throw DaemonFailure.proxyProtocol }
                status("authentication", Int(reply[1]))
                guard reply[1] == 0 else { throw DaemonFailure.proxyAuthentication }
            }
            try write([5, 1, 0, 1, 1, 1, 1, 1, 1, 187]) // CONNECT 1.1.1.1:443
            let reply = try read(4)
            guard reply.count == 4, reply[0] == 5, reply[2] == 0 else { throw DaemonFailure.proxyProtocol }
            status("connect", Int(reply[1]))
            guard reply[1] == 0 else { throw DaemonFailure.proxyTunnelRejected }
            let count: Int
            switch reply[3] {
            case 1: count = 4
            case 4: count = 16
            case 3:
                let length = try read(1)
                guard length.count == 1, length[0] > 0 else { throw DaemonFailure.proxyProtocol }
                count = Int(length[0])
            default: throw DaemonFailure.proxyProtocol
            }
            guard try read(count + 2).count == count + 2 else { throw DaemonFailure.proxyProtocol }
        case .http:
            guard !proxy.username.contains(":") else { throw DaemonFailure.proxyCredentialFormat }
            var request = "CONNECT 1.1.1.1:443 HTTP/1.1\r\nHost: 1.1.1.1:443\r\n"
            if !proxy.username.isEmpty {
                let credential = Data("\(proxy.username):\(proxy.password)".utf8).base64EncodedString()
                request += "Proxy-Authorization: Basic \(credential)\r\n"
            }
            try write(Array((request + "\r\n").utf8))
            var header = [UInt8]()
            while header.count < 8192 {
                let byte = try read(1)
                guard byte.count == 1 else { throw DaemonFailure.proxyProtocol }
                header += byte
                if header.suffix(4) == [13, 10, 13, 10] { break }
            }
            guard header.suffix(4) == [13, 10, 13, 10],
                  let line = String(bytes: header, encoding: .utf8)?.components(separatedBy: "\r\n").first else {
                throw DaemonFailure.proxyProtocol
            }
            let parts = line.split(separator: " ")
            guard parts.count >= 2, ["HTTP/1.0", "HTTP/1.1"].contains(parts[0]),
                  parts[1].count == 3, let code = Int(parts[1]) else { throw DaemonFailure.proxyProtocol }
            status("http_connect", code)
            if code == 407 { throw DaemonFailure.proxyAuthentication }
            guard (200..<300).contains(code) else { throw DaemonFailure.proxyTunnelRejected }
        }
    }
}
