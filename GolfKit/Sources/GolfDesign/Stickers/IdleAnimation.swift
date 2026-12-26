import GolfCore
import SwiftUI

/// The process's shared drift clock (B §4.7 "One shared clock"; DESIGN
/// §8.3). The web folds the page's age into every sticker's idle delay, so
/// the drift of a given sticker at time T is a pure function of its seed —
/// redrawing a sticker continues its drift instead of restarting it. Natively
/// every sticker reads this clock, so redrawing — or recreating — a sticker
/// picks its drift up at the moment the shared clock says it should be.
///
/// The epoch is the first reading of this clock (launch, in practice: the
/// app builds its first scene before any sticker appears). It is an
/// immutable constant, not a service (DESIGN §14.5): captured once through a
/// thread-safe static `let`, and `ContinuousClock` keeps it monotonic across
/// system clock changes.
public enum IdleClock: Sendable {
    private static let epoch = ContinuousClock.now

    /// Seconds on the shared clock right now — monotonic since the epoch.
    public static func now() -> TimeInterval {
        let components = epoch.duration(to: .now).components
        return Double(components.seconds) + Double(components.attoseconds) / 1e18
    }
}

/// The environment key carrying `--idle-scale` (B §4.7): the factor that
/// turns a sticker's whole drift down — 1 is the usual amount, arched titles
/// drift at half (style.css:7307-7313; B §4.7).
public struct IdleScaleKey: EnvironmentKey {
    /// Full drift — the keyframes' `var(--idle-scale, 1)` (style.css:867).
    public static let defaultValue: Double = 1
}

/// The environment key holding a sheet's stickers still while it is entering
/// (B §5.15's `.sheet.entering`; style.css:5529-5535). `SheetPresenter` sets
/// it for the 500 ms rise window and a late-content fill's motion; the
/// `IdleDriftModifier` reads it beside Reduce Motion and Low Power — the
/// third reason a sticker does not drift. The web's reason is Safari's (a
/// drifting sticker is its own layer, redrawn into the moving sheet every
/// frame); the visual is the point — the stickers hold still while the sheet
/// rises and copies once it lands (B §6.7's note; the plan's Task 14).
public struct SheetEnteringKey: EnvironmentKey {
    /// Not entering — the normal world.
    public static let defaultValue: Bool = false
}

extension EnvironmentValues {
    /// The current `--idle-scale` (B §4.7).
    public var idleScale: Double {
        get { self[IdleScaleKey.self] }
        set { self[IdleScaleKey.self] = newValue }
    }

    /// Whether a sheet is entering — its stickers hold still (B §5.15).
    public var sheetEntering: Bool {
        get { self[SheetEnteringKey.self] }
        set { self[SheetEnteringKey.self] = newValue }
    }
}

extension View {
    /// Sets `--idle-scale` for this subtree — arched titles pass 0.5
    /// (B §4.7; style.css:7307-7313).
    ///
    /// - Parameter scale: the factor every drift amplitude multiplies by.
    /// - Returns: a view whose stickers drift at `scale` of their full motion.
    public func idleScale(_ scale: Double) -> some View {
        environment(\.idleScale, scale)
    }
}

/// The idle drift's loop animation (B §4.7; DESIGN §8.3).
///
/// Under `repeatForever(autoreverses: false)` the render driver calls
/// `animate` every frame with the elapsed time since the animation began —
/// verified on this toolchain: the time runs on continuously and the
/// animation never completes — and this returns the shared-clock time for
/// that moment, `anchor + elapsed`. The animatable value is therefore the
/// drift clock itself, and the pose comes from `IdleDrift.pose`'s closed
/// form of the CSS `@keyframes idle` loop (style.css:866-881): alternating
/// legs eased with `cubic-bezier(0.42, 0, 0.58, 1)` — never SwiftUI's
/// `.easeInOut` preset (DESIGN §8.3).
///
/// The anchor carries a large negative offset (see `IdleDriftModifier`). The
/// trigger animates 0 → 1, so scaling the target by `anchor + elapsed`
/// yields the time itself; the offset keeps the animated value far below the
/// target so the loop never "completes" — a value at or past the target
/// snaps the animation to the target and stops it (verified on this
/// toolchain). Because the pose is periodic in time, the offset shifts every
/// sticker's phase by the same constant: relative phases — and the
/// shared-clock property — survive it.
struct IdleDriftLoopAnimation: CustomAnimation {
    /// The shared-clock time the animation is anchored to (B §4.7).
    let anchor: Double

    func animate<V>(value: V, time: TimeInterval, context: inout AnimationContext<V>) -> V?
    where V: VectorArithmetic {
        value.scaled(by: anchor + time)
    }
}

