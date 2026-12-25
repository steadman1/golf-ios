/// The offline game (DESIGN §5.1, §6.7): the `OfflineTable` actor over a
/// CPython 3.14 shim (PEP 730) that runs GolfBot's own `offline_table.py`
/// bundle at the commit pinned in `WEB_COMMIT`. The only target that links
/// libPython, and the one exception to macOS testability — it builds and
/// tests for iOS and the simulator only.
///
/// Depends on `GolfAPI`. `GolfTable` and `GolfFeatures` use it through a
/// protocol, so every online feature is unaffected by its absence.
public enum GolfEngineScaffold: Sendable {
    /// Compile-time marker pinning this module's name.
    public static let moduleName: String = "GolfEngine"
}
