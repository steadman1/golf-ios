import GolfCore
import SwiftUI

// M0 Task 13 — the page scaffold (B §5.2; DESIGN §8.5): every page but home
// wears the web's head — a top bar with Back where home has Settings, and the
// page's arched title centered on its own line underneath (app.js:793-798's
// `pageHead`) — over the content column: the web's `.page` (max-width 48 rem,
// style.css:920-922) or the scrolling `.page.scroll` (76 rem,
// style.css:958-960), on the theme's backdrop (DESIGN §8.7).
//
// The home variant (`showsBack: false`) keeps the gear at the bar's right —
// the web's home bar carries the logo opposite the gear (app.js:785-787);
// the logo lands with the home pager (M4), and until then the gear stands in
// for that slot on every page the scaffold serves.

/// A page's scaffold — the top bar, the arched title, and the scrolling page
/// column over the backdrop (B §5.2; DESIGN §8.5, §8.7).
///
/// The title reads aloud as one VoiceOver header — `ArchedTitle`'s label and
/// header trait (T11; the web's `aria-label` heading over its aria-hidden
/// arc, tabs.js:41) — and Back and the gear carry the web's own labels
/// (app.js:786, 825).
public struct PageScaffold<Content: View, HeadAction: View>: View {
    /// The page's name — set on the arch under the bar (B §5.2).
    let title: String
    /// The line under the title — `pageHead`'s `sub` → `.tab-sub`
    /// (style.css:7321-7325).
    let subtitle: String?
    /// Whether the bar carries Back (every page but home — app.js:793-798).
    let showsBack: Bool
    /// Whether the bar carries the Settings gear at its right (app.js:786).
    let showsSettings: Bool
    /// The scrolling page variant — `.page.scroll`'s 76 rem column
    /// (style.css:958-960) instead of `.page`'s 48 rem (style.css:920-922).
    let scrolls: Bool
    /// What Back does — navigation lands with the router (M4).
    let onBack: () -> Void
    /// What the gear does — the settings sheet lands with M4.
    let onSettings: () -> Void
    /// The head action beside the title — Refresh, Leave (B §5.2's
    /// `titleWith`/`.head-action`, style.css:9103-9111).
    let headAction: () -> HeadAction
    /// The page's content.
    let content: () -> Content

    @Environment(\.theme) private var theme

    /// Creates a page scaffold.
    ///
    /// - Parameters:
    ///   - title: the page's name, arched under the bar (B §5.2).
    ///   - subtitle: the line under the title (`.tab-sub`), or nil.
    ///   - showsBack: whether the bar carries Back at its left — false for
    ///     home (app.js:785-787).
    ///   - showsSettings: whether the bar carries the Settings gear at its
    ///     right (app.js:786).
    ///   - scrolls: the scrolling `.page.scroll` variant (76 rem column).
    ///   - onBack: what Back does.
    ///   - onSettings: what the gear does.
    ///   - headAction: the action beside the title (Refresh, Leave —
    ///     B §5.2's `titleWith`).
    ///   - content: the page's content.
    public init(
        title: String,
        subtitle: String? = nil,
        showsBack: Bool = true,
        showsSettings: Bool = true,
        scrolls: Bool = false,
        onBack: @escaping () -> Void = {},
        onSettings: @escaping () -> Void = {},
        @ViewBuilder headAction: @escaping () -> HeadAction = { EmptyView() },
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.showsBack = showsBack
        self.showsSettings = showsSettings
        self.scrolls = scrolls
        self.onBack = onBack
        self.onSettings = onSettings
        self.headAction = headAction
        self.content = content
    }

    public var body: some View {
        GeometryReader { proxy in
            // The page unit the web would compute for this width (B §1.1) —
            // the scaffold is self-contained: pages don't compute it twice.
            let unit = Unit.page(width: proxy.size.width)
            ZStack {
                // The backdrop behind everything (DESIGN §8.7; B §6.1) —
                // the web's fixed `#backdrop` (index.html:46).
                Backdrop(theme: theme)
                pageColumn(unit: unit, proxy: proxy)
            }
            .golfUnit(unit)
            // The page's sticker surfaces — the bar's Back and gear, and the
            // content — wear the theme's context triple, the scoping the web
            // does by putting the whole page under the theme's CSS variables
            // (B §2.4; DESIGN §8.2). Without it they would draw the default
            // (Original/golf) triple whatever the theme.
            .golfPalette(.context(in: theme))
        }
    }

