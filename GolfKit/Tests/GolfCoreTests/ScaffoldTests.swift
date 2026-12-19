import GolfCore
import Testing

/// M0 Task 1 scaffold check: the package graph resolves, `GolfCore` compiles
/// under Swift 6 strict concurrency, and its placeholder type is importable.
///
/// Real types land here in later tasks — `Unit` and the `UnitKey` environment
/// value in M0 Task 3, then the rest of DESIGN §6.1 — and this test is
/// replaced by the real GolfCore test suite as that happens.
@Test func golfCoreScaffoldPlaceholder() {
    #expect(GolfCoreScaffold.moduleName == "GolfCore")
}
