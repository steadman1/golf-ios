import Foundation

/// Reads the server address from launch arguments or `Info.plist`.
public struct AppConfiguration: Sendable {
    public let environment: APIEnvironment

    /// `-api-base-url <address>` beats Info.plist's `GolfAPIBaseURL`.
    public init(info: [String: Any], arguments: [String]) throws {
        let raw: String?
        if let index = arguments.firstIndex(of: "-api-base-url"),
            arguments.indices.contains(index + 1)
        {
            raw = arguments[index + 1]
        } else {
            raw = info["GolfAPIBaseURL"] as? String
        }
        guard let raw, let url = URL(string: raw) else {
            throw APIError.invalidAddress
        }
        self.environment = try APIEnvironment(baseURL: url)
    }
}
