import GolfCore
import SwiftUI

// M0 Task 14 — the toast's host (plan Task 14; B §5.17; D1 §4.2; DESIGN
// §8.6). The web owns one `#toast` (index.html:56, `role="status"`): a pill
// hugging the screen's bottom — paper fill in an ink border, Seurat 700 1.4rem
// text, a hard shadow, the ✕ sticker hanging off its top-right corner
// (style.css:5873-5926; app.js:420-431). It draws ABOVE the sheets
// (z-index 200 over the shade's 100 — style.css:5881, 5397; DESIGN §8.6:
// toasts draw above sheets, pending the owner on the social-dialog case), and
// no system `.alert` is used anywhere (DESIGN §8.6): the toast is this view.
//
// The life is the center's (ToastCenter): the entrance replays on every raise
// — the web forces a reflow to restart `toast-in` (app.js:425-427), so the
// host keys the pill on the raise's token — and the exit is animated by the
// phase (translate off the way it was thrown, 0.3s cubic-bezier(0.4, 0, 0.9,
// 0.6); the fade 0.18s ease-in after 0.12s — style.css:5927-5933), with the
// pill removed when the center drops it 320 ms after the dismissal starts.

/// The toast's host — the pill, driven by the environment's `ToastCenter`
/// (DESIGN §5.3, §8.6). Renders nothing until a toast is raised.
public struct ToastHost: View {
    @Environment(\.toastCenter) private var center
    @Environment(\.theme) private var theme

    /// Creates the host.
    public init() {}

    /// The pill — inserted per raise (the entrance replays, as the web's
    /// reflow does), gone when the center drops it.
    public var body: some View {
        GeometryReader { proxy in
            if let center, let message = center.message {
                ToastPill(
                    message: message,
                    center: center,
                    screenSize: proxy.size
                )
                .id(center.showToken)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .padding(
                    .bottom,
                    max(
                        Unit.rem(2.4, unit: Unit.page(width: proxy.size.width)),
                        proxy.safeAreaInsets.bottom
                    )
                )
            }
        }
    }
}

/// One raised toast: the pill with its text, the corner ✕, the entrance, the
/// drag and the exit. Kept out of `ToastHost` so each stays readable
/// (DESIGN §14.6).
private struct ToastPill: View {
    let message: String
    let center: ToastCenter
    /// The screen's size — the throw's far edge and the max-width cap read it.
    let screenSize: CGSize

    /// The entrance's progress — false until the insert lands, then true; the
    /// `.animation(value:)` modifiers carry the web's curves.
    @State private var entered = false

    @Environment(\.theme) private var theme
    @Environment(\.unit) private var unit
    @Environment(\._accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        pillContent
            .offset(
                x: entered ? targetOffset.width : 0,
                y: entered ? targetOffset.height : Unit.rem(3, unit: unit)
            )
            .scaleEffect(entered ? 1 : 0.8)
            .opacity(entered ? targetOpacity : 0)
            // The entrance: toast-in 0.4s --spring from translateY(3rem)
            // scale(0.8), opacity 0 (style.css:5894, 5938-5943); Reduce
            // Motion shortens it to 0.01s (style.css:6487-6494).
            .animation(ToastHostMotion.enterCurve(reduceMotion: reduceMotion), value: entered)
            // The drag/exit states — the web's two-track transitions
            // (style.css:5905-5907, 5928-5933): translate and opacity on
            // their own curves, and nothing at all while dragging
            // (`transition: none`, style.css:5934-5937).
            .animation(translateAnimation, value: stateKey)
            .animation(opacityAnimation, value: stateKey)
            .onAppear {
                entered = true
            }
    }

    // MARK: - The pill's paint (style.css:5885-5893)

    private var pillContent: some View {
        Text(message)
            .font(Typography.seurat(size: Unit.rem(1.4, unit: unit)))
            .foregroundStyle(theme.ink)
            .padding(
                EdgeInsets(
                    top: Unit.rem(0.7, unit: unit),
                    leading: Unit.rem(1.4, unit: unit),
                    bottom: Unit.rem(0.7, unit: unit),
                    trailing: Unit.rem(1.9, unit: unit)
                )
            )
            // width: max-content, capped at min(46rem, 100vw − 3.2rem)
            // (style.css:5883-5884); the text wraps at the cap.
            .frame(
                maxWidth: min(
                    Unit.rem(46, unit: unit),
                    screenSize.width - Unit.rem(3.2, unit: unit)
                ),
                alignment: .leading
            )
            .background {
                RoundedRectangle(cornerRadius: Unit.rem(1.6, unit: unit))
                    .fill(theme.paper)
                    .overlay {
                        RoundedRectangle(cornerRadius: Unit.rem(1.6, unit: unit))
                            .strokeBorder(theme.ink, lineWidth: Unit.rem(0.4, unit: unit))
                    }
                    .shadow(
                        color: theme.shadow, radius: 0,
                        x: Unit.rem(0.3, unit: unit), y: Unit.rem(0.3, unit: unit)
                    )
            }
            .overlay(alignment: .topTrailing) {
                closeMark
                    .offset(x: Unit.rem(1.2, unit: unit), y: -Unit.rem(1.2, unit: unit))
            }
            .contentShape(RoundedRectangle(cornerRadius: Unit.rem(1.6, unit: unit)))
            .gesture(dragGesture)
            .accessibilityLabel(message)
            .accessibilityAddTraits(.isStaticText)
    }

