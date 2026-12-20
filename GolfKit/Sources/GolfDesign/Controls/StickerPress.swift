import GolfCore
import SwiftUI

// M0 Task 13 — the shared press machinery (DESIGN §8.6: "Build that rule
// once, in the button style every sticker control shares, along with the
// `tap` haptic"). Every sticker control — `.btn`, `.close-btn`, `.icon-btn`,
// the scaffold's Back and gear — activates through this one modifier: the
// web's press rule (`PressRule`; ui.js:497-555), the `tap` haptic
// (DESIGN §11.5), and the component's press visual (B §4.12's table).
//
// Why not a plain `Button` + `ButtonStyle`: the web's rule is stricter than
// the system's press — a press activates only within 12 px of travel and only
// when it began and ended on the same control (or a redrawn replacement doing
// the same thing), and a `ButtonStyle`'s `isPressed` cannot express the
// travel limit nor gate the action. The gesture below owns the whole press
// lifecycle, so the rule is applied exactly once, here.

/// The press visuals' constants — B §4.12's table and the web's transitions,
/// as named numbers (DESIGN §14.9: timings as named constants).
enum StickerPressMetrics {
    /// `.btn` press: `scale(0.96)` (style.css:1220-1224; B §4.12).
    static let btnPressScale: CGFloat = 0.96
    /// `.close-btn` press: `scale(0.88)` (style.css:5628-5630; B §4.12).
    static let closeBtnPressScale: CGFloat = 0.88
    /// `.icon-btn` press: `scale(0.9)` (style.css:991-993; B §4.12).
    static let iconBtnPressScale: CGFloat = 0.9
    /// `.btn`'s press-in: 0.08 s, still on the spring curve (style.css:1222-1224;
    /// B §4.12's note: "the press-in uses `transition-duration: 0.08s`").
    static let btnPressInDuration: Double = 0.08
    /// `.btn`'s release: `transform 0.28s var(--spring)` (style.css:1206-1209).
    static let btnReleaseDuration: Double = 0.28
    /// `.close-btn`/`.icon-btn`: `transform 0.25s var(--spring)` both ways
    /// (style.css:5630, 993).
    static let stickerDuration: Double = 0.25
    /// The overshooting ease: `--spring: cubic-bezier(0.34, 1.56, 0.64, 1)`
    /// (style.css:190; B §2.8; `Theme.spring` carries the verbatim token).
    static let springX1: Double = 0.34
    static let springY1: Double = 1.56
    static let springX2: Double = 0.64
    static let springY2: Double = 1
}

/// The shared press modifier — the web's press rule, the `tap` haptic, and
/// the component's press visual, in one implementation (DESIGN §8.6).
///
/// The touch lifecycle, mapped to the web's (ui.js:509-555):
/// - touch-down begins the press: the control's identity and what it does are
///   recorded, and the press visual lights (`:active`);
/// - every move feeds the furthest travel (`Math.hypot(...) > 12` marks the
///   press moved, ui.js:526 — once moved, it stays moved);
/// - release consults `PressRule.accepts`: the tap fires — with the `tap`
///   haptic — only when it stayed within the limit and ended on the control
///   it began on, or on a redrawn replacement doing the same thing
///   (ui.js:505-506, 537-541).
///
/// VoiceOver and keyboard activation carry no press behind them, and the web
/// does not gate those (ui.js:537-538) — the accessibility action fires
/// ungated, with the same haptic.
struct StickerPress: ViewModifier {
    let pressScale: CGFloat
    let pressInDuration: Double
    let releaseDuration: Double
    let disabled: Bool
    let forcedPressed: Bool
    let controlID: AnyHashable
    let actionKey: AnyHashable
    let accessibilityLabel: String
    let action: () -> Void

    @Environment(\.haptics) private var haptics

    @State private var isPressed = false
    @State private var travel: CGFloat = 0
    @State private var beganOn: AnyHashable?
    @State private var actionBegan: AnyHashable?
    @State private var contentSize: CGSize = .zero
    @State private var hitTestValid = false

    private static let sizeKey = StickerPressSizeKey.self

    func body(content: Content) -> some View {
        content
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(key: Self.sizeKey, value: proxy.size)
                }
            )
            .onPreferenceChange(Self.sizeKey) { contentSize = $0 }
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged(handleChanged)
                    .onEnded(handleEnded)
            )
            .saturation(disabled ? 0.35 : 1)
            .opacity(disabled ? 0.65 : 1)
            .scaleEffect(effectivePressed ? pressScale : 1)
            .animation(
                .timingCurve(
                    StickerPressMetrics.springX1, StickerPressMetrics.springY1,
                    StickerPressMetrics.springX2, StickerPressMetrics.springY2,
                    duration: effectivePressed ? pressInDuration : releaseDuration),
                value: effectivePressed
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityLabel)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default) { activateUngated() }
    }

    /// The pressed visual: forced for the verification shots, else the live
    /// gesture — a disabled control never presses (style.css:1220's
    /// `:active:not(:disabled)`).
    private var effectivePressed: Bool { forcedPressed || (isPressed && !disabled) }

    /// Touch-down and moves: begin the press on first contact, feed the
    /// furthest travel, light the press visual.
    private func handleChanged(_ value: DragGesture.Value) {
        guard !disabled else { return }
        if beganOn == nil {
            beganOn = controlID
            actionBegan = actionKey
            travel = 0
            // The press began on this control, so a local-space `startLocation`
            // must sit inside the recorded bounds; if it does not, the gesture's
            // coordinate space is not the view's own and the end hit-test below
            // would be meaningless — fall back to travel-only gating rather than
            // mis-hit-test every press.
            hitTestValid = CGRect(origin: .zero, size: contentSize).contains(value.startLocation)
        }
        travel = max(travel, Self.distance(value))
        isPressed = true
    }

    /// Release: consult the rule, fire (and play) when it accepts, and settle
    /// the press back to rest.
    private func handleEnded(_ value: DragGesture.Value) {
        guard !disabled else {
            reset()
            return
        }
        let distance = max(travel, Self.distance(value))
        let endedOn: AnyHashable?
        if hitTestValid {
            let bounds = CGRect(origin: .zero, size: contentSize)
            endedOn = bounds.contains(value.location) ? controlID : nil
        } else {
            endedOn = controlID
        }
        let accepted = PressRule.accepts(
            beganOn: beganOn ?? controlID, endedOn: endedOn, travel: distance,
            actionBegan: actionBegan ?? actionKey, actionEnded: actionKey)
        reset()
        if accepted {
            haptics.tap()
            action()
        }
    }

    /// VoiceOver / keyboard activation — no press behind it, so the web does
    /// not gate it (ui.js:537-538); it fires ungated, with the haptic.
    private func activateUngated() {
        guard !disabled else { return }
        haptics.tap()
        action()
    }

    /// The finger's travel from the press's start — `Math.hypot` (ui.js:526).
    private static func distance(_ value: DragGesture.Value) -> CGFloat {
        hypot(Double(value.translation.width), Double(value.translation.height))
    }

    private func reset() {
        isPressed = false
        travel = 0
        beganOn = nil
        actionBegan = nil
        hitTestValid = false
    }
}

/// The pressed control's size, carried up from a background `GeometryReader`
/// for the release hit-test.
private struct StickerPressSizeKey: PreferenceKey {
    static let defaultValue: CGSize = .zero

    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        value = nextValue()
    }
}
