/// The design-system layer (DESIGN §5.1, §6.3): Theme tokens, the Sticker
/// family, core controls, `SheetHost`, `ToastHost`, backdrops — all SwiftUI.
///
/// Depends on `GolfAPI` only (and, downward through it, `GolfCore`). No
/// color literal appears outside `Theme` (§8.2); SwiftLint enforces it.
public enum GolfDesignScaffold: Sendable {
    /// Compile-time marker pinning this module's name.
    public static let moduleName: String = "GolfDesign"
}
