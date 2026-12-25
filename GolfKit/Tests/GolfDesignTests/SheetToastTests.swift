import GolfDesign
import SwiftUI
import Testing

// M0 Task 14 contract — the sheet presenter's logic (plan Task 14; B §5.15;
// D1 §4.5; DESIGN §5.3, §8.6). The toast's timing and drag math live in
// `ToastCenterTests.swift`; the render half of both lives in
// `SheetToastRenderTests.swift`; the full side-by-side visual review is Task
// 15. Pinned here:
//
// - `SheetPresenter` — one sheet at a time (web: `sheetRoot.innerHTML = html`,
//   app.js:635): present replaces, dismiss resets, the sticker freeze runs a
//   500 ms window from present (SHEET_RISE_MS + 50, app.js:641-644, 668).
// - The late-content gate (`fillSheet`, app.js:685-707): content arriving
//   while the sheet rises waits out the 450 ms rise, then goes in over the
//   220 ms fade; the freeze extends to the 340 ms `--glide` slide window.
// - The timing seam (DESIGN §14.8): every duration above is driven through an
//   injectable `OverlayScheduler` — the `VirtualOverlayScheduler` below — so
//   these tests are instant and exact, no `Task.sleep`, no flakiness;
//   `ToastCenterTests` drives the same scheduler.

// MARK: - The virtual scheduler (the seam's test driver)

/// A deterministic `OverlayScheduler`: time moves only when a test says so,
/// and works fire at their exact scheduled instant — the 4200/320/2500/450/
/// 500 ms timings are pinned to the millisecond without real waiting.
@MainActor
final class VirtualOverlayScheduler: OverlayScheduler {
    /// The deadline comparison's slack: a nanosecond, a million times below the
    /// smallest delta any test steps by (1 ms). `advance` accumulates binary
    /// floats, so a target meant to land exactly on a work's `fireAt` can miss
    /// it by an ulp (~1e-16 at these magnitudes); the slack lets a work fire
    /// when the clock truly has reached its deadline, without ever letting one
    /// fire early (a "not yet" step stops a full millisecond short).
    private static let deadlineSlack: TimeInterval = 1e-9

    private struct Entry {
        let id: OverlayTaskID
        let fireAt: TimeInterval
        let work: @MainActor () -> Void
        var cancelled = false
    }

    private(set) var now: TimeInterval = 0
    private var entries: [Entry] = []

    func schedule(delay: TimeInterval, _ work: @escaping @MainActor () -> Void) -> OverlayTaskID {
        let id = OverlayTaskID()
        entries.append(Entry(id: id, fireAt: now + delay, work: work))
        return id
    }

    func cancel(_ id: OverlayTaskID) {
        if let index = entries.firstIndex(where: { $0.id == id }) {
            entries[index].cancelled = true
        }
    }

    /// Moves the clock forward, firing every work due by the target in time
    /// order — a work scheduled by a firing work fires in the same pass when
    /// it is due by the target too.
    func advance(by delta: TimeInterval) {
        let target = now + delta
        while let next = entries.filter({
            !$0.cancelled && $0.fireAt <= target + Self.deadlineSlack
        })
        .min(by: { $0.fireAt < $1.fireAt }) {
            now = max(now, next.fireAt)
            entries.removeAll { $0.id == next.id }
            next.work()
        }
        now = target
    }
}

// MARK: - Test routes and sheets

/// A minimal `SheetRoute` for the presenter tests: a stable id and a fixed
/// content block (an invisible 240 pt column, so card heights are exact).
private struct TestSheetRoute: SheetRoute {
    let identifier: String
    var sheetID: AnyHashable { AnyHashable(identifier) }
    var sheetTitle: String { "Test sheet" }

    func makeSheetContent() -> AnyView {
        AnyView(Color.clear.frame(height: 240))
    }
}

/// The route the render tests present: a title plus the same fixed block.
struct RenderSheetRoute: SheetRoute {
    var sheetID: AnyHashable { "render-sheet" }
    var sheetTitle: String { "Settings" }

    func makeSheetContent() -> AnyView {
        AnyView(Color.clear.frame(height: 240))
    }
}

// MARK: - SheetPresenter

