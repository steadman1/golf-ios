import XCTest
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import GolfCore

// MARK: - Recording transport (injected test double)

/// An injected recording transport: captures every request and replays a
/// scripted sequence of responses (or failures) in call order. Stands in for
/// URLSession in unit tests, per the plan's "recording URLProtocol or
/// equivalent injected recording transport".
final class RecordingTransport: HTTPTransport, @unchecked Sendable {
    enum Script: Sendable {
        case response(status: Int, body: Data, headers: [String: String])
        case failure(Error)
    }

    private let lock = NSLock()
    private var _requests: [URLRequest] = []
    private var _script: [Script] = []
    private var _cursor = 0

    var requests: [URLRequest] {
        lock.lock(); defer { lock.unlock() }
        return _requests
    }

    var bodies: [Data?] {
        lock.lock(); defer { lock.unlock() }
        return _requests.map(\.httpBody)
    }

    func script(_ scripts: [Script]) {
        lock.lock(); defer { lock.unlock() }
        _script = scripts
        _cursor = 0
    }

    /// Synchronous record-and-advance step. Locking lives in this non-async
    /// helper because Swift 6 forbids NSLock calls directly in async contexts.
    private func recordAndNext(for request: URLRequest) throws -> Script {
        lock.lock(); defer { lock.unlock() }
        _requests.append(request)
        guard _cursor < _script.count else {
            throw URLError(.badServerResponse)
        }
        let entry = _script[_cursor]
        _cursor += 1
        return entry
    }

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let entry = try recordAndNext(for: request)

        switch entry {
        case .failure(let error):
            throw error
        case .response(let status, let body, let headers):
            guard let url = request.url else { throw URLError(.badURL) }
            guard let response = HTTPURLResponse(
                url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers
            ) else {
                throw URLError(.badServerResponse)
            }
            return (body, response)
        }
    }
}

// MARK: - URLSession redirect fixture

private final class RedirectProtocol: URLProtocol {
    static let redirects: [(status: Int, location: String, crossOrigin: Bool)] = [
        (307, "https://other.test/collect", true),
        (302, "https://other.test/collect", true),
        (307, "https://golf.test:8443/collect", true),
        (307, "http://golf.test/collect", true),
        (307, "//other.test/collect", true),
        (307, "https://golf.test:443/collect", false),
        (302, "/collect", false),
    ]

    final class Requests: @unchecked Sendable {
        private let lock = NSLock()
        private var urls: [URL] = []
        func record(_ url: URL) { lock.withLock { urls.append(url) } }
        var all: [URL] { lock.withLock { urls } }
    }
    static let requests = Requests()

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let url = request.url!
        Self.requests.record(url)
        guard url.host == "golf.test", url.lastPathComponent == "action",
              let index = Int(url.deletingLastPathComponent().lastPathComponent),
              Self.redirects.indices.contains(index) else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        let (status, location, _) = Self.redirects[index]
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1",
                                       headerFields: ["Location": location])!
        #if canImport(FoundationNetworking)
        // Corelibs traps on wasRedirectedTo. Check the installed guard and
        // surface the original 3xx for classification instead.
        XCTAssertTrue(task?.delegate is RedirectGuard, "Missing URLSession redirect guard")
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocolDidFinishLoading(self)
        #else
        var target = request
        target.url = URL(string: location, relativeTo: url)?.absoluteURL
        client?.urlProtocol(self, wasRedirectedTo: target, redirectResponse: response)
        #endif
    }

    override func stopLoading() {}
}

// MARK: - Helpers

