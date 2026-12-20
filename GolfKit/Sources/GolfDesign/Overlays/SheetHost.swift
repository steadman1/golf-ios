import GolfCore
import SwiftUI

// M0 Task 14 — the sheet's host (plan Task 14; B §5.15; D1 §4.5; DESIGN
// §8.6). The web's `.sheet-shade` is a full-screen shade whose `::before`
// layer carries the dim (style.css:5509-5528), over which the `.sheet` card
// rises on `--spring` (style.css:5536-5579): a bottom sheet up to 48 rem wide
// and 86dvh tall, running `--sheet-tail` below the screen's bottom edge so the
// spring's overshoot never opens a gap, its whole body scrolling while only
// the Close button stays (style.css:3865-3894). On wide screens (≥ 760) the
// sheet becomes a centered card with its bottom border restored and a
// `translateY(6rem)` entrance (style.css:6432-6450).
//
// The entrance is an insertion: the sheet and the dim fade/rise in together
// (the dim on its own layer, 0.2s — style.css:5520-5528), and there is NO
// exit — `closeSheet()` hides and empties at once (app.js:760-775), so the
// host vanishes with the route, unanimated. The stickers inside hold still
// while the sheet is entering (`sheetEntering` — B §5.15; the gate lives in
// `IdleDriftModifier`), and content that arrives late waits for the rise
// (`SheetLateContent` — app.js:685-707).
//
// No system `.sheet` is used anywhere (DESIGN §8.6): the sheet is this view.

/// The sheet's host — the scrim and the rising card, driven by the
/// environment's `SheetPresenter` (DESIGN §5.3, §8.6). Renders nothing until
/// a sheet is presented.
public struct SheetHost: View {
    @Environment(\.sheetPresenter) private var presenter
    @Environment(\.theme) private var theme
    @Environment(\.palette) private var palette

    /// Creates the host.
    public init() {}

    /// The shade and the card — both inserted with the route, both gone with
    /// it (no exit animation — app.js:760-775).
    public var body: some View {
        // No outer GeometryReader: `SheetPresentation` owns one and reads the
        // screen's size itself, so the host just inserts it with the route.
        if let presenter, let route = presenter.route {
            SheetPresentation(
                route: route,
                isEntering: presenter.isEntering
                    || (presenter.lateContent?.isEntering ?? false),
                onDismiss: { presenter.dismiss() }
            )
            .id(presenter.openToken)
        }
    }
}

/// One presented sheet: the dim, the card, the entrance state. Kept out of
/// `SheetHost` so each stays readable (DESIGN §14.6) and so the entrance
/// state's identity is the presentation's — a re-present (a new `openToken`)
/// is a fresh insert, and the rise replays (the web's `openSheet` restarts
/// `sheet-in` every time, app.js:640).
private struct SheetPresentation: View {
    let route: any SheetRoute
    /// Whether the sheet's stickers hold still: the rise's window or a
    /// late-content fill's motion (B §5.15).
    let isEntering: Bool
    let onDismiss: () -> Void

    /// The entrance's progress — false until the insert lands, then true; the
    /// `.animation(value:)` modifiers carry the web's curves.
    @State private var entered = false