    /// The page column: the bar, the title row, the content — `.page`'s flex
    /// column with its 2.4 rem gap (style.css:920-934), capped at 48 rem (or
    /// 76 rem scrolling) and centered (`margin: 0 auto`, style.css:923).
    @ViewBuilder
    private func pageColumn(unit: Double, proxy: GeometryProxy) -> some View {
        let column =
            VStack(spacing: Unit.rem(2.4, unit: unit)) {
                topBar(unit: unit)
                titleRow(unit: unit)
                content()
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, Unit.rem(1.6, unit: unit))
            .padding(.top, max(Unit.rem(1.6, unit: unit), proxy.safeAreaInsets.top))
            .padding(.bottom, max(Unit.rem(1.6, unit: unit), proxy.safeAreaInsets.bottom))
            .frame(maxWidth: columnWidth(unit: unit))
            .frame(maxWidth: .infinity)

        if scrolls {
            // The web's page scrollbar is a styled pill (B §5.13) — the system
            // one would be a visible divergence, so it stays off until that
            // pill lands.
            ScrollView(showsIndicators: false) { column }
        } else {
            // `.page { min-height: 100dvh }` (style.css:925) — content hangs
            // from the top.
            column.frame(minHeight: proxy.size.height, alignment: .top)
        }
    }

    /// The top bar: Back at the left, the gear at the right, the middle left
    /// empty (the web's `.queue-slot` keeps it for the queue pill —
    /// style.css:5962-5974; B §5.2). `min-height: 6.5rem` (style.css:968-974).
    @ViewBuilder
    private func topBar(unit: Double) -> some View {
        HStack {
            if showsBack {
                // The web's Back: `aria-label="Back"` over the stacked sticker
                // (app.js:824-826); the label doubles as its VoiceOver name.
                StickerButton(closeBtn: "Back", icon: "arrowshape.backward.fill") {
                    onBack()
                }
            }
            Spacer(minLength: 0)
            if showsSettings {
                // The web's gear: `aria-label="Settings"`, icon 44, paper fill
                // in an ink outline (app.js:786; style.css:975-988).
                StickerButton(iconBtn: "gear", label: "Settings") {
                    onSettings()
                }
            }
        }
        .frame(minHeight: Unit.rem(6.5, unit: unit))
    }

    /// The title row: the arched title centered, the head action at its right
    /// (`titleWith`/`.head-row`/`.head-action` — tabs.js:45-47;
    /// style.css:9103-9111). The title's idle seed is the web's
    /// `page:<title>` (app.js:797).
    @ViewBuilder
    private func titleRow(unit: Double) -> some View {
        ZStack(alignment: .top) {
            ArchedTitle(title, subtitle: subtitle, idleKey: "page:\(title)")
                .frame(maxWidth: .infinity)
            HStack {
                Spacer(minLength: 0)
                headAction()
                    .padding(.top, Unit.rem(1.2, unit: unit))
            }
        }
        // `.tab-head { margin-top: 0.4rem }` (style.css:7292-7295).
        .padding(.top, Unit.rem(0.4, unit: unit))
    }

    /// The column's cap: 48 rem for `.page`, 76 rem for `.page.scroll`
    /// (style.css:920-922, 958-960).
    private func columnWidth(unit: Double) -> CGFloat {
        Unit.rem(scrolls ? 76 : 48, unit: unit)
    }
}

// MARK: - Previews

#Preview("PageScaffold · iPhone · golf") {
    PageScaffold(title: "Flags", subtitle: "Earn them all") {
        VStack(spacing: 16) {
            StickerButton(btn: "Accept", systemImage: "bolt.fill", systemImageTilt: -6) {}
            StickerButton(btn: "How to play", systemImage: "list.bullet.clipboard.fill") {}
            StickerButton(closeBtn: "Refresh", icon: "arrow.clockwise", iconSize: 30) {}
        }
    }
    .golfTheme(.golf)
    .frame(width: 393, height: 852)
}

#Preview("PageScaffold · iPad · poker") {
    PageScaffold(title: "Start a Game", scrolls: true) {
        VStack(spacing: 16) {
            StickerButton(btn: "Accept", systemImage: "bolt.fill", systemImageTilt: -6) {}
            StickerButton(btn: "Rules", systemImage: "list.bullet.clipboard.fill") {}
        }
    }
    .golfTheme(.poker)
    .frame(width: 820, height: 1180)
}

#Preview("PageScaffold · head action · night") {
    // Both closures passed explicitly — the trailing-closure form with two
    // closure arguments trips multiple_closures_with_trailing_closure.
    PageScaffold(
        title: "Watch",
        headAction: {
            StickerButton(closeBtn: "Refresh", icon: "arrow.clockwise", iconSize: 30) {}
        },
        content: {
            StickerButton(iconBtn: "gear", label: "Settings") {}
        }
    )
    .golfTheme(.night)
    .frame(width: 393, height: 852)
}

#Preview("PageScaffold · home · focus") {
    PageScaffold(title: "Play", showsBack: false) {
        StickerButton("Accept") {}
    }
    .golfTheme(.focus)
    .frame(width: 393, height: 852)
}

#Preview("PageScaffold · reduce motion · pool") {
    PageScaffold(title: "Pool") {
        StickerButton("Accept", systemImage: "bolt.fill") {}
    }
    .golfTheme(.pool)
    .environment(\._accessibilityReduceMotion, true)
    .frame(width: 393, height: 852)
}
