import Foundation

public enum APIError: Error, Equatable, Sendable {
    /// The server refused. `detail` is its own message, shown to the player word for word.
    case http(status: Int, detail: String)
    /// No answer came. A move sent this way may or may not have been played.
    case unreachable(URLError.Code)
    /// The answer was not in a form this build can read.
    case unreadable
    /// The server pointed somewhere else. Never followed: the session cookie would go too.
    case redirected
    /// The server's address, or an id going into one, cannot be used.
    case invalidAddress

    /// The table moved on before the request got there, and nothing was done.
    public var isConflict: Bool {
        if case .http(status: 409, _) = self { true } else { false }
    }
}
