import GolfCore
import SwiftUI

/// M0 Task 12 — the page behind everything (B §6.1–6.6; DESIGN §8.7): the
/// rough (the page color) with the theme's art centered on it, extending
/// under the status bar and home indicator. Golf/Night/Poker draw the
/// fairway-shaped image at B §6.1's size; Pool draws the water as tall as
/// the screen with its sides cut (B §6.8); Focus draws nothing but black
/// (B §6.5). The web does this with one fixed `#backdrop` div
/// (style.css:649-656, index.html:46); the Safari bar workarounds (B §6.7)
/// have no native counterpart and are not ported.
///
/// The raster art is the vector PDFs / PNG tile `tools/ios/sync_assets.py`
/// renders from the web's own SVGs (GolfBot); the image sets live in the
/// catalog's `Backdrops/` folder under the web's own file stems, resolving
/// bare like the rest of the catalog (DESIGN §8.8).
public struct Backdrop: View {
    private let theme: Theme
    private let bundle: Bundle

    /// - Parameters:
    ///   - theme: the theme whose backdrop to draw.
    ///   - bundle: where the `Backdrops/` image sets live — the app bundle by
    ///     default; tests outside the app pass nothing and get the page color
    ///     over an empty image (the raster is verified in the gallery review).
    public init(theme: Theme, bundle: Bundle = .main) {
        self.theme = theme
        self.bundle = bundle
    }

    public var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                // The rough: `--edge` on phones, `--bg` from 760 px up
                // (style.css:661-666; B §6.1).
                BackdropGeometry.backgroundColor(for: size, theme: theme)
                if let imageName = Self.imageName(for: theme.id) {
                    let geometry = BackdropGeometry.size(for: size, id: theme.id)
                    // The image is bigger than the screen on every theme (the
                    // fairway's ends and the pool's sides run off it), so its
                    // placement is explicit: centered both ways (B §6.1), and
                    // for the pool top-centered — which, its height being the
                    // screen's own, the same point gives (style.css:673-675:
                    // `center top / auto 100%`). ZStack's alignment left the
                    // oversized image at the leading edge in the simulator,
                    // measured stripe-for-stripe; `position` is exact.
                    Image(imageName, bundle: bundle)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: geometry.width, height: geometry.height)
                        .position(x: size.width / 2, y: size.height / 2)
                }
            }
            // The web paints the background inside the fixed `#backdrop` box
            // (the screen), so the fairway's rounded ends and the pool's
            // sides are cut at the screen edge (B §6.1, §6.8).
            .clipped()
        }
        .ignoresSafeArea()
    }

    /// The image set a theme draws, or nil when it draws nothing but the
    /// page color (Focus, style.css:735-738; B §6.5). The stems are the web's
    /// own file names (DESIGN §8.8); the `Backdrops/` folder only organizes
    /// them, so the names resolve bare (probed in the simulator).
    /// web: style.css:652 (golf), 667-670 (night), 673-675 (pool), 739-743 (poker)
    static func imageName(for id: ThemeID) -> String? {
        switch id {
        case .golf:
            return "fairway"
        case .night:
            return "fairway-night"
        case .poker:
            return "poker-table"
        case .pool:
            return "pool"
        case .focus:
            return nil
        }
    }

}

/// The backdrop's geometry — B §6.1's worked table and §6.8's pool rule, as
/// pure functions so `BackdropTests` pins them to the point.
public struct BackdropGeometry: Sendable, Equatable {
    /// The fairway image: height `min(148vh, max(122vh, 250vw))`, width
    /// `height · 760/1276` (style.css:652-653; the table at B §6.1). Pool's
    /// image is exactly screen-tall and `1903/1231` as wide (style.css:
    /// 673-675; B §6.8). Focus has no image (B §6.5).
    ///
    /// - Parameters:
    ///   - screenSize: the screen's size in points, safe areas included
    ///     (DESIGN §8.7; B §1.2).
    ///   - id: the theme.
    /// - Returns: the image's size in points, or `.zero` for Focus.
    public static func size(for screenSize: CGSize, id: ThemeID) -> CGSize {
        switch id {
        case .golf, .night, .poker:
            let height = min(
                1.48 * screenSize.height, max(1.22 * screenSize.height, 2.50 * screenSize.width))
            return CGSize(width: height * 760.0 / 1276.0, height: height)
        case .pool:
            return CGSize(width: screenSize.height * 1903.0 / 1231.0, height: screenSize.height)
        case .focus:
            return .zero
        }
    }

    /// The page color behind the art: `--edge` up to 759 px wide (a phone,
    /// where the web continues the course's edge color under Safari's bars),
    /// `--bg` from 760 px up (style.css:661-666; B §6.1).
    ///
    /// - Parameters:
    ///   - screenSize: the screen's size in points.
    ///   - theme: the theme whose tokens to read.
    /// - Returns: the page color.
    public static func backgroundColor(for screenSize: CGSize, theme: Theme) -> Color {
        screenSize.width <= 759 ? theme.edge : theme.bg
    }
}
