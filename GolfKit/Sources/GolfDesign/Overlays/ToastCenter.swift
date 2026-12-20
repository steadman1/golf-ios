import CoreGraphics
import Foundation
import Observation
import SwiftUI

// M0 Task 14 — the toast's owner (plan Task 14; B §5.17; D1 §4.2; DESIGN
// §5.3, §8.6). The web owns one `#toast` element; `toast(text)` replaces its
// content and restarts the timer (app.js:420-431) — D1 §4.2 is explicit:
// "**No stacking**: a new toast replaces the text, restarts the entrance
// animation and restarts the timer." This file ports that owner and the
// swipe lifecycle beside it (app.js:448-493): a drag cancels the auto-dismiss
// and follows the finger (upward travel damped to a quarter) with the
// max(0.3, 1 − distance/260) opacity; a release past |dx| > 60 || dy > 40
// throws the toast away the way it was thrown, a shorter one springs back and
// re-arms 2500 ms. Every duration is a named constant (DESIGN §14.9) driven
// through the `OverlayScheduler` seam (DESIGN §14.8), so the tests pin the
// web's exact milliseconds without real waiting.

// MARK: - The toast's numbers (B §5.17; D1 §4.2)

/// The toast's timing and swipe math — the web's own numbers, as named
/// constants (DESIGN §14.9).
public enum ToastTiming {
    /// Auto-dismiss 4200 ms after the toast appears. // web: app.js:430
    public static let autoDismiss: TimeInterval = 4.2

    /// The leave runs 320 ms before the toast is removed. // web: app.js:443-446
    public static let dismissDuration: TimeInterval = 0.32

    /// After a short drag springs back, the toast stays another 2500 ms.
    /// // web: app.js:488
    public static let resumeAfterSpringBack: TimeInterval = 2.5

    /// The swipe-away thresholds: past 60 px sideways or 40 px down.
    /// // web: app.js:474
    public static let swipeHorizontalThreshold: CGFloat = 60

    /// The downward swipe threshold. // web: app.js:474
    public static let swipeVerticalThreshold: CGFloat = 40

    /// Upward travel is damped to a quarter — the toast follows the finger
    /// sideways and downwards, "and only a little upwards". // web: app.js:459-462
    public static let upwardDragDamping: CGFloat = 0.25

    /// The drag opacity floor. // web: app.js:470
    public static let dragOpacityFloor: CGFloat = 0.3

    /// The drag opacity's distance constant: 1 − distance/260. // web: app.js:470
    public static let dragOpacityDistance: CGFloat = 260

    /// The applied drag offset: the finger's translation, with upward travel
    /// damped to a quarter. // web: app.js:459-462
    ///
    /// - Parameter translation: the raw finger translation from the press.
    /// - Returns: the offset the toast actually takes.
    public static func dragOffset(for translation: CGSize) -> CGSize {
        CGSize(
            width: translation.width,
            height: translation.height < 0
                ? translation.height * upwardDragDamping : translation.height)
    }

    /// The drag opacity: max(0.3, 1 − distance/260) over the applied offset.
    /// // web: app.js:470
    ///
    /// - Parameter offset: the applied drag offset.
    /// - Returns: the toast's opacity while it is dragged.
    public static func dragOpacity(for offset: CGSize) -> CGFloat {
        max(dragOpacityFloor, 1 - hypot(offset.width, offset.height) / dragOpacityDistance)
    }

    /// Whether the release throws the toast away: |dx| > 60 || dy > 40 —
    /// strictly past (app.js:474).
    ///
    /// - Parameters:
    ///   - dx: the applied horizontal offset.
    ///   - dy: the applied vertical offset (damped upward).
    /// - Returns: true when the release dismisses.
    public static func dismissesOnRelease(dx: CGFloat, dy: CGFloat) -> Bool {
        abs(dx) > swipeHorizontalThreshold || dy > swipeVerticalThreshold
    }

    /// Whether a thrown toast leaves sideways (|dx| > dy) or down
    /// (app.js:481).
    ///
    /// - Parameters:
    ///   - dx: the applied horizontal offset.
    ///   - dy: the applied vertical offset (damped upward).
    /// - Returns: true when the throw is sideways.
    public static func throwIsSideways(dx: CGFloat, dy: CGFloat) -> Bool {
        abs(dx) > dy
    }
}

// MARK: - The toast's life

/// Where a toast is in its life (B §5.17; D1 §4.2).
public enum ToastPhase: Sendable, Equatable {
    /// No toast up.
    case hidden
    /// Up — the entrance (toast-in 0.4 s `--spring`, style.css:5894) is the
    /// view's; the center only tracks the life.
    case visible
    /// On its way out (app.js:436-447).
    case leaving
}

/// How a leaving toast exits (app.js:478-483).
public enum ToastExit: Sendable, Equatable {
    /// Not leaving.
    case none
    /// Slides down off the bottom of the screen — the default dismissal.
    case down
    /// Flung sideways, the way it was thrown.
    case sideways
}

// MARK: - The center (DESIGN §5.3)

/// The toasts' owner (DESIGN §5.3): one toast at a time — the web has one
/// `#toast` element, and `toast(text)` replaces its content and restarts the
/// timer (app.js:420-431; D1 §4.2: no stacking). It lives in the environment
/// (`\.toastCenter` — DESIGN §5.3 names it among the app-wide values a deep
/// view needs), drawn by `ToastHost` above the sheets (DESIGN §8.6: toasts draw
/// above sheets; the social-dialog exception draws above the toast, pending
/// the owner).
@Observable
@MainActor
public final class ToastCenter {
    /// The toast's text — nil when no toast is up.
    public private(set) var message: String?

