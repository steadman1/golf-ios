import Foundation
import Observation
import SwiftUI

// M0 Task 14 — the sheet's side of the overlay stack (plan Task 14; B §5.15;
// D1 §4.5; DESIGN §5.3, §8.6). The web owns one `#sheet` element whose
// `innerHTML` each `openSheet` replaces (app.js:635): one sheet at a time, no
// stack, no exit animation (`closeSheet()` hides and empties at once,
// app.js:760-775). This file ports that owner — `SheetPresenter` — plus the
// pieces the web keeps beside it:
//
// - `SheetRoute` — `openSheet(html)` as a value: a stable identity and the
//   sheet's content, erased to `AnyView` at the boundary (an associated-type
//   view builder cannot be opened from an existential — probed on this
//   toolchain);
// - `SheetRise` — the rise/freeze/fade/glide numbers (SHEET_RISE_MS and its
//   +50 ms freeze, app.js:641-644, 668; `fillSheet`'s 220/340 ms motion,
//   app.js:698-706);
// - `SheetLateContent` — `fillSheet(holder, html)` (app.js:685-707): content
//   arriving mid-rise waits for the rise, then goes in;
// - `OverlayScheduler` — the timing seam (DESIGN §14.8): the app runs real
//   time, the tests drive a virtual clock, so every duration is pinned to the
//   millisecond without `Task.sleep` flakiness.

// MARK: - The scheduling seam (DESIGN §14.8)

/// The handle a scheduler returns for a scheduled work — the seam's
/// cancellation token.
public struct OverlayTaskID: Hashable, Sendable {
    /// The scheduled work's identity.
    private let raw: UUID

    /// Creates a new task handle.
    public init() {
        raw = UUID()
    }
}

/// The overlays' scheduling seam (DESIGN §14.8 — a protocol where a fake is
/// needed for tests). The sheet's rise/freeze windows and the toast's
/// 4200/320/2500 ms timers all run through it: the app uses real time
/// (`ContinuousOverlayScheduler`), the tests drive a virtual clock, and the
/// web's exact milliseconds are pinned without real waiting.
@MainActor
public protocol OverlayScheduler: Sendable {
    /// Seconds on the scheduler's clock — monotonic since its epoch.
    var now: TimeInterval { get }

    /// Schedules `work` to run `delay` seconds from now.
    ///
    /// - Parameters:
    ///   - delay: the seconds to wait — negative values run immediately.
    ///   - work: what runs on the main actor when the delay is up.
    /// - Returns: the handle `cancel(_:)` takes.
    func schedule(delay: TimeInterval, _ work: @escaping @MainActor () -> Void) -> OverlayTaskID

    /// Cancels a scheduled work — a cancelled work never runs.
    ///
    /// - Parameter id: the handle `schedule(delay:_:)` returned.
    func cancel(_ id: OverlayTaskID)
}

/// The production scheduler (DESIGN §14.8): main-actor tasks over
/// `ContinuousClock`'s sleep. The overlays' timers and the stickers' idle
/// drift read the same monotonic time (`IdleClock`), so a sheet's windows and
/// its stickers' phase share one clock.
@MainActor
public final class ContinuousOverlayScheduler: OverlayScheduler {
    private var tasks: [OverlayTaskID: Task<Void, Never>] = [:]

    /// Creates the scheduler. Nonisolated so an app's `@State`-owned presenter
    /// can build its default from a nonisolated initializer — a nonisolated
    /// init may only touch the class's constant-initialised storage.
    public nonisolated init() {}

    /// Seconds on the shared clock right now (B §4.7's clock; `IdleClock`).
    public var now: TimeInterval {
        IdleClock.now()
    }

