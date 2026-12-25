import CoreGraphics
import GolfDesign
import SwiftUI
import Testing

// M0 Task 14 contract — the toast's exact timing and drag math (plan Task 14;
// B §5.17; D1 §4.2; DESIGN §5.3, §8.6). The sheet's logic lives in
// `SheetToastTests.swift`, which also carries the `VirtualOverlayScheduler`
// these tests drive; the render half of both lives in
// `SheetToastRenderTests.swift`; the full side-by-side visual review is Task
// 15. Pinned here:
//
// - `ToastCenter` — D1 §4.2's exact milliseconds: 4200 ms auto-dismiss,
//   320 ms leave, 2500 ms spring-back resume, the |dx| > 60 || dy > 40 swipe
//   thresholds, the ¼-speed upward damping and the max(0.3, 1 − d/260) drag
//   opacity. NO stacking: a new toast replaces and restarts the timer.
// - The timing seam (DESIGN §14.8): every duration above is driven through an
//   injectable `OverlayScheduler`, so these tests are instant and exact — no
//   `Task.sleep`, no flakiness.

// MARK: - ToastCenter

/// D1 §4.2's exact milliseconds and the no-stacking rule: 4200 ms
/// auto-dismiss, 320 ms leave — and a new toast replaces the current one and
/// restarts its timer (the web overwrites `#toast`, app.js:420-431).
@Test @MainActor func testToastQueueTiming() {
    let scheduler = VirtualOverlayScheduler()
    let center = ToastCenter(scheduler: scheduler)
    #expect(center.message == nil)
    #expect(center.phase == .hidden)

    center.show("First")
    #expect(center.message == "First")
    #expect(center.phase == .visible)

    // 4200 ms: the auto-dismiss (app.js:430).
    scheduler.advance(by: 4.199)
    #expect(center.message == "First")
    #expect(center.phase == .visible, "still up at 4199 ms")
    scheduler.advance(by: 0.001)
    #expect(center.phase == .leaving, "4200 ms: leaving")

    // 320 ms after the dismissal starts: gone (app.js:443-446).
    scheduler.advance(by: 0.319)
    #expect(center.phase == .leaving)
    scheduler.advance(by: 0.001)
    #expect(center.message == nil)
    #expect(center.phase == .hidden)

    // A new toast replaces and restarts the timer — no stacking, no queue.
    center.show("A")
    scheduler.advance(by: 1.0)
    center.show("B")
    #expect(center.message == "B")
    scheduler.advance(by: 4.199)
    #expect(center.message == "B")
    #expect(center.phase == .visible)
    scheduler.advance(by: 0.001)
    #expect(center.phase == .leaving, "B's own 4200 ms restarted at its show")

    // A replacement while the first is mid-leave re-enters cleanly
    // (app.js:424-427 resets hidden/leaving/translate/opacity).
    center.show("C")
    scheduler.advance(by: 4.3)
    #expect(center.phase == .leaving)
    center.show("D")
    #expect(center.message == "D")
    #expect(center.phase == .visible, "re-entered, not stacked behind")
    scheduler.advance(by: 4.2)
    #expect(center.phase == .leaving)
    scheduler.advance(by: 0.32)
    #expect(center.message == nil)

    // The Close mark and a scrim-less dismissal: dismiss() starts the leave.
    center.show("E")
    center.dismiss()
    #expect(center.phase == .leaving)
    scheduler.advance(by: 0.32)
    #expect(center.message == nil)

    // Dismissing with no toast is a no-op.
    center.dismiss()
    #expect(center.message == nil)
}

/// The drag's timing: a short drag springs back and re-arms the toast for
/// another 2500 ms (app.js:486-489), and a drag in flight cancels the
/// auto-dismiss for its duration (app.js:468).
@Test @MainActor func testToastDragResumeAndCancel() {
    let scheduler = VirtualOverlayScheduler()
    let center = ToastCenter(scheduler: scheduler)

    // A short drag springs back and the toast stays another 2500 ms.
    center.show("F")
    center.dragBegan()
    center.dragMoved(CGSize(width: 10, height: 5))
    center.dragEnded()
    #expect(center.phase == .visible)
    #expect(center.dragOffset == .zero, "sprang back")
    scheduler.advance(by: 2.499)
    #expect(center.phase == .visible)
    scheduler.advance(by: 0.001)
    #expect(center.phase == .leaving, "2500 ms after the spring-back")
    scheduler.advance(by: 0.32)
    #expect(center.message == nil)

    // The drag cancels the auto-dismiss timer for its duration (app.js:468).
    center.show("G")
    center.dragBegan()
    scheduler.advance(by: 4.2)
    #expect(center.phase == .visible, "the auto-dismiss was cancelled by the drag")
    center.dragMoved(CGSize(width: 5, height: 2))
    center.dragEnded()
    scheduler.advance(by: 2.5)
    #expect(center.phase == .leaving)
}

