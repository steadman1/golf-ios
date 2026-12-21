import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Resolves the HTTP and WebSocket routes of a GolfBot deployment.
///
/// The base URL is the deployment root (for example `https://golf.test`) or a
/// deployment served under a path prefix (for example `https://golf.test/golf/`).
/// The prefix is preserved on every route. The WebSocket URL is resolved under
/// the same host, port and prefix before any session cookie is attached, and
/// room identifiers are validated so they cannot inject path segments or
/// percent escapes.
public struct Endpoints: Sendable {
    public let baseURL: URL

    public init(baseURL: URL) {
        self.baseURL = baseURL
    }

    /// Resolves a relative HTTP route (for example `api/session`) against the
    /// deployment base, preserving any path prefix.
    public func url(_ route: String) -> URL {
        baseURL.appendingPathComponent(route)
    }

    /// Resolves the room's WebSocket route under the base host, port and prefix.
    ///
    /// Throws ``GolfAPIError/invalidRoomID(_:)`` for identifiers containing
    /// slashes, dot segments or percent escapes, and ``GolfAPIError/invalidEndpoint``
    /// when the resolved target does not match the base host and port.
    public func socket(roomID: String) throws -> URL {
        try validateRoomID(roomID)
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            throw GolfAPIError.invalidEndpoint
        }
        let baseScheme = baseURL.scheme?.lowercased()
        components.scheme = (baseScheme == "http") ? "ws" : "wss"

        // Build an absolute path (leading "/") so URLComponents.url can resolve
        // it: a root deployment has an empty or "/" base path, and a path that
        // does not begin with "/" makes URLComponents.url return nil once a host
        // is present.
        var basePath = components.path
        if !basePath.hasPrefix("/") {
            basePath = "/" + basePath
        }
        if !basePath.hasSuffix("/") {
            basePath += "/"
        }
        components.path = basePath + "ws/" + roomID

        guard let url = components.url else {
            throw GolfAPIError.invalidEndpoint
        }
        // Verify the final host and port before a session is attached.
        guard url.host == baseURL.host, url.port == baseURL.port else {
            throw GolfAPIError.invalidEndpoint
        }
        return url
    }

    /// Rejects room identifiers that could inject path segments or escapes.
    ///
    /// Shared by the WebSocket route and the HTTP lobby routes so a room
    /// identifier can never traverse the path on either transport.
    func validateRoomID(_ roomID: String) throws {
        guard !roomID.isEmpty else {
            throw GolfAPIError.invalidRoomID(roomID)
        }
        for scalar in roomID.unicodeScalars {
            if scalar == "/" || scalar == "%" || scalar == "." || scalar == "\\" {
                throw GolfAPIError.invalidRoomID(roomID)
            }
            // Control characters and spaces (0x00...0x20, DEL) are rejected.
            if scalar.value < 0x21 || scalar.value == 0x7F {
                throw GolfAPIError.invalidRoomID(roomID)
            }
        }
    }
}