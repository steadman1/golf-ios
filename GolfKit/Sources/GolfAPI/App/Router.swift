import Observation

/// Which page is on screen.
public enum Route: Hashable, Sendable {
    case home
    case table
}

@MainActor @Observable public final class Router {
    public private(set) var route: Route = .home

    public init() {}

    public func show(_ route: Route) {
        self.route = route
    }
}
