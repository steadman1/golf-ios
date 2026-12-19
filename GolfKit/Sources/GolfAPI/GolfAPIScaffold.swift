/// Layer 2 of the GolfKit module graph (DESIGN §5.1, §6.2): `APIClient`,
/// endpoints, `SessionStore`, `TableConnection` (WebSocket),
/// `PresenceService`, the `PushRegistrar` protocol.
///
/// Depends on `GolfCore` only, and compiles for macOS so the contract tests
/// (`swift test` against a local server) run anywhere (DESIGN §15.1).
public enum GolfAPIScaffold: Sendable {
    /// Compile-time marker pinning this module's name.
    public static let moduleName: String = "GolfAPI"
}