    @Environment(\.theme) private var theme
    /// The sheet's context triple — the web's `.sheet` paints in the current
    /// theme's `--c`/`--c2`/`--ct` (style.css:5557-5562). Derived from the
    /// theme, not read from the environment: the `.golfPalette` below lands on
    /// a view *inside* this one, so it never reaches `self.palette`, and with
    /// no outer palette injected the card would fall back to the inherited one
    /// (the gallery's fairway, not the sheet's). The environment triple still
    /// feeds the stickers the ZStack carries.
    private var palette: Palette {
        Palette.context(in: theme)
    }
    @Environment(\._accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let unit = Unit.page(width: proxy.size.width)
            let isWide = proxy.size.width >= Unit.wideTableWidthThreshold
            ZStack(alignment: isWide ? .center : .bottom) {
                dim()
                card(route: route, proxy: proxy, unit: unit, isWide: isWide)
            }
            // The sheet's stickers wear the sheet's context triple —
            // `--fill: var(--c2); --stroke: var(--c)` (style.css:5560-5561) —
            // and the sheet's own frame reads the same triple (border `--c`,
            // fill `--c2`, text `--ct`).
            .golfPalette(.context(in: theme))
            // The stickers hold still while the sheet enters (B §5.15).
            .environment(\.sheetEntering, isEntering)
            .onAppear {
                entered = true
            }
        }
    }

    // MARK: - The dim (style.css:5509-5528)

    /// The shade's `::before`: the theme's dim over a 3 px blur of everything
    /// behind, faded in over 0.2s on its own layer (style.css:5520-5528). The
    /// blur needs app-root coordination and the backdrops are smooth
    /// gradients — M0 draws the dim's color/alpha only (the ledger's ruling).
    /// A tap on the dim closes the sheet (app.js:5004).
    private func dim() -> some View {
        Rectangle()
            .fill(theme.scrim)
            .contentShape(Rectangle())
            .onTapGesture(perform: onDismiss)
            .opacity(entered ? 1 : 0)
            .animation(
                SheetHostMotion.dimCurve(duration: SheetHostMotion.dimDuration),
                value: entered
            )
            .ignoresSafeArea()
    }

    // MARK: - The card (style.css:5536-5579, 6432-6450)

    /// The sheet card: the scrolling body (title included — style.css:3865-3872)
    /// with the Close button floating over its top-right corner, sticky while
    /// the content scrolls under it (style.css:3878-3884).
    private func card(
        route: any SheetRoute, proxy: GeometryProxy, unit: Double, isWide: Bool
    ) -> some View {
        let tail = isWide ? 0 : sheetTail(proxy: proxy, unit: unit)
        let maxHeight = proxy.size.height * SheetHostMotion.maxVisibleHeightFraction + tail
        // The card runs `tail` below the screen's bottom edge so the spring's
        // overshoot never opens a gap (style.css:5544-5548); wide screens zero
        // it (style.css:6440).
        let settledOffset = tail
        return
            ZStack(alignment: .topTrailing) {
                // The body hugs its content up to the cap and scrolls past it
                // (B §5.15: the whole sheet scrolls, title included; only
                // Close stays — style.css:3865-3894, 5552-5555). ViewThatFits
                // picks the natural-height branch when the content fits the
                // cap, the capped scrolling branch when it doesn't.
                ViewThatFits(in: .vertical) {
                    sheetBody(route: route, proxy: proxy, unit: unit, tail: tail)
                    ScrollView(showsIndicators: false) {
                        sheetBody(route: route, proxy: proxy, unit: unit, tail: tail)
                    }
                    .frame(height: maxHeight)
                }
                closeButton(unit: unit)
            }
            // The web's `width: 100%; max-width: 48rem; margin: 0 auto`
            // (style.css:5549-5551): the card is min(screen, 48 rem) wide and
            // centered — so the fill/border paint on the 48 rem-capped bounds,
            // and only then does the frame expand to the screen's width to
            // center it (an `.infinity` frame *before* the background would
            // paint the card edge-to-edge).
            .frame(maxWidth: Unit.rem(48, unit: unit))
            .background {
                RoundedRectangle(cornerRadius: Unit.rem(3.2, unit: unit))
                    .fill(palette.c2)
                    .overlay {
                        RoundedRectangle(cornerRadius: Unit.rem(3.2, unit: unit))
                            .strokeBorder(palette.c, lineWidth: Unit.rem(0.4, unit: unit))
                    }
            }
            .frame(maxWidth: .infinity)
            // The entrance: the card rises from below on `--spring` (phone:
            // 60% of its max height; wide: 6 rem — style.css:5564-5568,
            // 6443-6449), fading in with it. Reduce Motion shortens it to
            // 0.01s (style.css:6466-6473). No exit (app.js:760-775).
            .offset(
                y: entered
                    ? settledOffset
                    : settledOffset
                        + riseDistance(
                            proxy: proxy, unit: unit, isWide: isWide)
            )
            .opacity(entered ? 1 : 0)
            .animation(SheetHostMotion.riseCurve(reduceMotion: reduceMotion), value: entered)
    }

    /// The sheet's scrolling body: the head row over the route's content, in
    /// the sheet's padding — the bottom padding carries the tail so the last
    /// line scrolls into view above it (style.css:5542-5543, 5556). The body
    /// wears `--ct` as its foreground (style.css:5559's `color: var(--ct)`),
    /// so the route's content — plain `Text` and labels included — paints in
    /// the theme's text color instead of falling back to the system primary
    /// (white under a dark appearance).
    private func sheetBody(
        route: any SheetRoute, proxy: GeometryProxy, unit: Double, tail: CGFloat
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            head(route: route, unit: unit)
            route.makeSheetContent()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(palette.ct)
        .padding(.horizontal, Unit.rem(1.6, unit: unit))
        .padding(.top, Unit.rem(2, unit: unit))
        .padding(
            .bottom,
            max(Unit.rem(2, unit: unit), proxy.safeAreaInsets.bottom) + tail
        )
    }

    /// The head row: the title at the left (Seurat 700 2.4rem/1.1 in `--ct`,
    /// style.css:3873-3876, 5590-5594), a 9 rem well reserved at the right for
    /// the Close button (the title's `max-width: calc(100% - 9rem)`), and the
    /// 1.4 rem gap under both (style.css:3877).
    private func head(route: any SheetRoute, unit: Double) -> some View {
        HStack(alignment: .top, spacing: 0) {
            Text(route.sheetTitle)
                .font(Typography.seurat(size: Unit.rem(2.4, unit: unit)))
                .foregroundStyle(palette.ct)
                .frame(maxWidth: .infinity, alignment: .leading)
            Color.clear
                .frame(width: Unit.rem(9, unit: unit), height: 1)
        }
        .padding(.bottom, Unit.rem(1.4, unit: unit))
    }

    /// The Close button: the stacked sticker — `xmark.circle.fill` at 44 over
    /// the word "Close" (app.js:2363-2364's sheet head; style.css:3878-3884,
    /// 5613-5631) — floating at the card's top-right, over the scrolling
    /// content (z-index 5 — style.css:3883).
    private func closeButton(unit: Double) -> some View {
        StickerButton(closeBtn: "Close", icon: "xmark.circle.fill", iconSize: 44) {
            onDismiss()
        }
        .padding(.top, Unit.rem(2, unit: unit))
        .padding(.trailing, Unit.rem(1.6, unit: unit))
    }

    /// `--sheet-tail: max(10rem, 7dvh)` — the sheet runs this far below the
    /// screen's bottom edge so the spring's overshoot never opens a gap
    /// (style.css:5544-5548). Wide screens zero it (style.css:6440).
    private func sheetTail(proxy: GeometryProxy, unit: Double) -> CGFloat {
        max(Unit.rem(10, unit: unit), proxy.size.height * SheetHostMotion.tailHeightFraction)
    }

    /// The entrance's starting offset (see `card`).
    private func riseDistance(proxy: GeometryProxy, unit: Double, isWide: Bool) -> CGFloat {
        if isWide {
            return Unit.rem(6, unit: unit)
        }
        return proxy.size.height * SheetHostMotion.riseFractionOfMaxHeight
            * SheetHostMotion.maxVisibleHeightFraction
    }
}

