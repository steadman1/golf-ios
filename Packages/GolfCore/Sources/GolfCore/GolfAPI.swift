import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// MARK: - Moves

/// A move the viewer intends to submit. GolfBot owns every deal, decision and
/// score; the client only carries the action and the room version it was
/// observed at. Encoding emits exactly the fields for the action, so a move can
/// never smuggle extra fields into the request.
///
/// B1 added `draw`, `swap(index:version:)` and `discard`; B4 will add
/// `nextRound` and table-reference swaps.
public enum Move: Equatable, Sendable {
    case flip(index: Int, version: Int)
    case draw(version: Int)
    case swap(index: Int, version: Int)
    case discard(version: Int)
    case endTurn(version: Int)
}

public extension Move {
    /// The room version this move was observed at. ``RoomStore`` uses it to
    /// reject a submission prepared against a stale snapshot.
    var version: Int {
        switch self {
        case .flip(_, let version): return version
        case .draw(let version): return version
        case .swap(_, let version): return version
        case .discard(let version): return version
        case .endTurn(let version): return version
        }
    }
}

extension Move: Encodable {
    private enum CodingKeys: String, CodingKey {
        case action, index, version
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .flip(let index, let version):
            try container.encode("flip", forKey: .action)
            try container.encode(index, forKey: .index)
            try container.encode(version, forKey: .version)
        case .draw(let version):
            try container.encode("draw", forKey: .action)
            try container.encode(version, forKey: .version)
        case .swap(let index, let version):
            try container.encode("swap", forKey: .action)
            try container.encode(version, forKey: .version)
            try container.encode(index, forKey: .index)
        case .discard(let version):
            try container.encode("discard", forKey: .action)
            try container.encode(version, forKey: .version)
        case .endTurn(let version):
            try container.encode("end_turn", forKey: .action)
            try container.encode(version, forKey: .version)
        }
    }
}

// MARK: - Errors

/// Distinct outcomes of an HTTP interaction. Ambiguity is preserved: a transport
/// failure or an undecodable body surfaces as its own case and is never retried
/// or replayed automatically.
public enum GolfAPIError: Error, Equatable, Sendable {
    /// The configured base URL is missing a scheme or host.
    case invalidBaseURL
    /// A route or socket target could not be resolved safely.
    case invalidEndpoint
    /// A room identifier contained slashes, dot segments or percent escapes.
    case invalidRoomID(String)
    /// The session was rejected; after one refresh the request still failed.
    case unauthorized
    /// The viewer is not allowed to act in this room.
    case forbidden
    /// The room version moved on; the move must be re-observed, never replayed.
    case conflict
    /// The server rejected the move's content.
    case validation
    /// Any other non-success status.
    case http(status: Int)
    /// A successful response carried a body that could not be decoded.
    case decodingFailed
    /// A redirect pointed at a different origin; it is never followed.
    case crossOriginRedirect(URL)
    /// The response was not a usable HTTP response.
    case invalidResponse
}

// MARK: - Transport

/// The minimal HTTP surface ``GolfAPI`` needs. Injected so unit tests can record
/// requests and replay scripted responses without a live server. Concretely,
/// implementations are thread-safe (a lock-guarded recorder or a shared
/// ``URLSession``), so the protocol is `Sendable` and can cross concurrency
/// domains into the ``RoomConnection`` actor.
public protocol HTTPTransport: Sendable {
    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

/// Keep the original response for GolfAPI, even for same-origin redirects.
final class RedirectGuard: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession, task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
        completionHandler: @escaping @Sendable (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}

/// Production transport backed by a shared ``URLSession``: one session and
/// cookie store per player, so the session cookie is attached consistently.
public final class URLSessionTransport: HTTPTransport {
    let session: URLSession
    #if canImport(FoundationNetworking)
    private let ownsSession: Bool
    #endif

