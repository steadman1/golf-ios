import Foundation

/// Where a GolfBot server is, base path included (`https://…/golf/`). Every other
/// address is worked out from it (DESIGN §9.2).
public struct APIEnvironment: Hashable, Sendable {
    public let baseURL: URL

    /// - Throws: ``APIError/invalidAddress`` without a host, or with a scheme other
    ///   than `http` and `https`.
    public init(baseURL: URL) throws {
        guard baseURL.host?.isEmpty == false,
            ["http", "https"].contains(baseURL.scheme?.lowercased())
        else { throw APIError.invalidAddress }
        self.baseURL = baseURL
    }

    /// The address of a path made up of `segments`. Each is escaped, so an id from the
    /// server can never lead to a different route.
    func url(_ segments: [String], query: [URLQueryItem] = []) throws -> URL {
        guard var address = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            throw APIError.invalidAddress
        }
        var path = address.percentEncodedPath
        while path.hasSuffix("/") { path.removeLast() }
        for segment in segments {
            guard !segment.isEmpty, segment != ".", segment != "..",
                let escaped = segment.addingPercentEncoding(withAllowedCharacters: .urlSegment)
            else { throw APIError.invalidAddress }
            path += "/" + escaped
        }
        address.percentEncodedPath = path
        address.queryItems = query.isEmpty ? nil : query
        guard let url = address.url else { throw APIError.invalidAddress }
        return url
    }

    /// A table's socket: the same host, port and base path, on `ws` or `wss`.
    func socketURL(tableID: String) throws -> URL {
        let page = try url(["ws", tableID])
        guard var address = URLComponents(url: page, resolvingAgainstBaseURL: false) else {
            throw APIError.invalidAddress
        }
        address.scheme = page.scheme?.lowercased() == "http" ? "ws" : "wss"
        guard let url = address.url else { throw APIError.invalidAddress }
        return url
    }
}

extension CharacterSet {
    /// RFC 3986 "unreserved": what needs no escaping anywhere in a URL.
    fileprivate static let urlSegment = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
}
