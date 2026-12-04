import Foundation
import Network

/// The same session policy is used by core and the isolated mihomo integration tests.
enum MimoLookupSession {
    static func make(probePassword: String? = nil, probePort: Int = MimoRuntime.probePort,
                     family: MimoAddressFamily? = nil,
                     diagnostics: (@Sendable (String, [String: String]) -> Void)? = nil) throws -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.waitsForConnectivity = false
        config.timeoutIntervalForRequest = 12
        config.timeoutIntervalForResource = 15
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.urlCache = nil
        config.httpCookieStorage = nil
        if let password = probePassword {
            guard password.count == 64, password.allSatisfy(\.isHexDigit),
                  (1...65535).contains(probePort),
                  let port = NWEndpoint.Port(rawValue: UInt16(probePort)) else { throw DaemonFailure.credential }
            var proxy = ProxyConfiguration(httpCONNECTProxy: .hostPort(host: "127.0.0.1", port: port))
            proxy.allowFailover = false
            proxy.applyCredential(username: MimoRuntime.probeUser + (family.map { "-" + $0.rawValue } ?? ""), password: password)
            config.proxyConfigurations = [proxy]
        } else {
            config.connectionProxyDictionary = [:]
        }
        guard let diagnostics else { return URLSession(configuration: config) }
        return URLSession(configuration: config, delegate: MimoLookupMetrics(emit: diagnostics), delegateQueue: nil)
    }
}

private final class MimoLookupMetrics: NSObject, URLSessionTaskDelegate, LookupFailureObserver, @unchecked Sendable {
    private let emit: @Sendable (String, [String: String]) -> Void
    init(emit: @escaping @Sendable (String, [String: String]) -> Void) { self.emit = emit }

    func recordLookupFailure(_ error: Error) {
        emit("mimo_probe_transport_error", LookupTransportDiagnostics.errorFields(error))
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didFinishCollecting metrics: URLSessionTaskMetrics) {
        for (index, metric) in metrics.transactionMetrics.prefix(4).enumerated() {
            var fields = ["transaction": String(index), "transactions": String(metrics.transactionMetrics.count),
                          "proxy": String(metric.isProxyConnection), "reused": String(metric.isReusedConnection),
                          "connect_started": String(metric.connectStartDate != nil),
                          "connect_completed": String(metric.connectEndDate != nil),
                          "tls_started": String(metric.secureConnectionStartDate != nil),
                          "tls_completed": String(metric.secureConnectionEndDate != nil)]
            let transport = metric.networkProtocolName ?? "none"
            fields["protocol"] = ["h2", "http/1.1", "h3", "none"].contains(transport) ? transport : "other"
            fields["tls_version"] = metric.negotiatedTLSProtocolVersion.map { String($0.rawValue) } ?? "none"
            fields["cipher"] = metric.negotiatedTLSCipherSuite.map { String($0.rawValue) } ?? "none"
            fields["http_status"] = (metric.response as? HTTPURLResponse).map { String($0.statusCode) }
            if let start = metric.secureConnectionStartDate, let end = metric.secureConnectionEndDate {
                fields["tls_ms"] = String(Int(end.timeIntervalSince(start) * 1000))
            }
            emit("mimo_probe_transport_metrics", fields)
        }
    }
}