    /// Create one session to share between this player's HTTP and socket clients.
    public static func makeSession(configuration: URLSessionConfiguration) -> URLSession {
        URLSession(configuration: configuration, delegate: RedirectGuard(), delegateQueue: nil)
    }

    /// FoundationNetworking requires a session delegate for HTTP redirects.
    /// Pass a session from ``makeSession(configuration:)`` to share the exact
    /// instance. For other sessions, FoundationNetworking uses a separate
    /// guarded session with the supplied configuration and cookie store.
    /// The supplied session's custom delegate receives no transport callbacks,
    /// and calling `invalidateAndCancel()` on it leaves transport requests running.
    public init(session: URLSession) {
        #if canImport(FoundationNetworking)
        ownsSession = !(session.delegate is RedirectGuard)
        self.session = ownsSession ? Self.makeSession(configuration: session.configuration) : session
        #else
        self.session = session
        #endif
    }

    #if canImport(FoundationNetworking)
    deinit {
        if ownsSession { session.invalidateAndCancel() }
    }
    #endif

    public func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await session.data(for: request, delegate: RedirectGuard())
        guard let http = response as? HTTPURLResponse else { throw GolfAPIError.invalidResponse }
        return (data, http)
    }
}

// MARK: - API

/// The GolfBot HTTP client. Room operations run through one shared session; a
/// 401 refreshes the session exactly once and retries the request once.
/// Ambiguous failures (timeouts, malformed bodies) are surfaced, never replayed.
public struct GolfAPI: Sendable {
    private let endpoints: Endpoints
    private let transport: HTTPTransport

    // JSONEncoder/JSONDecoder are not Sendable. Constructing them per use keeps
    // GolfAPI value-semantic and safe to hand across concurrency domains
    // (RoomConnection is an actor and forwards calls to these methods).
    private var encoder: JSONEncoder { JSONEncoder() }
    private var decoder: JSONDecoder { JSONDecoder() }

    /// Creates a client over an injected transport. Used by tests and by the
    /// app to share one session across HTTP and live views.
    public init(baseURL: URL, transport: HTTPTransport) {
        self.endpoints = Endpoints(baseURL: baseURL)
        self.transport = transport
    }

    /// Use ``URLSessionTransport/makeSession(configuration:)`` to share the
    /// exact session across all platforms, including FoundationNetworking.
    /// On FoundationNetworking, other sessions supply the configuration and
    /// cookie store for a separate guarded session. The supplied session's
    /// custom delegate receives no API callbacks, and calling
    /// `invalidateAndCancel()` on that session does not cancel API requests.
    public init(baseURL: URL, session: URLSession) {
        self.init(baseURL: baseURL, transport: URLSessionTransport(session: session))
    }

    /// Creates a client using the shared session's cookie store.
    public init(baseURLString: String) throws {
        guard let url = URL(string: baseURLString), url.scheme != nil, url.host != nil else {
            throw GolfAPIError.invalidBaseURL
        }
        self.init(baseURL: url, session: URLSession.shared)
    }

    // MARK: Operations

    /// Bootstraps the guest session (GET api/session).
    public func session() async throws -> Session {
        let request = try makeRequest(route: "api/session", method: "GET")
        let data = try await executeOnce(request)
        return try decode(Session.self, from: data)
    }

    /// Starts a house-practice room (POST api/solo). The avatar comes from the
    /// guest session; `best_of` is sent as an explicit null.
    public func practice(username: String) async throws -> RoomSnapshot {
        let session = try await self.session()
        let body: [String: Any] = [
            "username": username,
            "avatar": session.avatar,
            "house_rules": true,
            "practice": true,
            "best_of": NSNull(),
        ]
        let bodyData = try JSONSerialization.data(withJSONObject: body)
        return try await performRequest(route: "api/solo", method: "POST", body: bodyData, as: RoomSnapshot.self)
    }