    /// Schedules `work` after `delay` seconds.
    public func schedule(
        delay: TimeInterval, _ work: @escaping @MainActor () -> Void
    ) -> OverlayTaskID {
        let id = OverlayTaskID()
        let task = Task { @MainActor in
            let nanoseconds = UInt64(max(0, delay) * 1_000_000_000)
            try? await Task.sleep(nanoseconds: nanoseconds)
            guard !Task.isCancelled else { return }
            work()
        }
        tasks[id] = task
        return id
    }

    /// Cancels a scheduled work.
    public func cancel(_ id: OverlayTaskID) {
        tasks[id]?.cancel()
        tasks[id] = nil
    }
}

// MARK: - The route

/// A sheet's content route — the web's `openSheet(html)` (app.js:629) as a
/// value: a stable identity and the sheet's content. The content is erased to
/// `AnyView` at the boundary: the presenter and the host carry `any
/// SheetRoute`, and an associated-type view builder cannot be opened from an
/// existential (probed on this toolchain). Routes are `Sendable` value types —
/// the id and whatever the content captures (M1's player card captures the
/// player; DESIGN §14.3: models are Sendable value types).
@MainActor
public protocol SheetRoute: Sendable {
    /// The sheet's stable identity — presenting the same id again replaces the
    /// active sheet rather than stacking (DESIGN §14.13: stable identity for
    /// every dynamic view).
    var sheetID: AnyHashable { get }

    /// The sheet's title — the web's `h2` (app.js:2363-2410's sheet heads;
    /// style.css:3873-3876).
    var sheetTitle: String { get }

    /// The sheet's content, built when the host draws it.
    func makeSheetContent() -> AnyView
}

/// A `SheetRoute` built from a `@ViewBuilder` closure — the one-liner the
/// gallery and the previews use:
///
///     AnySheetRoute(id: "settings") { SettingsSheet() }
public struct AnySheetRoute: SheetRoute {
    /// The sheet's identity — the closure's `id`.
    public let sheetID: AnyHashable

    /// The sheet's title — the web's `h2`.
    public let sheetTitle: String

    private let content: @MainActor @Sendable () -> AnyView

    /// Creates a route from an identity, a title and a view-builder closure.
    ///
    /// - Parameters:
    ///   - id: the sheet's stable identity.
    ///   - title: the sheet's title.
    ///   - content: the sheet's content, built on the main actor.
    public init<ID: Hashable, Content: View>(
        id: ID,
        title: String,
        @ViewBuilder content: @escaping @MainActor @Sendable () -> Content
    ) {
        sheetID = AnyHashable(id)
        sheetTitle = title
        self.content = { AnyView(content()) }
    }

    /// The route's content.
    public func makeSheetContent() -> AnyView {
        content()
    }
}

// MARK: - The rise's numbers (B §5.15; D1 §4.5)

/// The sheet's rise, freeze and late-content timings — the web's own numbers,
/// as named constants (DESIGN §14.9: timings as named constants).
public enum SheetRise {
    /// How long the sheet takes to rise into place: `SHEET_RISE_MS = 450`.
    /// // web: app.js:668
    public static let riseDuration: TimeInterval = 0.45

    /// The stickers' freeze window: the rise plus 50 ms — `entering` comes off
    /// at SHEET_RISE_MS + 50 (app.js:641-644).
    public static let freezeDuration: TimeInterval = 0.5

    /// Late content fades in over 220 ms, ease-out. // web: app.js:700
    public static let fadeDuration: TimeInterval = 0.22

    /// A sheet that grows slides up by the growth over 340 ms `--glide`.
    /// // web: app.js:698
    public static let glideDuration: TimeInterval = 0.34

    /// The freeze after a late-content fill runs to the glide window — the
    /// longest of the web's two paths (340 ms with the slide, a 240 ms timeout
    /// without; app.js:702-706). One window keeps the seam simple and errs
    /// conservative (the ledger's ruling).
    public static let fillFreezeDuration: TimeInterval = 0.34

    /// A growth of more than 2 px counts as "the sheet grew". // web: app.js:696
    public static let growThreshold: Double = 2