/// The idle drift frame (B §4.7; DESIGN §8.3): the sticker sways along a
/// short diagonal — from up-left to down-right — while rotating about its
/// center, on a loop seeded by what the sticker is. The motion is a
/// `CustomAnimation` driving the shared clock — never a per-frame
/// `TimelineView` (a screen can show a hundred stickers, DESIGN §8.3) —
/// applied as offset and rotation: transforms, no per-frame layout
/// (DESIGN §14.14).
///
/// It stops completely — the content renders at its resting pose — under
/// Reduce Motion (B §7.5), in Low Power Mode (B §7.6), while a sheet is
/// entering over it (B §5.15's `.sheet.entering`), or when `enabled` is
/// false (`idle: false` stickers, ui.js:240).
public struct IdleDriftModifier: ViewModifier {
    /// What the sticker is — its seed, not where it is (B §4.7).
    let seed: String
    /// How many stickers with the same seed came before this one in the
    /// render (ui.js:34-39).
    let nth: Int
    /// Whether this sticker drifts at all.
    let enabled: Bool
    /// This sticker's own drift factor — `--idle-scale` multiplies it
    /// (B §4.7).
    let scale: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.idleScale) private var idleScale
    @Environment(\.sheetEntering) private var sheetEntering

    /// The offset that keeps the animated value below the trigger's target
    /// so the loop never completes (see `IdleDriftLoopAnimation`).
    private static let negativeAnchorOffset: Double = -1_000_000_000

    /// Low Power Mode can flip while the app runs, so the drift has to stop
    /// and resume live (B §7.6) — read it from state, refreshed by the
    /// power-state notification, not once per body.
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    /// Fires when Low Power Mode toggles (B §7.6).
    private static let powerStateDidChange = NotificationCenter.default.publisher(
        for: NSNotification.Name.NSProcessInfoPowerStateDidChange)

    /// Creates the drift frame.
    ///
    /// - Parameters:
    ///   - seed: the sticker's idle seed (B §4.7).
    ///   - nth: the duplicate-seed counter (ui.js:34-39).
    ///   - enabled: whether the sticker drifts.
    ///   - scale: the sticker's own drift factor, multiplied by the
    ///     environment's `--idle-scale`.
    public init(seed: String, nth: Int = 0, enabled: Bool = true, scale: Double = 1) {
        self.seed = seed
        self.nth = nth
        self.enabled = enabled
        self.scale = scale
    }

    @ViewBuilder
    public func body(content: Content) -> some View {
        let effectiveScale = scale * idleScale
        let drifts =
            enabled && !reduceMotion && !lowPower && effectiveScale > 0 && !sheetEntering
        if drifts {
            DriftContainer(
                drift: IdleDrift.parameters(seed: seed, nth: nth),
                scale: effectiveScale,
                anchorOffset: Self.negativeAnchorOffset
            ) {
                content
            }
            .onReceive(Self.powerStateDidChange) { _ in
                lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
            }
        } else {
            // Still, at rest: no animation, no transform (B §7.5–7.6).
            content
                .onReceive(Self.powerStateDidChange) { _ in
                    lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
                }
        }
    }
}

// MARK: - The animation machinery

/// The drift's animation container: holds the trigger that starts the loop
/// and the shared-clock anchor, and applies the animatable pose modifier.
/// Kept separate from the public `IdleDriftModifier` so the gating logic and
/// the animation machinery each stay readable (DESIGN §14.6).
///
/// The verified mechanics (spiked on this toolchain): the trigger animates
/// 0 → 1 once; the custom animation then feeds the modifier the shared-clock
/// time every frame, and the modifier's body re-renders with it. The
/// animatable value is a plain stored property — a `@State` there would
/// fight the driver's target tracking and snap the loop to its target.
private struct DriftContainer<Content: View>: View {
    let drift: IdleDrift
    let scale: Double
    let anchorOffset: Double
    let content: Content

    @State private var trigger = 0.0
    /// The shared-clock time this sticker's drift is anchored to — captured
    /// once per view identity, so a redraw keeps it and a recreation picks
    /// the drift up at the right moment (B §4.7).
    @State private var anchor: Double = IdleClock.now()

    init(
        drift: IdleDrift,
        scale: Double,
        anchorOffset: Double,
        @ViewBuilder content: () -> Content
    ) {
        self.drift = drift
        self.scale = scale
        self.anchorOffset = anchorOffset
        self.content = content()
    }

    var body: some View {
        // The anchor the pose and the loop animation share: the shared-clock
        // time, offset so the animated value stays below the trigger's target.
        let driftAnchor = anchor + anchorOffset
        return
            content
            .modifier(
                DriftPoseModifier(drift: drift, scale: scale, anchor: driftAnchor, drive: trigger)
            )
            .onAppear {
                withAnimation(
                    Animation(IdleDriftLoopAnimation(anchor: driftAnchor))
                        .repeatForever(autoreverses: false)
                ) {
                    trigger = 1
                }
            }
            .onDisappear {
                // If SwiftUI preserves this container's @State across a
                // disappear/reappear (Low Power flips the drift off and back
                // on), reset the trigger so reappearing restarts the loop
                // 0 → 1 instead of sitting at its old target.
                trigger = 0
            }
    }
}

/// The drift's animatable frame: the loop animation feeds this the
/// shared-clock time every frame, and the pose comes from `IdleDrift.pose`
/// (B §4.7's closed form). The translation is in rem — `--ix`/`--iy` are
/// rem on the web (ui.js:50) — converted through `Unit` like every other
/// metric (DESIGN §8.1).
private struct DriftPoseModifier: ViewModifier {
    let drift: IdleDrift
    let scale: Double
    let anchor: Double
    var drive: Double

    @Environment(\.unit) private var unit

    var animatableData: Double {
        get { drive }
        set { drive = newValue }
    }

    func body(content: Content) -> some View {
        // Before the animation's first frame the drive is still 0 — show the
        // pose at the anchor so the sticker doesn't pop into place. (The
        // animated value never returns to 0: it runs from the large negative
        // anchor upward for the app's whole life.)
        let time = drive != 0 ? drive : anchor
        let pose = drift.pose(at: time, scale: scale)
        return
            content
            .offset(
                x: Unit.rem(pose.translation.x, unit: unit),
                y: Unit.rem(pose.translation.y, unit: unit)
            )
            .rotationEffect(.degrees(pose.rotationDegrees))
    }
}

// The `@MainActor` conformance is the compiler-prescribed shape for an
// `Animatable` on a main-actor view type (Swift 6 strict concurrency): the
// driver reads and writes `animatableData` on the main actor, where the view
// lives.
extension DriftPoseModifier: @MainActor Animatable {}