private let sessionJSON = Data(
    #"{"username":"Player","avatar":"club","room_id":null,"account":null,"patch":"1.7.0"}"#.utf8
)
private let roomJSON = Data(#"{"id":"duel-demo","version":1,"status":"playing","viewer":0}"#.utf8)

private func jsonObject(_ data: Data?) throws -> [String: Any] {
    let unwrapped = try XCTUnwrap(data, "expected a request body")
    let object = try JSONSerialization.jsonObject(with: unwrapped)
    return try XCTUnwrap(object as? [String: Any], "expected a JSON object body")
}

private func makeAPI(_ base: String = "https://golf.test/golf/") -> (GolfAPI, RecordingTransport) {
    let transport = RecordingTransport()
    let api = GolfAPI(baseURL: URL(string: base)!, transport: transport)
    return (api, transport)
}

// MARK: - Tests

final class GolfAPITests: XCTestCase {

    // MARK: Request shape — root and /golf/ bases

    func testSessionUsesGETApiSession() async throws {
        let (api, transport) = makeAPI("https://golf.test")
        transport.script([.response(status: 200, body: sessionJSON, headers: [:])])
        let session = try await api.session()
        XCTAssertEqual(session.username, "Player")
        XCTAssertEqual(session.avatar, "club")
        let request = try XCTUnwrap(transport.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/session")
    }

    func testRootAndPrefixedBasesProduceMatchingPaths() async throws {
        // Root deployment.
        let (rootAPI, rootTransport) = makeAPI("https://golf.test")
        rootTransport.script([
            .response(status: 200, body: sessionJSON, headers: [:]),
            .response(status: 200, body: roomJSON, headers: [:]),
            .response(status: 200, body: roomJSON, headers: [:]),
        ])
        _ = try await rootAPI.session()
        _ = try await rootAPI.state(roomID: "duel-demo")
        _ = try await rootAPI.send(.flip(index: 4, version: 12), roomID: "duel-demo")
        let rootPaths = rootTransport.requests.compactMap { $0.url?.path }
        XCTAssertEqual(rootPaths, ["/api/session", "/api/lobbies/duel-demo/state", "/api/lobbies/duel-demo/action"])

        // Prefixed deployment: same routes under /golf/.
        let (prefixedAPI, prefixedTransport) = makeAPI("https://golf.test/golf/")
        prefixedTransport.script([
            .response(status: 200, body: sessionJSON, headers: [:]),
            .response(status: 200, body: roomJSON, headers: [:]),
            .response(status: 200, body: roomJSON, headers: [:]),
        ])
        _ = try await prefixedAPI.session()
        _ = try await prefixedAPI.state(roomID: "duel-demo")
        _ = try await prefixedAPI.send(.flip(index: 4, version: 12), roomID: "duel-demo")
        let prefixedPaths = prefixedTransport.requests.compactMap { $0.url?.path }
        XCTAssertEqual(
            prefixedPaths,
            ["/golf/api/session", "/golf/api/lobbies/duel-demo/state", "/golf/api/lobbies/duel-demo/action"]
        )
    }

    func testPracticeSendsRequiredFields() async throws {
        let (api, transport) = makeAPI()
        transport.script([
            .response(status: 200, body: sessionJSON, headers: [:]),  // session() for the avatar
            .response(status: 200, body: roomJSON, headers: [:]),     // POST api/solo
        ])
        _ = try await api.practice(username: "Player")
        XCTAssertEqual(transport.requests.count, 2)
        let solo = try XCTUnwrap(transport.requests.last)
        XCTAssertEqual(solo.httpMethod, "POST")
        XCTAssertEqual(solo.url?.path, "/golf/api/solo")
        let body = try jsonObject(solo.httpBody)
        XCTAssertEqual(body["username"] as? String, "Player")
        XCTAssertEqual(body["avatar"] as? String, "club")
        XCTAssertEqual((body["house_rules"] as? NSNumber)?.boolValue, true)
        XCTAssertEqual((body["practice"] as? NSNumber)?.boolValue, true)
        XCTAssertTrue(body["best_of"] is NSNull, "best_of must be present and null")
        XCTAssertEqual(body.count, 5, "solo body carries exactly the five documented fields")
    }

    func testFlipBodyHasExactlyThreeFields() async throws {
        let (api, transport) = makeAPI()
        transport.script([.response(status: 200, body: roomJSON, headers: [:])])
        _ = try await api.send(.flip(index: 4, version: 12), roomID: "duel-demo")
        let request = try XCTUnwrap(transport.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/golf/api/lobbies/duel-demo/action")
        let body = try jsonObject(request.httpBody)
        XCTAssertEqual(Set(body.keys), ["action", "index", "version"], "flip carries exactly three fields")
        XCTAssertEqual(body["action"] as? String, "flip")
        XCTAssertEqual((body["index"] as? NSNumber)?.intValue, 4)
        XCTAssertEqual((body["version"] as? NSNumber)?.intValue, 12)
    }

    func testEndTurnBodyHasNoIndex() async throws {
        let (api, transport) = makeAPI()
        transport.script([.response(status: 200, body: roomJSON, headers: [:])])
        _ = try await api.send(.endTurn(version: 7), roomID: "duel-demo")
        let body = try jsonObject(try XCTUnwrap(transport.requests.first).httpBody)
        XCTAssertEqual(Set(body.keys), ["action", "version"], "end_turn carries no index")
        XCTAssertEqual(body["action"] as? String, "end_turn")
        XCTAssertEqual((body["version"] as? NSNumber)?.intValue, 7)
    }

    func testStateUsesGETLobbyState() async throws {
        let (api, transport) = makeAPI()
        transport.script([.response(status: 200, body: roomJSON, headers: [:])])
        let room = try await api.state(roomID: "duel-demo")
        XCTAssertEqual(room.id, "duel-demo")
        let request = try XCTUnwrap(transport.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/golf/api/lobbies/duel-demo/state")
    }

    // MARK: Error semantics

    func test409IsDistinguishableFrom403() async throws {
        let (conflictAPI, conflictTransport) = makeAPI()
        conflictTransport.script([.response(status: 409, body: Data(), headers: [:])])
        do {
            _ = try await conflictAPI.state(roomID: "duel-demo")
            XCTFail("expected a conflict error")
        } catch let error as GolfAPIError {
            XCTAssertEqual(error, .conflict)
        }

        let (forbiddenAPI, forbiddenTransport) = makeAPI()
        forbiddenTransport.script([.response(status: 403, body: Data(), headers: [:])])
        do {
            _ = try await forbiddenAPI.state(roomID: "duel-demo")
            XCTFail("expected a forbidden error")
        } catch let error as GolfAPIError {
            XCTAssertEqual(error, .forbidden)
        }
        XCTAssertNotEqual(GolfAPIError.conflict, GolfAPIError.forbidden)
    }

    func test422IsValidationError() async throws {
        let (api, transport) = makeAPI()
        transport.script([.response(status: 422, body: Data(), headers: [:])])
        do {
            _ = try await api.send(.flip(index: 4, version: 12), roomID: "duel-demo")
            XCTFail("expected a validation error")
        } catch let error as GolfAPIError {
            XCTAssertEqual(error, .validation)
        }
    }

    func test401RefreshesSessionOnceThenRetries() async throws {
        let (api, transport) = makeAPI()
        transport.script([
            .response(status: 401, body: Data(), headers: [:]),   // first state -> 401
            .response(status: 200, body: sessionJSON, headers: [:]),  // session refresh
            .response(status: 200, body: roomJSON, headers: [:]),  // retried state
        ])
        let room = try await api.state(roomID: "duel-demo")
        XCTAssertEqual(room.id, "duel-demo")
        let paths = transport.requests.compactMap { $0.url?.path }
        XCTAssertEqual(
            paths,
            ["/golf/api/lobbies/duel-demo/state", "/golf/api/session", "/golf/api/lobbies/duel-demo/state"],
            "one session refresh between the two state attempts"
        )
        let sessionCalls = paths.filter { $0.hasSuffix("/session") }.count
        XCTAssertEqual(sessionCalls, 1, "the session is refreshed exactly once")
    }

    func test401AfterRefreshThrowsWithoutLooping() async throws {
        let (api, transport) = makeAPI()
        transport.script([
            .response(status: 401, body: Data(), headers: [:]),   // first state -> 401
            .response(status: 200, body: sessionJSON, headers: [:]),  // session refresh
            .response(status: 401, body: Data(), headers: [:]),   // retried state -> 401 again
        ])
        do {
            _ = try await api.state(roomID: "duel-demo")
            XCTFail("expected unauthorized after a failed refresh")
        } catch let error as GolfAPIError {
            XCTAssertEqual(error, .unauthorized)
        }
        XCTAssertEqual(transport.requests.count, 3, "no replay loop after the single refresh")
    }

    func testMalformedResponseDoesNotTriggerSecondPOST() async throws {
        let (api, transport) = makeAPI()
        transport.script([.response(status: 200, body: Data("not json".utf8), headers: [:])])
        do {
            _ = try await api.send(.flip(index: 4, version: 12), roomID: "duel-demo")
            XCTFail("expected a decoding failure")
        } catch let error as GolfAPIError {
            XCTAssertEqual(error, .decodingFailed)
        }
        XCTAssertEqual(transport.requests.count, 1, "a bad body is never re-sent")
    }

    func testAmbiguousFailureDoesNotReplay() async throws {
        let (api, transport) = makeAPI()
        transport.script([.failure(URLError(.timedOut))])
        do {
            _ = try await api.send(.flip(index: 4, version: 12), roomID: "duel-demo")
            XCTFail("expected the transport failure to surface")
        } catch {
            // Any surfaced error is fine; the point is that nothing is replayed.
        }
        XCTAssertEqual(transport.requests.count, 1, "an ambiguous failure is never replayed")
    }

    func testCrossOriginRedirectIsRejected() async throws {
        let (api, transport) = makeAPI()
        transport.script([
            .response(status: 302, body: Data(), headers: ["Location": "https://evil.example/steal"]),
        ])
        do {
            _ = try await api.state(roomID: "duel-demo")
            XCTFail("expected a cross-origin redirect rejection")
        } catch let error as GolfAPIError {
            XCTAssertEqual(error, .crossOriginRedirect(URL(string: "https://evil.example/steal")!))
        }
        XCTAssertEqual(transport.requests.count, 1, "a cross-origin redirect is never followed")
    }

    func testTransportDeclinesRedirectBeforeFollow() async throws {
        let source = try XCTUnwrap(URL(string: "https://golf.test/golf/api/solo"))
        let session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        let task = session.dataTask(with: source) // Never resume.
        for (status, location, _) in RedirectProtocol.redirects {
            let target = try XCTUnwrap(URL(string: location, relativeTo: source)?.absoluteURL)
            let response = try XCTUnwrap(HTTPURLResponse(url: source, statusCode: status,
                httpVersion: nil, headerFields: ["Location": location]))
            let decision: URLRequest? = await withCheckedContinuation { continuation in
                RedirectGuard().urlSession(session, task: task,
                    willPerformHTTPRedirection: response, newRequest: URLRequest(url: target)) {
                        continuation.resume(returning: $0)
                    }
            }
            XCTAssertNil(decision, location)
        }
    }

    func testTransportSharesPlayerSessionAndPreservesInjectedCookieStore() throws {
        let player = URLSessionTransport.makeSession(configuration: .ephemeral)
        let injected = URLSession(configuration: .ephemeral)
        defer {
            player.invalidateAndCancel()
            injected.invalidateAndCancel()
        }
        XCTAssertTrue(URLSessionTransport(session: player).session === player)
        let transport = URLSessionTransport(session: injected)
        let cookies = try XCTUnwrap(injected.configuration.httpCookieStorage)
        XCTAssertTrue(transport.session.configuration.httpCookieStorage === cookies)
        #if canImport(FoundationNetworking)
        XCTAssertTrue(transport.session.delegate is RedirectGuard)
        #else
        XCTAssertTrue(transport.session === injected)
        #endif
    }

    func testProductionTransportRejectsRedirectsWithoutSendingAnotherRequest() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [RedirectProtocol.self]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let base = try XCTUnwrap(URL(string: "https://golf.test/golf/"))
        let api = GolfAPI(baseURL: base, session: session)
        for (index, redirect) in RedirectProtocol.redirects.enumerated() {
            let source = base.appendingPathComponent("api/lobbies/\(index)/action")
            let target = try XCTUnwrap(URL(string: redirect.location, relativeTo: source)?.absoluteURL)
            let start = RedirectProtocol.requests.all.count
            do {
                _ = try await api.send(.draw(version: 1), roomID: String(index))
                XCTFail("expected redirect rejection for \(redirect)")
            } catch let error as GolfAPIError {
                let expected: GolfAPIError = redirect.crossOrigin ? .crossOriginRedirect(target) : .invalidResponse
                XCTAssertEqual(error, expected, "\(redirect)")
            }
            XCTAssertEqual(Array(RedirectProtocol.requests.all.dropFirst(start)), [source], "\(redirect)")
        }
    }

    func testSharedSessionConfigurationUsesInjectedTransport() async throws {
        let (api, transport) = makeAPI()
        transport.script([
            .response(status: 200, body: sessionJSON, headers: [:]),  // session()
            .response(status: 200, body: sessionJSON, headers: [:]),  // practice() -> session()
            .response(status: 200, body: roomJSON, headers: [:]),     // practice() -> POST api/solo
            .response(status: 200, body: roomJSON, headers: [:]),     // state()
        ])
        _ = try await api.session()
        _ = try await api.practice(username: "Player")
        _ = try await api.state(roomID: "duel-demo")
        // Every request flows through the single injected transport (one session
        // and cookie store per player); GolfAPI never builds its own session.
        XCTAssertEqual(transport.requests.count, 4)
        XCTAssertTrue(transport.requests.allSatisfy { $0.url?.host == "golf.test" })
    }

    // MARK: Room-ID validation on HTTP routes

    /// Major 5: the HTTP lobby routes must apply the same strict room-ID
    /// validation as the socket route. An identifier carrying a slash or a dot
    /// segment must be rejected before any URL is built, so it can never
    /// traverse the path. A valid response is scripted so that, absent the
    /// guard, these calls would succeed and the assertions fail on the missing
    /// validation rather than on a transport error.
    func testHTTPRoutesRejectInvalidRoomIDs() async throws {
        let (api, transport) = makeAPI()
        transport.script([
            .response(status: 200, body: roomJSON, headers: [:]),
            .response(status: 200, body: roomJSON, headers: [:]),
        ])
        do {
            _ = try await api.state(roomID: "a/b")
            XCTFail("state must reject a room ID containing a slash")
        } catch let error as GolfAPIError {
            XCTAssertEqual(error, .invalidRoomID("a/b"))
        }
        do {
            _ = try await api.send(.flip(index: 4, version: 12), roomID: "..")
            XCTFail("send must reject a room ID containing dot segments")
        } catch let error as GolfAPIError {
            XCTAssertEqual(error, .invalidRoomID(".."))
        }
        XCTAssertEqual(transport.requests.count, 0, "invalid room IDs must not reach the transport")
    }
}

// MARK: - Endpoints

final class EndpointsTests: XCTestCase {

    func testSocketResolvesPrefixedWSSURL() throws {
        let endpoints = Endpoints(baseURL: URL(string: "https://golf.test/golf/")!)
        let socket = try endpoints.socket(roomID: "duel-demo")
        XCTAssertEqual(socket, URL(string: "wss://golf.test/golf/ws/duel-demo"))
        XCTAssertEqual(socket.scheme, "wss")
        XCTAssertEqual(socket.host, "golf.test")
        XCTAssertEqual(socket.path, "/golf/ws/duel-demo")
    }

    func testSocketPreservesHostPortAndPrefix() throws {
        let endpoints = Endpoints(baseURL: URL(string: "https://golf.test:8443/golf/")!)
        let socket = try endpoints.socket(roomID: "duel-demo")
        XCTAssertEqual(socket.scheme, "wss")
        XCTAssertEqual(socket.host, "golf.test")
        XCTAssertEqual(socket.port, 8443)
        XCTAssertEqual(socket.path, "/golf/ws/duel-demo")
    }

    func testSocketRejectsInvalidRoomIDs() throws {
        let endpoints = Endpoints(baseURL: URL(string: "https://golf.test/golf/")!)
        for bad in ["", "a/b", "a.b", "..", "a%2Fb", "a\\b", "a b", "a\nb"] {
            XCTAssertThrowsError(
                try endpoints.socket(roomID: bad),
                "roomID \(bad.debugDescription) must be rejected"
            )
        }
    }

    func testSocketAcceptsPlainRoomID() throws {
        let endpoints = Endpoints(baseURL: URL(string: "https://golf.test/golf/")!)
        let socket = try endpoints.socket(roomID: "solo-demo_1")
        XCTAssertEqual(socket.path, "/golf/ws/solo-demo_1")
    }

    // Regression: a root deployment (no path prefix) must still resolve, because
    // URLComponents requires a path beginning with "/" once a host is present.
    func testSocketResolvesRootWSSURLWithoutPrefix() throws {
        let endpoints = Endpoints(baseURL: URL(string: "https://golf.test/")!)
        let socket = try endpoints.socket(roomID: "duel-demo")
        XCTAssertEqual(socket, URL(string: "wss://golf.test/ws/duel-demo"))
        XCTAssertEqual(socket.scheme, "wss")
        XCTAssertEqual(socket.host, "golf.test")
        XCTAssertEqual(socket.path, "/ws/duel-demo")
    }

    func testSocketResolvesRootURLWithoutTrailingSlash() throws {
        let endpoints = Endpoints(baseURL: URL(string: "https://golf.test")!)
        let socket = try endpoints.socket(roomID: "duel-demo")
        XCTAssertEqual(socket, URL(string: "wss://golf.test/ws/duel-demo"))
        XCTAssertEqual(socket.path, "/ws/duel-demo")
    }
}