    /// How long content arriving at `arrivedAt` waits for the sheet's rise —
    /// opened at `openedAt` — to finish: the rise's remainder, never negative.
    /// // web: app.js:704-706
    ///
    /// - Parameters:
    ///   - arrivedAt: when the content arrived, on the scheduler's clock.
    ///   - openedAt: when the sheet was presented, on the same clock.
    /// - Returns: the seconds to wait — 0 once the rise is over.
    public static func lateContentWait(
        arrivedAt: TimeInterval, openedAt: TimeInterval
    ) -> TimeInterval {
        max(0, riseDuration - (arrivedAt - openedAt))
    }

    /// Whether a growth of `growth` pt slides the sheet up. // web: app.js:696
    ///
    /// - Parameter growth: the sheet's height change in points.
    /// - Returns: true when the growth passes the 2 px threshold.
    public static func glides(growth: Double) -> Bool {
        growth > growThreshold
    }
}

// MARK: - The late-content holder (fillSheet)

/// Content that loads into an already-open sheet — the native shape of the
/// web's `fillSheet(holder, html)` (app.js:685-707; B §5.15). The route places
/// it where loaded content goes; whoever loads the content calls `fill` when
/// it arrives. The gate: content arriving while the sheet still rises waits
/// out the rise, then goes in; `SheetHost` fades it in over 220 ms and slides
/// a growing sheet up by the growth over 340 ms `--glide`, its stickers held
/// still meanwhile (`isEntering`). With Reduce Motion the host simply shows
/// it (app.js:693-694; D1 §4.5).
@Observable
@MainActor
public final class SheetLateContent {
    /// What has been filled in — nil while the sheet waits out its rise.
    public private(set) var filledContent: AnyView?

    /// Whether the fill's motion is running: the content is fading in (and the
    /// sheet may be sliding), and the stickers hold still (B §5.15).
    public private(set) var isEntering: Bool = false

    private let scheduler: any OverlayScheduler
    private let openedAt: TimeInterval
    private var pendingContent: AnyView?
    private var fillTask: OverlayTaskID?
    private var freezeTask: OverlayTaskID?

    init(scheduler: any OverlayScheduler, openedAt: TimeInterval) {
        self.scheduler = scheduler
        self.openedAt = openedAt
    }

    /// Puts `content` in — after the rise, if the sheet is still rising
    /// (app.js:704-706). Filling again replaces what is pending.
    ///
    /// - Parameter content: the loaded content.
    public func fill(_ content: some View) {
        pendingContent = AnyView(content)
        let wait = SheetRise.lateContentWait(arrivedAt: scheduler.now, openedAt: openedAt)
        if wait > 0 {
            fillTask = scheduler.schedule(delay: wait) { [weak self] in
                self?.commit()
            }
        } else {
            commit()
        }
    }

    /// Cancels a pending fill and freeze — the sheet closed before their time.
    func cancelPending() {
        if let fillTask {
            scheduler.cancel(fillTask)
        }
        if let freezeTask {
            scheduler.cancel(freezeTask)
        }
        fillTask = nil
        freezeTask = nil
    }

    private func commit() {
        guard let pendingContent else { return }
        fillTask = nil
        filledContent = pendingContent
        self.pendingContent = nil
        isEntering = true
        // The freeze runs to the glide window; the host's slide (when the
        // sheet grows) finishes inside it (the ledger's ruling).
        freezeTask = scheduler.schedule(delay: SheetRise.fillFreezeDuration) { [weak self] in
            self?.isEntering = false
        }
    }
}

// MARK: - The presenter (DESIGN §5.3)