    /// The ✕ sticker on the top-right corner — `xmark.circle.fill` at 20,
    /// `idle: false` so nothing on the toast's layer is redrawn while it moves
    /// (app.js:422; style.css:5895-5898), fill `--ink`, outline `--paper`, in
    /// its 2.8rem box; pressed `scale(0.85)` in 0.08s (style.css:5923-5926).
    private var closeMark: some View {
        Button {
            center.dismiss()
        } label: {
            StickerIcon(
                "xmark.circle.fill", size: 20, idle: false,
                fill: theme.ink, stroke: theme.paper
            )
            .frame(width: Unit.rem(2.8, unit: unit), height: Unit.rem(2.8, unit: unit))
        }
        .buttonStyle(ToastCloseButtonStyle())
        // A press on the ✕ is a tap, not a swipe (app.js:464): the corner
        // drag — one point of travel is enough to claim it — keeps the
        // pill's swipe from starting there, while a stationary tap still
        // dismisses through the Button.
        .gesture(
            DragGesture(minimumDistance: 1)
                .onChanged { _ in }
                .onEnded { _ in }
        )
        .accessibilityLabel("Dismiss")
    }

    // MARK: - The drag (app.js:448-493)

    /// The swipe-away gesture: the press begins the drag (the center cancels
    /// the auto-dismiss), the pill follows the finger, the release throws it
    /// away or springs it back.
    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if !center.isDragging {
                    center.dragBegan()
                }
                center.dragMoved(value.translation)
            }
            .onEnded { _ in
                center.dragEnded()
            }
    }

    // MARK: - The exit and the spring-back (style.css:5905-5907, 5927-5933)

    /// Where the pill is heading: the drag offset while dragged, the exit's
    /// target while leaving, home at rest.
    private var targetOffset: CGSize {
        guard center.phase == .leaving else {
            return center.dragOffset
        }
        switch center.exit {
        case .down:
            // calc(100% + 4rem) — the pill's own height plus 4rem; the
            // screen's height clears the screen just as well (the ledger's
            // ruling), keeping the drag's horizontal offset (app.js:482).
            return CGSize(width: center.dragOffset.width, height: screenSize.height)
        case .sideways:
            // sign(dx) × max(screenWidth, 600), keeping the vertical offset
            // (app.js:481).
            return CGSize(
                width: center.dragOffset.width >= 0 ? throwDistance : -throwDistance,
                height: center.dragOffset.height
            )
        case .none:
            return center.dragOffset
        }
    }

    /// The pill's opacity: the drag's, or 0 while leaving.
    private var targetOpacity: CGFloat {
        center.phase == .leaving ? 0 : center.dragOpacity
    }

    /// The throw's far edge sideways: `max(innerWidth, 600)` (app.js:480).
    private var throwDistance: CGFloat {
        max(screenSize.width, 600)
    }

    /// What animates the translate changes: nothing while dragging; the
    /// exit's curve while leaving; the spring-back's otherwise
    /// (style.css:5906, 5930).
    private var translateAnimation: Animation? {
        if center.isDragging {
            return nil
        }
        switch center.phase {
        case .leaving:
            return ToastHostMotion.exitTranslateCurve
        case .visible, .hidden:
            return ToastHostMotion.springBackCurve
        }
    }

    /// What animates the opacity changes: nothing while dragging; the exit's
    /// 0.18s ease-in after 0.12s while leaving; the spring-back's 0.25s
    /// otherwise (style.css:5907, 5931).
    private var opacityAnimation: Animation? {
        if center.isDragging {
            return nil
        }
        switch center.phase {
        case .leaving:
            return ToastHostMotion.exitFadeCurve
        case .visible, .hidden:
            return ToastHostMotion.springBackOpacityCurve
        }
    }

    /// The state the animation keys on — the phase, the drag and the offset
    /// together, so any of their changes animates (or doesn't).
    private var stateKey: ToastPillState {
        ToastPillState(
            phase: center.phase, isDragging: center.isDragging,
            offset: center.dragOffset, opacity: center.dragOpacity
        )
    }
}

