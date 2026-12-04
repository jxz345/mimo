import XCTest
@testable import MimoShared

final class MimoProxyHandshakeTests: XCTestCase {
    private func run(_ response: [UInt8], type: ClashProxySettings.ProxyType = .socks5,
                     user: String = "fixture-user", password: String = "fixture-secret") -> (DaemonFailure?, [[UInt8]]) {
        var bytes = response, writes = [[UInt8]]()
        do {
            try MimoProxyHandshake.run(.init(name: "Fixture", type: type, server: "192.0.2.1", port: 1080, username: user, password: password), read: { count in
                guard bytes.count >= count else { throw DaemonFailure.proxyClosed }
                defer { bytes.removeFirst(count) }; return Array(bytes.prefix(count))
            }, write: { writes.append($0) })
            return (nil, writes)
        } catch { return (error as? DaemonFailure, writes) }
    }

    func testSOCKSAuthenticationFailureStopsBeforeConnect() {
        let (error, writes) = run([5, 2, 1, 1])
        XCTAssertEqual(error, .proxyAuthentication)
        XCTAssertEqual(writes.count, 2)
        XCTAssertFalse(error!.localizedDescription.contains("TLS"))
    }
    func testSOCKSAuthenticatedConnectSucceeds() {
        let (error, writes) = run([5, 2, 1, 0, 5, 0, 0, 1, 0, 0, 0, 0, 0, 0])
        XCTAssertNil(error); XCTAssertEqual(writes.count, 3)
    }
    func testSOCKSAnonymousConnectSucceeds() {
        XCTAssertNil(run([5, 0, 5, 0, 0, 1, 0, 0, 0, 0, 0, 0], user: "", password: "").0)
    }
    func testSOCKSConnectFailureIsCheckedBeforeAddressOrTLS() {
        XCTAssertEqual(run([5, 2, 1, 0, 5, 5, 0, 1]).0, .proxyTunnelRejected)
    }
    func testSOCKSMethodMismatchAndMalformedVersion() {
        XCTAssertEqual(run([5, 255]).0, .proxyMethod)
        XCTAssertEqual(run([4, 2]).0, .proxyProtocol)
        XCTAssertEqual(run([5, 2, 5, 0]).0, .proxyProtocol)
    }
    func testSOCKSClosedAuthenticationIsNotCalledBadPassword() {
        XCTAssertEqual(run([5, 2]).0, .proxyClosed)
    }
    func testSOCKSCredentialLengthUsesUTF8Bytes() {
        let result = run([], user: String(repeating: "é", count: 128))
        XCTAssertEqual(result.0, .proxyCredentialFormat); XCTAssertTrue(result.1.isEmpty)
    }
    func testHTTPAuthenticationAndConnectStatus() {
        XCTAssertEqual(run(Array("HTTP/1.1 407 Authentication required\r\n\r\n".utf8), type: .http).0, .proxyAuthentication)
        XCTAssertEqual(run(Array("HTTP/1.1 502 Upstream failed\r\n\r\n".utf8), type: .http).0, .proxyTunnelRejected)
        XCTAssertNil(run(Array("HTTP/1.1 200 Connected\r\n\r\n".utf8), type: .http).0)
    }
    func testHTTPMalformedAndOversizedResponse() {
        XCTAssertEqual(run(Array("SSH-2.0 bad\r\n\r\n".utf8), type: .http).0, .proxyProtocol)
        XCTAssertEqual(run(Array(repeating: 65, count: 8192), type: .http).0, .proxyProtocol)
    }
    func testHTTPUserColonIsNotSilentlyMisencoded() {
        XCTAssertEqual(run([], type: .http, user: "user:name").0, .proxyCredentialFormat)
    }
    func testOnlyNumericStatusIsPublished() throws {
        var bytes: [UInt8] = [5, 2, 1, 1], events = [String]()
        XCTAssertThrowsError(try MimoProxyHandshake.run(.init(name: "private-name", type: .socks5, server: "192.0.2.1", port: 1080, username: "private-user", password: "private-secret"), read: { count in
            defer { bytes.removeFirst(count) }; return Array(bytes.prefix(count))
        }, write: { _ in }, status: { events.append("\($0):\($1)") }))
        XCTAssertEqual(events, ["method:2", "authentication:1"])
    }
}