/// The toast's named constants and the swipe math (B §5.17; D1 §4.2;
/// app.js:448-493).
@Test @MainActor func testToastConstantsAndSwipeMath() {
    #expect(ToastTiming.autoDismiss == 4.2)  // app.js:430
    #expect(ToastTiming.dismissDuration == 0.32)  // app.js:443-446
    #expect(ToastTiming.resumeAfterSpringBack == 2.5)  // app.js:488
    // swift-testing's `#expect` has a known bug comparing `CGFloat == Double`;
    // the wrap is the established workaround (PressRuleTests).
    #expect(Double(ToastTiming.swipeHorizontalThreshold) == 60)  // app.js:474
    #expect(Double(ToastTiming.swipeVerticalThreshold) == 40)  // app.js:474
    #expect(Double(ToastTiming.upwardDragDamping) == 0.25)  // dy/4, app.js:461
    #expect(Double(ToastTiming.dragOpacityFloor) == 0.3)  // app.js:470
    #expect(Double(ToastTiming.dragOpacityDistance) == 260)  // app.js:470

    // The drag follows the finger sideways and downwards, and only a little
    // upwards (app.js:459-462).
    #expect(
        ToastTiming.dragOffset(for: CGSize(width: 30, height: -40))
            == CGSize(width: 30, height: -10))
    #expect(
        ToastTiming.dragOffset(for: CGSize(width: -30, height: 20))
            == CGSize(width: -30, height: 20))

    // Opacity: max(0.3, 1 − distance/260) over the applied offset (app.js:470).
    #expect(ToastTiming.dragOpacity(for: CGSize(width: 130, height: 0)) == 0.5)
    #expect(ToastTiming.dragOpacity(for: CGSize(width: 300, height: 0)) == 0.3)
    #expect(ToastTiming.dragOpacity(for: .zero) == 1)

    // The release thresholds: |dx| > 60 || dy > 40 — strictly past (app.js:474).
    #expect(ToastTiming.dismissesOnRelease(dx: 61, dy: 0))
    #expect(!ToastTiming.dismissesOnRelease(dx: 60, dy: 0))
    #expect(ToastTiming.dismissesOnRelease(dx: 0, dy: 41))
    #expect(!ToastTiming.dismissesOnRelease(dx: 0, dy: 40))
    #expect(!ToastTiming.dismissesOnRelease(dx: 10, dy: 5))

    // The throw's direction: sideways when |dx| > dy, else down (app.js:481).
    #expect(ToastTiming.throwIsSideways(dx: 70, dy: 50))
    #expect(!ToastTiming.throwIsSideways(dx: 70, dy: 80))
    #expect(!ToastTiming.throwIsSideways(dx: 0, dy: 45))
}

/// The swipe release: past the thresholds the toast leaves the way it was
/// thrown (sideways or down); short of them it springs back.
@Test @MainActor func testToastSwipeRelease() {
    let scheduler = VirtualOverlayScheduler()
    let center = ToastCenter(scheduler: scheduler)

    // Sideways throw.
    center.show("side")
    center.dragBegan()
    center.dragMoved(CGSize(width: 70, height: 50))
    #expect(center.dragOffset == CGSize(width: 70, height: 50))
    center.dragEnded()
    #expect(center.phase == .leaving)
    #expect(center.exit == .sideways)
    scheduler.advance(by: 0.32)
    #expect(center.message == nil)

    // Down throw (dy past 40 but |dx| ≤ dy → down).
    center.show("down")
    center.dragBegan()
    center.dragMoved(CGSize(width: 0, height: 45))
    center.dragEnded()
    #expect(center.phase == .leaving)
    #expect(center.exit == .down)
    scheduler.advance(by: 0.32)
    #expect(center.message == nil)

    // A short drag springs back: offset and opacity reset, resume armed.
    center.show("short")
    center.dragBegan()
    center.dragMoved(CGSize(width: 55, height: 35))
    center.dragEnded()
    #expect(center.phase == .visible)
    #expect(center.exit == .none)
    #expect(center.dragOffset == .zero)
    #expect(center.dragOpacity == 1)
    scheduler.advance(by: 2.5)
    #expect(center.phase == .leaving)

    // Upward travel is damped to a quarter — it can never throw down.
    center.show("up")
    center.dragBegan()
    center.dragMoved(CGSize(width: 0, height: -200))
    #expect(center.dragOffset == CGSize(width: 0, height: -50))
    center.dragEnded()
    #expect(center.phase == .visible, "an upward drag springs back, never throws")

    // Drag state only exists with a visible toast up.
    let idle = ToastCenter(scheduler: VirtualOverlayScheduler())
    idle.dragBegan()
    idle.dragMoved(CGSize(width: 100, height: 100))
    idle.dragEnded()
    #expect(idle.message == nil)
    #expect(idle.phase == .hidden)
}