// MARK: - The sheet's motion (DESIGN §14.9)

/// The sheet host's timings and curves — the web's own numbers, as named
/// constants. The `--spring` control points are reused from
/// `StickerPressMetrics` (style.css:190 — the token `Theme.spring` carries
/// verbatim; the ledger's ruling).
enum SheetHostMotion {
    /// The dim fades in over 0.2s (`animation: fade 0.2s both` —
    /// style.css:5406, 5527).
    static let dimDuration: Double = 0.2
    /// The card rises over 0.45s (`SHEET_RISE_MS` — app.js:668;
    /// style.css:5568).
    static let riseDuration: Double = 0.45
    /// The card's max visible height: 86dvh (style.css:5551).
    static let maxVisibleHeightFraction: Double = 0.86
    /// The tail's height fraction: 7dvh (style.css:5547).
    static let tailHeightFraction: Double = 0.07
    /// The phone rise's distance: 60% of the card's max height —
    /// `translateY(60%)` (style.css:5565) over the 86dvh cap (the ledger's
    /// ruling: the card's own height is not knowable at insert time).
    static let riseFractionOfMaxHeight: Double = 0.6

    /// The dim's fade: CSS `ease` — cubic-bezier(0.25, 0.1, 0.25, 1)
    /// (style.css:5527's default timing).
    static func dimCurve(duration: Double) -> Animation {
        .timingCurve(0.25, 0.1, 0.25, 1, duration: duration)
    }

    /// The card's rise: `--spring` — cubic-bezier(0.34, 1.56, 0.64, 1)
    /// (style.css:190, 5568) — or 0.01s linear under Reduce Motion
    /// (style.css:6466-6473).
    static func riseCurve(reduceMotion: Bool) -> Animation {
        if reduceMotion {
            return .linear(duration: 0.01)
        }
        return .timingCurve(
            StickerPressMetrics.springX1, StickerPressMetrics.springY1,
            StickerPressMetrics.springX2, StickerPressMetrics.springY2,
            duration: riseDuration
        )
    }
}

// MARK: - Previews (DESIGN §14.15)

#Preview("SheetHost · iPhone · golf") {
    SheetPreviewHost(theme: .golf, size: CGSize(width: 393, height: 852))
}

#Preview("SheetHost · iPad · poker") {
    SheetPreviewHost(theme: .poker, size: CGSize(width: 820, height: 1180))
}

#Preview("SheetHost · wide card · golf") {
    SheetPreviewHost(theme: .golf, size: CGSize(width: 900, height: 700))
}

#Preview("SheetHost · reduce motion · focus") {
    SheetPreviewHost(theme: .focus, size: CGSize(width: 393, height: 852), reduceMotion: true)
}

/// A preview harness: the host over a backdrop, with a sheet presented.
private struct SheetPreviewHost: View {
    let theme: Theme
    let size: CGSize
    var reduceMotion = false

    @State private var presenter = SheetPresenter()

    var body: some View {
        ZStack {
            Backdrop(theme: theme)
            SheetHost()
        }
        .golfTheme(theme)
        .golfSheetPresenter(presenter)
        .environment(\._accessibilityReduceMotion, reduceMotion)
        .frame(width: size.width, height: size.height)
        .onAppear {
            presenter.present(
                AnySheetRoute(id: "preview", title: "Settings") {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("A sheet's content lands here.")
                        StickerIcon("star.fill", size: 30)
                    }
                }
            )
        }
    }
}
