/// The table layer (DESIGN §5.1, §6.4): `TableStore`, `TableView`,
/// `CardMotionEngine`, `TableAnimator`, `TableInputRecognizer`, results, the
/// rules sheet, emotes, the move clock, puzzle and race overlays, the coach,
/// the draft.
///
/// Depends on `GolfDesign`, which carries it down to `GolfAPI` and `GolfCore`.
public enum GolfTableScaffold: Sendable {
    /// Compile-time marker pinning this module's name.
    public static let moduleName: String = "GolfTable"
}