/// One sheet at a time: present replaces the active route (the web's
/// `sheetRoot.innerHTML = html`, app.js:635), dismiss resets, and the sticker
/// freeze runs its 500 ms window from each present.
@Test @MainActor func testSheetPresenterPresentsAndDismisses() {
    let scheduler = VirtualOverlayScheduler()
    let presenter = SheetPresenter(scheduler: scheduler)
    #expect(presenter.route == nil)
    #expect(presenter.lateContent == nil)
    #expect(!presenter.isEntering)

    presenter.present(TestSheetRoute(identifier: "a"))
    #expect(presenter.route?.sheetID == AnyHashable("a"))
    #expect(presenter.lateContent != nil)
    #expect(presenter.isEntering, "the stickers freeze while the sheet rises")

    // A re-present replaces the active route — a fresh open, fresh freeze.
    let firstHolder = presenter.lateContent
    presenter.present(TestSheetRoute(identifier: "b"))
    #expect(presenter.route?.sheetID == AnyHashable("b"))
    #expect(presenter.lateContent !== firstHolder, "a new sheet gets a new late-content holder")
    #expect(presenter.isEntering)

    // Re-presenting the SAME id also replaces (a fresh open restarts the rise).
    let secondHolder = presenter.lateContent
    presenter.present(TestSheetRoute(identifier: "b"))
    #expect(presenter.lateContent !== secondHolder)
    #expect(presenter.isEntering, "the rise restarted")

    // The freeze window: 500 ms from the last present (app.js:641-644).
    scheduler.advance(by: 0.499)
    #expect(presenter.isEntering)
    scheduler.advance(by: 0.001)
    #expect(!presenter.isEntering, "the 500 ms window (SHEET_RISE_MS + 50) is over")

    // dismiss resets everything; the web's closeSheet hides and empties at once.
    presenter.present(TestSheetRoute(identifier: "c"))
    presenter.dismiss()
    #expect(presenter.route == nil)
    #expect(presenter.lateContent == nil)
    #expect(!presenter.isEntering)

    // Dismissing with nothing open is a no-op.
    presenter.dismiss()
    #expect(presenter.route == nil)
}

/// The sheet's rise/fade/glide constants and the late-content gate's pure
/// math (B §5.15; app.js:668, 685-707).
@Test @MainActor func testSheetRiseTimings() {
    #expect(SheetRise.riseDuration == 0.45)  // SHEET_RISE_MS, app.js:668
    #expect(SheetRise.freezeDuration == 0.5)  // rise + 50 ms, app.js:641-644
    #expect(SheetRise.fadeDuration == 0.22)  // holder fade, app.js:700
    #expect(SheetRise.glideDuration == 0.34)  // grow slide, app.js:698
    #expect(SheetRise.growThreshold == 2)  // "grows by more than 2 px", app.js:696

    // The wait is the rise's remainder — never negative (app.js:704-706). The
    // remainder is a binary-float subtraction (0.45 − 0.44 is
    // 0.010000000000000009), so the contract is the value to nine decimals,
    // not bit-exact equality.
    #expect(abs(SheetRise.lateContentWait(arrivedAt: 0.1, openedAt: 0) - 0.35) < 1e-9)
    #expect(abs(SheetRise.lateContentWait(arrivedAt: 0.44, openedAt: 0) - 0.01) < 1e-9)
    #expect(abs(SheetRise.lateContentWait(arrivedAt: 0.45, openedAt: 0) - 0) < 1e-9)
    #expect(abs(SheetRise.lateContentWait(arrivedAt: 0.6, openedAt: 0) - 0) < 1e-9)
    #expect(abs(SheetRise.lateContentWait(arrivedAt: 1.2, openedAt: 0.8) - 0.05) < 1e-9)

    #expect(SheetRise.glides(growth: 2.001))
    #expect(!SheetRise.glides(growth: 2))
    #expect(!SheetRise.glides(growth: 0))
}

/// Content arriving while the sheet is still rising waits for the 450 ms rise
/// to finish before becoming visible, then the freeze extends to the 340 ms
/// slide window; content arriving after the rise goes in immediately
/// (B §5.15; D1 §4.5; app.js:685-707).
@Test @MainActor func testContentArrivingInOpenSheetWaits() throws {
    let scheduler = VirtualOverlayScheduler()
    let presenter = SheetPresenter(scheduler: scheduler)
    presenter.present(TestSheetRoute(identifier: "gate"))

    // The sheet opened at t = 0; content arrives at t = 0.1, mid-rise.
    scheduler.advance(by: 0.1)
    let holder = try #require(presenter.lateContent)
    holder.fill(Text("late content"))
    #expect(holder.filledContent == nil, "still waiting out the rise")

    // The wait is the rise's remainder: 450 − 100 = 350 ms → t = 0.45.
    scheduler.advance(by: 0.349)
    #expect(holder.filledContent == nil, "not a millisecond before the rise ends")
    scheduler.advance(by: 0.001)
    #expect(holder.filledContent != nil, "in, faded up over 220 ms")
    #expect(holder.isEntering, "the stickers hold still while it goes in")

    // The freeze runs to the 340 ms glide window (commit + 340 ms).
    scheduler.advance(by: 0.339)
    #expect(holder.isEntering)
    scheduler.advance(by: 0.001)
    #expect(holder.isEntering == false, "the motion window is over")

    // Content arriving AFTER the rise goes in immediately — no wait.
    let lateScheduler = VirtualOverlayScheduler()
    let latePresenter = SheetPresenter(scheduler: lateScheduler)
    latePresenter.present(TestSheetRoute(identifier: "immediate"))
    lateScheduler.advance(by: 0.5)  // the rise (and its freeze) are over
    let lateHolder = try #require(latePresenter.lateContent)
    lateHolder.fill(Text("immediate content"))
    #expect(lateHolder.filledContent != nil, "immediate content appears cleanly")
    #expect(lateHolder.isEntering, "the fade window still freezes the stickers")
    lateScheduler.advance(by: 0.34)
    #expect(lateHolder.isEntering == false)
}
