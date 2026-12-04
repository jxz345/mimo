import Foundation
import XCTest
@testable import MimoShared

final class LookupTransportDiagnosticsTests: XCTestCase {
    func testNumericTLSErrorChainOmitsAllRequestDetails() {
        let underlying = NSError(domain: "kCFErrorDomainCFNetwork", code: -1200, userInfo: [
            "_kCFStreamErrorCodeKey": -9816, "_kCFStreamErrorDomainKey": 3,
            "_kCFNetworkCFStreamSSLErrorOriginalValue": -9816,
            "secret": "proxy-password-canary", NSURLErrorFailingURLErrorKey: "https://token-canary.invalid"
        ])
        let error = NSError(domain: NSURLErrorDomain, code: -1200, userInfo: [
            NSUnderlyingErrorKey: underlying, NSLocalizedDescriptionKey: "token-canary"
        ])
        let fields = LookupTransportDiagnostics.errorFields(error)
        XCTAssertEqual(fields["code"], "-1200")
        XCTAssertEqual(fields["underlying1_stream_code"], "-9816")
        XCTAssertEqual(fields["underlying1_stream_domain"], "3")
        XCTAssertFalse(String(describing: fields).contains("canary"))
        XCTAssertEqual(LookupTransportDiagnostics.errorFields(NSError(domain: "secret-canary", code: 2))["domain"], "other")
    }

    func testProviderWarningsAreClassifiedWithoutCopyingRawText() throws {
        for (error, expected) in [("auth failed", "proxy_authentication"), ("SOCKS error: 5", "socks_reply_5"),
                                  ("dial tcp secret-canary:80: connection refused", "connection_refused"),
                                  ("secret-canary EOF", "eof"), ("secret-canary", "unclassified")] {
            let line = try JSONSerialization.data(withJSONObject: ["type": "warning", "payload":
                "[TCP] dial secret-canary 127.0.0.1:1234 --> ipwho.is:443 error: \(error)"])
            let fields = try XCTUnwrap(LookupTransportDiagnostics.engineWarning(line))
            XCTAssertEqual(fields["provider"], "ipWhois")
            XCTAssertEqual(fields["reason"], expected)
            XCTAssertEqual(fields["correlation"], "provider_window")
            XCTAssertFalse(String(describing: fields).contains("canary"))
        }
    }

    func testUnrelatedMalformedAndOversizedWarningsAreDiscarded() throws {
        for payload in ["[TCP] dial x y --> private.example:443 error: EOF",
                        "[TCP] dial x y --> ipwho.is.evil:443 error: EOF",
                        "[UDP] dial x y --> ipwho.is:443 error: EOF",
                        "[TCP] dial x y --> ipwho.is:80 error: EOF", "arbitrary secret-canary"] {
            let line = try JSONSerialization.data(withJSONObject: ["type": "warning", "payload": payload])
            XCTAssertNil(LookupTransportDiagnostics.engineWarning(line))
        }
        XCTAssertNil(LookupTransportDiagnostics.engineWarning(Data("not JSON".utf8)))
        XCTAssertNil(LookupTransportDiagnostics.engineWarning(Data(repeating: 65, count: 32769)))
    }
}
