/// Layer 1 of the GolfKit module graph (DESIGN §5.1, §6.1): models (Codable),
/// `MoveDeriver`, `TableDiff`, `SpringIntegrator`, `PointerStateMachine`,
/// `TableLayout`, `RoughEdge`, `HomePager`, formatters, Preferences —
/// Foundation and CoreGraphics only; no SwiftUI, no UIKit.
///
/// Depends on no other GolfKit module. `Unit` and the `UnitKey` environment
/// value land here first (M0 Task 3); the rest of the layer follows in the
/// milestones that need it.
public enum GolfCoreScaffold: Sendable {
    /// Compile-time marker pinning this module's name, consumed by
    /// `ScaffoldTests` until the real types land.
    public static let moduleName: String = "GolfCore"
}
