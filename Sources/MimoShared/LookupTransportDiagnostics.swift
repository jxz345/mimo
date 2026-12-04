import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Optional diagnostics observer. It cannot change the provider result or retry policy.
public protocol LookupFailureObserver: AnyObject, Sendable {
    func recordLookupFailure(_ error: Error)
}

/// Deliberately allowlisted: never serialize NSError.userInfo, URLs or engine messages.
public enum LookupTransportDiagnostics {
    public static func errorFields(_ error: Error) -> [String: String] {
        var fields: [String: String] = [:]
        var current: NSError? = error as NSError
        for depth in 0..<3 {
            guard let value = current else { break }
            let prefix = depth == 0 ? "" : "underlying\(depth)_"
            let domains = [NSURLErrorDomain, NSPOSIXErrorDomain, NSOSStatusErrorDomain, "kCFErrorDomainCFNetwork"]
            fields[prefix + "domain"] = domains.contains(value.domain) ? value.domain : "other"
            fields[prefix + "code"] = String(value.code)
            for (key, name) in [("_kCFStreamErrorDomainKey", "stream_domain"),
                                ("_kCFStreamErrorCodeKey", "stream_code"),
                                ("_kCFNetworkCFStreamSSLErrorOriginalValue", "ssl_code")] {
                if let number = value.userInfo[key] as? NSNumber { fields[prefix + name] = number.stringValue }
            }
            current = value.userInfo[NSUnderlyingErrorKey] as? NSError
        }
        return fields
    }

    public static func provider(host: String) -> String? {
        switch host {
        case "ipapi.co": return "ipapiCo"
        case "ipwho.is": return "ipWhois"
        case "api.ipapi.is": return "ipapiIs"
        case "api.ipinfo.io", "v4.api.ipinfo.io", "v6.api.ipinfo.io": return "ipinfoLite"
        default: return nil
        }
    }

    /// These warnings correlate by provider and time window, not by socket identity.
    /// Unknown error text is discarded, not redacted heuristically.
    public static func engineWarning(_ line: Data) -> [String: String]? {
        guard line.count <= 32768,
              let object = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
              object["type"] as? String == "warning", let text = object["payload"] as? String,
              text.hasPrefix("[TCP] dial "), let destination = text.range(of: " --> "),
              let separator = text.range(of: " error: ", range: destination.upperBound..<text.endIndex),
              let provider = provider(host: String(text[destination.upperBound..<separator.lowerBound].dropLast(4))),
              text[destination.upperBound..<separator.lowerBound].hasSuffix(":443") else { return nil }
        let error = String(text[separator.upperBound...]).lowercased()
        let reason: String
        if error.contains("auth failed") || error.contains("rejected username/password") || error.contains("socks need auth") { reason = "proxy_authentication" }
        else if error.contains("socks version error") { reason = "socks_protocol" }
        else if let range = error.range(of: "socks error: "),
                let digit = error[range.upperBound...].first, ("1"..."8").contains(String(digit)) { reason = "socks_reply_\(digit)" }
        else if error.contains("connection refused") { reason = "connection_refused" }
        else if error.contains("network is down") { reason = "network_down" }
        else if error.contains("network is unreachable") || error.contains("no route to host") { reason = "network_unreachable" }
        else if error.contains("timeout") || error.contains("deadline exceeded") { reason = "timeout" }
        else if error.contains("no such host") || error.contains("dns") { reason = "dns" }
        else if error.contains("reset by peer") { reason = "connection_reset" }
        else if error.contains("eof") { reason = "eof" }
        else { reason = "unclassified" }
        return ["provider": provider, "reason": reason, "correlation": "provider_window"]
    }
}