/// The open sheet's owner (DESIGN §5.3): one sheet at a time — the web has one
/// `#sheet` element whose `innerHTML` each `openSheet` replaces (app.js:635),
/// so presenting replaces and there is no stack. It lives in the environment
/// (`\.sheetPresenter`; DESIGN §5.3, §8.6), drawn by `SheetHost`.
///
/// The sticker freeze rides along: `isEntering` is true from each present
/// through the 500 ms window (the rise plus 50 ms — app.js:641-644), which
/// `SheetHost` turns into the `sheetEntering` environment value that holds the
/// sheet's stickers still (B §5.15; the gate lives in `IdleDriftModifier`).
@Observable
@MainActor
public final class SheetPresenter {
    /// The open sheet's route — nil when no sheet is up.
    public private(set) var route: (any SheetRoute)?

    /// Whether the sheet's stickers are held still: the rise's freeze window,
    /// or a late-content fill's motion (B §5.15).
    public private(set) var isEntering: Bool = false

    /// The open sheet's late-content holder (B §5.15; app.js:685-707) — nil
    /// when no sheet is up.
    public private(set) var lateContent: SheetLateContent?

    /// Increments with every present — the presentation's identity. `SheetHost`
    /// keys the sheet on it, so a re-present is a fresh insert and the rise
    /// replays (the web's `openSheet` restarts `sheet-in` every time,
    /// app.js:640; DESIGN §14.13).
    public private(set) var openToken: Int = 0

    private let scheduler: any OverlayScheduler
    private var openedAt: TimeInterval = 0
    private var enteringTask: OverlayTaskID?

    /// Creates the presenter. Nonisolated so the app's `@State`-owned
    /// presenter builds from a nonisolated initializer (DESIGN §14.8's seam
    /// takes the scheduler; the app passes the default).
    public nonisolated init(scheduler: any OverlayScheduler = ContinuousOverlayScheduler()) {
        self.scheduler = scheduler
    }

    /// Presents `sheet`, replacing whatever is up — a fresh open: the rise
    /// restarts and the freeze window runs from now (app.js:629-646).
    ///
    /// - Parameter sheet: the sheet's route.
    public func present(_ sheet: any SheetRoute) {
        if let enteringTask {
            scheduler.cancel(enteringTask)
        }
        route = sheet
        openToken += 1
        openedAt = scheduler.now
        lateContent = SheetLateContent(scheduler: scheduler, openedAt: openedAt)
        isEntering = true
        enteringTask = scheduler.schedule(delay: SheetRise.freezeDuration) { [weak self] in
            self?.isEntering = false
        }
    }

    /// Closes the sheet — the web's `closeSheet()` hides and empties at once,
    /// no exit animation (app.js:760-775; B §5.15). A no-op with no sheet up.
    public func dismiss() {
        if let enteringTask {
            scheduler.cancel(enteringTask)
        }
        enteringTask = nil
        lateContent?.cancelPending()
        lateContent = nil
        route = nil
        isEntering = false
    }
}

// MARK: - The environment (DESIGN §5.3)

/// The environment key carrying the app's `SheetPresenter` (DESIGN §5.3).
/// Optional: a `@MainActor` class cannot serve a nonisolated default instance,
/// and a shared default would be a de-facto singleton with shared mutable
/// state (§14.5) — hosts render nothing until the composition root injects
/// one.
public struct SheetPresenterKey: EnvironmentKey {
    /// No presenter injected.
    public static let defaultValue: SheetPresenter? = nil
}

extension EnvironmentValues {
    /// The app's sheet presenter (DESIGN §5.3).
    public var sheetPresenter: SheetPresenter? {
        get { self[SheetPresenterKey.self] }
        set { self[SheetPresenterKey.self] = newValue }
    }
}

extension View {
    /// Sets the sheet presenter for this subtree (DESIGN §5.3).
    ///
    /// - Parameter presenter: the presenter the hosts and deep views read.
    /// - Returns: a view wearing `presenter`.
    public func golfSheetPresenter(_ presenter: SheetPresenter) -> some View {
        environment(\.sheetPresenter, presenter)
    }
}