    /// Where the toast is in its life.
    public private(set) var phase: ToastPhase = .hidden

    /// How a leaving toast exits.
    public private(set) var exit: ToastExit = .none

    /// Whether a drag is running.
    public private(set) var isDragging: Bool = false

    /// The applied drag offset — the finger's, damped upward (app.js:459-462).
    public private(set) var dragOffset: CGSize = .zero

    /// The drag opacity: max(0.3, 1 − distance/260), or 1 at rest
    /// (app.js:470).
    public private(set) var dragOpacity: CGFloat = 1

    /// Increments with every raise — the toast's identity. `ToastHost` keys
    /// the pill on it, so a replacement re-inserts and the entrance replays
    /// (the web forces a reflow to restart `toast-in`, app.js:425-427;
    /// DESIGN §14.13).
    public private(set) var showToken: Int = 0

    private let scheduler: any OverlayScheduler
    private var dismissTask: OverlayTaskID?

    /// Creates the center. Nonisolated so the app's `@State`-owned center
    /// builds from a nonisolated initializer; the scheduler seam takes the
    /// timing (DESIGN §14.8).
    public nonisolated init(scheduler: any OverlayScheduler = ContinuousOverlayScheduler()) {
        self.scheduler = scheduler
    }

    /// Raises a toast — replacing any up, restarting the entrance and the
    /// 4200 ms timer (app.js:420-431; D1 §4.2: no stacking).
    ///
    /// - Parameter message: the toast's text.
    public func show(_ message: String) {
        self.message = message
        showToken += 1
        phase = .visible
        exit = .none
        isDragging = false
        dragOffset = .zero
        dragOpacity = 1
        cancelDismiss()
        dismissTask = scheduler.schedule(delay: ToastTiming.autoDismiss) { [weak self] in
            self?.dismiss()
        }
    }

    /// Dismisses the toast — it leaves and is removed 320 ms later
    /// (app.js:436-447). A dismissal while already leaving restarts the 320 ms
    /// timer (app.js:443-446 re-runs). A no-op with no toast up.
    public func dismiss() {
        guard message != nil else { return }
        cancelDismiss()
        phase = .leaving
        if exit == .none {
            exit = .down
        }
        dismissTask = scheduler.schedule(delay: ToastTiming.dismissDuration) { [weak self] in
            self?.remove()
        }
    }

    /// A press on the toast begins a drag: the auto-dismiss timer is cancelled
    /// for its duration (app.js:466-469). Only a visible toast can be grabbed —
    /// a leaving toast completes its exit (the ledger's ruling).
    public func dragBegan() {
        guard message != nil, phase == .visible else { return }
        cancelDismiss()
        isDragging = true
    }

    /// The drag follows the finger: the offset is applied as-is sideways and
    /// downwards, upward travel damped to a quarter; the opacity is
    /// max(0.3, 1 − distance/260) (app.js:459-471).
    ///
    /// - Parameter translation: the raw finger translation from the press.
    public func dragMoved(_ translation: CGSize) {
        guard isDragging else { return }
        dragOffset = ToastTiming.dragOffset(for: translation)
        dragOpacity = ToastTiming.dragOpacity(for: dragOffset)
    }

    /// The release: past |dx| > 60 || dy > 40 the toast leaves the way it was
    /// thrown — sideways when |dx| > dy, else down (app.js:472-483); shorter,
    /// it springs back and stays another 2500 ms (app.js:484-489).
    public func dragEnded() {
        guard isDragging else { return }
        isDragging = false
        let dx = dragOffset.width
        let dy = dragOffset.height
        if ToastTiming.dismissesOnRelease(dx: dx, dy: dy) {
            // Off it goes, the way it was thrown — the drag offset stays as
            // the exit's starting point (app.js:480-482).
            exit = ToastTiming.throwIsSideways(dx: dx, dy: dy) ? .sideways : .down
            dismiss()
        } else {
            // A short drag springs back: the offset and opacity reset (the
            // view animates them home), and the toast stays another 2500 ms.
            dragOffset = .zero
            dragOpacity = 1
            dismissTask = scheduler.schedule(
                delay: ToastTiming.resumeAfterSpringBack
            ) { [weak self] in
                self?.dismiss()
            }
        }
    }

    private func cancelDismiss() {
        if let dismissTask {
            scheduler.cancel(dismissTask)
        }
        dismissTask = nil
    }

    private func remove() {
        dismissTask = nil
        message = nil
        phase = .hidden
        exit = .none
        isDragging = false
        dragOffset = .zero
        dragOpacity = 1
    }
}

// MARK: - The environment (DESIGN §5.3)

/// The environment key carrying the app's `ToastCenter` (DESIGN §5.3).
/// Optional for the same reason `SheetPresenterKey` is: a `@MainActor` class
/// cannot serve a nonisolated default instance, and a shared default would be
/// a de-facto singleton (§14.5).
public struct ToastCenterKey: EnvironmentKey {
    /// No center injected.
    public static let defaultValue: ToastCenter? = nil
}

extension EnvironmentValues {
    /// The app's toast center (DESIGN §5.3).
    public var toastCenter: ToastCenter? {
        get { self[ToastCenterKey.self] }
        set { self[ToastCenterKey.self] = newValue }
    }
}

extension View {
    /// Sets the toast center for this subtree (DESIGN §5.3).
    ///
    /// - Parameter center: the center the hosts and deep views read.
    /// - Returns: a view wearing `center`.
    public func golfToastCenter(_ center: ToastCenter) -> some View {
        environment(\.toastCenter, center)
    }
}