/// The pill's animatable state — a value so `.animation(value:)` has one
/// Equatable to key on.
private struct ToastPillState: Equatable {
    let phase: ToastPhase
    let isDragging: Bool
    let offset: CGSize
    let opacity: CGFloat
}

// MARK: - The close mark's press (style.css:5923-5926)

/// The ✕'s press: `scale(0.85)` in 0.08s, back on `--spring` over 0.28s.
private struct ToastCloseButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.85 : 1)
            .animation(
                configuration.isPressed
                    ? .linear(duration: ToastHostMotion.closePressDuration)
                    : ToastHostMotion.springCurve(duration: ToastHostMotion.closeReleaseDuration),
                value: configuration.isPressed
            )
    }
}

// MARK: - The toast's motion (DESIGN §14.9)

/// The toast host's timings and curves — the web's own numbers, as named
/// constants. The `--spring` control points are reused from
/// `StickerPressMetrics` (style.css:190; the ledger's ruling).
enum ToastHostMotion {
    /// The entrance: 0.4s (style.css:5894).
    static let enterDuration: Double = 0.4
    /// The exit's translate: 0.3s cubic-bezier(0.4, 0, 0.9, 0.6)
    /// (style.css:5930).
    static let exitTranslateDuration: Double = 0.3
    /// The exit's fade: 0.18s ease-in after 0.12s (style.css:5931).
    static let exitFadeDuration: Double = 0.18
    /// The exit fade's delay. // web: style.css:5931
    static let exitFadeDelay: Double = 0.12
    /// The spring-back's translate: 0.3s `--spring` (style.css:5906).
    static let springBackDuration: Double = 0.3
    /// The spring-back's opacity: 0.25s (style.css:5907).
    static let springBackOpacityDuration: Double = 0.25
    /// The ✕'s press: 0.08s (style.css:5925).
    static let closePressDuration: Double = 0.08
    /// The ✕'s release: 0.28s `--spring` (style.css:5924).
    static let closeReleaseDuration: Double = 0.28

    /// `--spring`: cubic-bezier(0.34, 1.56, 0.64, 1) (style.css:190).
    static func springCurve(duration: Double) -> Animation {
        .timingCurve(
            StickerPressMetrics.springX1, StickerPressMetrics.springY1,
            StickerPressMetrics.springX2, StickerPressMetrics.springY2,
            duration: duration
        )
    }

    /// The entrance's curve (see `ToastPill.body`).
    static func enterCurve(reduceMotion: Bool) -> Animation {
        if reduceMotion {
            return .linear(duration: 0.01)
        }
        return springCurve(duration: enterDuration)
    }

    /// The exit's translate curve (style.css:5930).
    static var exitTranslateCurve: Animation {
        .timingCurve(0.4, 0, 0.9, 0.6, duration: exitTranslateDuration)
    }

    /// The exit's fade curve: 0.18s ease-in after 0.12s (style.css:5931).
    static var exitFadeCurve: Animation {
        .easeIn(duration: exitFadeDuration).delay(exitFadeDelay)
    }

    /// The spring-back's curve (style.css:5906).
    static var springBackCurve: Animation {
        springCurve(duration: springBackDuration)
    }

    /// The spring-back's opacity curve: 0.25s on CSS `ease` —
    /// cubic-bezier(0.25, 0.1, 0.25, 1) (style.css:5907).
    static var springBackOpacityCurve: Animation {
        .timingCurve(0.25, 0.1, 0.25, 1, duration: springBackOpacityDuration)
    }
}

// MARK: - Previews (DESIGN §14.15)

#Preview("ToastHost · iPhone · golf") {
    ToastPreviewHost(theme: .golf, size: CGSize(width: 393, height: 852))
}

#Preview("ToastHost · iPad · poker") {
    ToastPreviewHost(theme: .poker, size: CGSize(width: 820, height: 1180))
}

#Preview("ToastHost · reduce motion · focus") {
    ToastPreviewHost(theme: .focus, size: CGSize(width: 393, height: 852), reduceMotion: true)
}

/// A preview harness: the host over a backdrop, with a toast raised.
private struct ToastPreviewHost: View {
    let theme: Theme
    let size: CGSize
    var reduceMotion = false

    @State private var center = ToastCenter()

    var body: some View {
        ZStack {
            Backdrop(theme: theme)
            ToastHost()
        }
        .golfTheme(theme)
        .golfToastCenter(center)
        .environment(\._accessibilityReduceMotion, reduceMotion)
        .frame(width: size.width, height: size.height)
        .onAppear {
            center.show("Someone joined the Ranked queue. Tap Ranked to play them.")
        }
    }
}
