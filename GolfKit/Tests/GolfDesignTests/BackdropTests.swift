import GolfCore
import GolfDesign
import SwiftUI
import Testing

// M0 Task 12 contract: the five-theme backdrop and Pool's caustics (B
// §6.1–6.8; DESIGN §8.7). The geometry is B §6.1's worked table to the point;
// the caustics constants are B §6.8's table verbatim; every theme's backdrop
// renders through `ImageRenderer` — Focus as pure black, the rest as whatever
// the theme paints (the raster art itself is verified in the simulator and
// against the web in the gallery review, DESIGN §15.3).

// MARK: - Geometry (B §6.1)

/// The fairway image size for B §6.1's six worked screen sizes, on all three
/// fairway-shaped themes, within 0.1 pt: height `min(148vh, max(122vh, 250vw))`,
/// width `height · 760/1276` (style.css:652-653; the table at B §6.1).
@Test func testBackdropGeometryMatchesBDesignSystemSection61() throws {
    struct Row: Sendable {
        let screen: CGSize
        let height: Double
        let width: Double
    }

    let table: [Row] = [
        Row(screen: CGSize(width: 375, height: 667), height: 937.5, width: 558.4),
        Row(screen: CGSize(width: 393, height: 852), height: 1039.4, width: 619.1),
        Row(screen: CGSize(width: 440, height: 956), height: 1166.3, width: 694.7),
        Row(screen: CGSize(width: 744, height: 1133), height: 1676.8, width: 998.7),
        Row(screen: CGSize(width: 820, height: 1180), height: 1746.4, width: 1040.2),
        Row(screen: CGSize(width: 1024, height: 1366), height: 2021.7, width: 1204.1),
    ]
    for id in [ThemeID.golf, .night, .poker] {
        for row in table {
            let size = BackdropGeometry.size(for: row.screen, id: id)
            #expect(
                abs(size.height - row.height) < 0.1,
                "\(id) at \(row.screen): height \(size.height), expected \(row.height)")
            #expect(
                abs(size.width - row.width) < 0.1,
                "\(id) at \(row.screen): width \(size.width), expected \(row.width)")
        }
    }
}

/// Pool's image: exactly as tall as the screen, width `height · 1903/1231`,
/// centered with its sides cut (style.css:673-675; B §6.8).
@Test func testBackdropPoolGeometryMatchesBDesignSystemSection68() throws {
    for screen in [
        CGSize(width: 393, height: 852), CGSize(width: 820, height: 1180),
        CGSize(width: 1024, height: 1366),
    ] {
        let size = BackdropGeometry.size(for: screen, id: .pool)
        #expect(abs(size.height - screen.height) < 0.1, "pool height at \(screen)")
        #expect(
            abs(size.width - screen.height * (1903.0 / 1231.0)) < 0.1,
            "pool width at \(screen)")
    }
}

/// Focus draws nothing but the page color (style.css:735-738; B §6.5).
@Test func testBackdropFocusHasNoImage() throws {
    #expect(BackdropGeometry.size(for: CGSize(width: 393, height: 852), id: .focus) == .zero)
}

/// The page color behind the image: `--edge` on phones (≤759 px wide) and
/// `--bg` from 760 px up (style.css:661-666; B §6.1).
@Test func testBackdropPageColorIsEdgeOnPhonesAndBgOnWide() throws {
    let phone = CGSize(width: 375, height: 667)
    let boundary = CGSize(width: 759, height: 956)
    let wide = CGSize(width: 760, height: 1180)
    for theme in [Theme.golf, .poker, .night, .pool, .focus] {
        #expect(
            BackdropGeometry.backgroundColor(for: phone, theme: theme) == theme.edge,
            "\(theme.id) phone page color")
        #expect(
            BackdropGeometry.backgroundColor(for: boundary, theme: theme) == theme.edge,
            "\(theme.id) 759 px page color")
        #expect(
            BackdropGeometry.backgroundColor(for: wide, theme: theme) == theme.bg,
            "\(theme.id) wide page color")
    }
}

// MARK: - Caustics constants (B §6.8)

/// B §6.8's layer table verbatim: 480 pt tile at 0.19 over 38 s, 640 pt tile
/// at 0.13 over 52 s (style.css:706-723). Sizes are points, not rem (DESIGN
/// §8.7). `@MainActor` — the constants live on `Caustics`, a `View` the SDK
/// isolates to the main actor, so reading them here joins that domain (the
/// established seam for View-touching tests).
@Test @MainActor func testCausticsConstants() throws {
    #expect(Caustics.mainTileSize == 480)
    #expect(Caustics.mainOpacity == 0.19)
    #expect(Caustics.mainDuration == 38)
    #expect(Caustics.backTileSize == 640)
    #expect(Caustics.backOpacity == 0.13)
    #expect(Caustics.backDuration == 52)
}

// MARK: - Renders

/// Every theme's backdrop renders through `ImageRenderer`; Focus is solid
/// `#000` (B §6.5). The raster art is not in the test bundle (the asset
/// catalog lives in the app target), so the other four render as their page
/// color over nothing — the point here is that the view composes.
@Test @MainActor func testBackdropViewsRender() throws {
    for id in ThemeID.allCases {
        let theme = Theme.resolve(id)
        let image = try #require(
            renderImage(Backdrop(theme: theme).frame(width: 393, height: 852)),
            "\(id) backdrop rendered no image")
        if id == .focus {
            let pixels = Pixels(image)
            for point in [(0, 0), (392, 0), (0, 851), (392, 851), (196, 425)] {
                let pixel = pixels.pixel(atX: point.0 * 2, atY: point.1 * 2)
                #expect(
                    pixel.alpha == 255 && pixel.red == 0 && pixel.green == 0 && pixel.blue == 0,
                    "focus at \(point): \(pixel)")
            }
        }
    }
}