    /// Fetches the current room snapshot (GET api/lobbies/{id}/state).
    public func state(roomID: String) async throws -> RoomSnapshot {
        try endpoints.validateRoomID(roomID)
        return try await performRequest(
            route: "api/lobbies/\(roomID)/state", method: "GET", as: RoomSnapshot.self
        )
    }

    /// Submits an intentional move (POST api/lobbies/{id}/action).
    public func send(_ move: Move, roomID: String) async throws -> RoomSnapshot {
        try endpoints.validateRoomID(roomID)
        let body = try encoder.encode(move)
        return try await performRequest(
            route: "api/lobbies/\(roomID)/action", method: "POST", body: body, as: RoomSnapshot.self
        )
    }

    // MARK: Internals

    /// Runs one request, refreshing the session a single time on 401 and then
    /// retrying once. A second 401 propagates; nothing loops.
    private func performRequest<T: Decodable>(
        route: String, method: String, body: Data? = nil, as type: T.Type
    ) async throws -> T {
        do {
            let request = try makeRequest(route: route, method: method, body: body)
            let data = try await executeOnce(request)
            return try decode(type, from: data)
        } catch let error as GolfAPIError where error == .unauthorized {
            _ = try await session()  // Refresh the session exactly once.
            let request = try makeRequest(route: route, method: method, body: body)
            let data = try await executeOnce(request)
            return try decode(type, from: data)
        }
    }

    /// Performs a single attempt: no automatic replay of ambiguous failures.
    private func executeOnce(_ request: URLRequest) async throws -> Data {
        let (data, response) = try await transport.data(for: request)
        try checkRedirect(response, requestURL: request.url)
        try checkStatus(response)
        return data
    }

    private func makeRequest(route: String, method: String, body: Data? = nil) throws -> URLRequest {
        let url = endpoints.url(route)
        var request = URLRequest(url: url)
        request.httpMethod = method
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        return request
    }

    private func checkStatus(_ response: HTTPURLResponse) throws {
        switch response.statusCode {
        case 200..<300:
            return
        case 401:
            throw GolfAPIError.unauthorized
        case 403:
            throw GolfAPIError.forbidden
        case 409:
            throw GolfAPIError.conflict
        case 422:
            throw GolfAPIError.validation
        default:
            throw GolfAPIError.http(status: response.statusCode)
        }
    }

    /// Classifies the original 3xx after the transport refuses to follow it.
    private func checkRedirect(_ response: HTTPURLResponse, requestURL: URL?) throws {
        guard (300..<400).contains(response.statusCode) else { return }
        guard let location = headerValue(response, "Location") else {
            throw GolfAPIError.invalidResponse
        }
        let target: URL
        if let absolute = URL(string: location), absolute.scheme != nil, absolute.host != nil {
            target = absolute
        } else if let requestURL, let resolved = URL(string: location, relativeTo: requestURL) {
            target = resolved.absoluteURL
        } else {
            throw GolfAPIError.invalidResponse
        }
        guard origin(of: target) != origin(of: endpoints.baseURL) else {
            throw GolfAPIError.invalidResponse
        }
        throw GolfAPIError.crossOriginRedirect(target)
    }

    private func headerValue(_ response: HTTPURLResponse, _ field: String) -> String? {
        for (key, value) in response.allHeaderFields {
            if let keyString = key as? String, keyString.caseInsensitiveCompare(field) == .orderedSame {
                return value as? String
            }
        }
        return nil
    }

    private func origin(of url: URL) -> String {
        let scheme = url.scheme?.lowercased() ?? ""
        let host = url.host?.lowercased() ?? ""
        var port = url.port
        if port == nil {
            switch scheme {
            case "https", "wss": port = 443
            case "http", "ws": port = 80
            default: break
            }
        }
        if let port {
            return "\(scheme)://\(host):\(port)"
        }
        return "\(scheme)://\(host)"
    }

    private func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try decoder.decode(type, from: data)
        } catch {
            throw GolfAPIError.decodingFailed
        }
    }
}
