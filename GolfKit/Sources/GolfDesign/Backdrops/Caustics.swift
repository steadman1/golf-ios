import GolfCore
import SwiftUI

/// M0 Task 12 — Pool's sunlight over the water (B §6.8; DESIGN §8.7): two
/// layers of the one pre-rendered 480 px tile (B §6.8: "pre-render it once …
/// it needs no live filter"), at 480 and 640 pt, opacity 0.19 and 0.13,
/// sliding diagonally in opposite directions over 38 s and 52 s, linearly and
/// forever — the web's `#caustics::before`/`::after` (style.css:700-723;
/// index.html:48). Sizes are points, not rem (DESIGN §8.7). Each layer runs
/// one tile past the screen on the sides it comes from and slides exactly one
/// tile, so the loop has no seam; the sheet clips them (style.css:681-685).
///
/// The web keeps the element in every theme and hides it with `display:
/// none` (style.css:686-691); natively the caller shows it only for Pool.
/// Under Reduce Motion both layers are still there, held still
/// (style.css:725-734; B §6.8). It never takes a touch (DESIGN §8.7).
public struct Caustics: View {
    // MARK: - B §6.8's layer table (style.css:706-723)

    /// The `::before` layer's tile, in points (style.css:709).
    public static let mainTileSize: CGFloat = 480
    /// The `::before` layer's opacity (style.css:710).
    public static let mainOpacity: Double = 0.19
    /// The `caustics` keyframes' duration, seconds (style.css:711, 714-718).
    public static let mainDuration: TimeInterval = 38
    /// The `::after` layer's tile, in points (style.css:712: `640px`).
    public static let backTileSize: CGFloat = 640
    /// The `::after` layer's opacity (style.css:713).
    public static let backOpacity: Double = 0.13
    /// The `caustics-back` keyframes' duration, seconds (style.css:712, 719-723).
    public static let backDuration: TimeInterval = 52

    /// The pre-rendered tile's image set (B §6.8; rendered by
    /// `tools/ios/render_caustics.mjs`) — the web's own stem, resolving bare
    /// like the rest of the catalog (DESIGN §8.8).
    static let tileName = "caustics-480"

    private let bundle: Bundle
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var mainDrift = false
    @State private var backDrift = false

    /// - Parameter bundle: where the tile image set lives — the app bundle by
    ///     default.
    public init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    /// One drifting layer's numbers — B §6.8's table rows, kept together so
    /// the layer builder takes three parameters instead of seven.
    private struct Layer {
        let tileSize: CGFloat
        let opacity: Double
        let baseOffset: CGSize
        let drift: CGSize
        let duration: TimeInterval
    }

    public var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                layer(
                    Layer(
                        tileSize: Self.mainTileSize, opacity: Self.mainOpacity,
                        baseOffset: CGSize(width: -Self.mainTileSize, height: -Self.mainTileSize),
                        drift: CGSize(width: Self.mainTileSize, height: Self.mainTileSize),
                        duration: Self.mainDuration),
                    drifting: mainDrift, screen: proxy.size)
                layer(
                    Layer(
                        tileSize: Self.backTileSize, opacity: Self.backOpacity,
                        baseOffset: .zero,
                        drift: CGSize(width: -Self.backTileSize, height: -Self.backTileSize),
                        duration: Self.backDuration),
                    drifting: backDrift, screen: proxy.size)
            }
        }
        .ignoresSafeArea()
        .clipped()
        .allowsHitTesting(false)
        .onAppear {
            // Reduce Motion holds both layers still (style.css:725-734);
            // everything else slides one tile, linearly, forever.
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: Self.mainDuration).repeatForever(autoreverses: false)) {
                mainDrift = true
            }
            withAnimation(.linear(duration: Self.backDuration).repeatForever(autoreverses: false)) {
                backDrift = true
            }
        }
    }

    /// One tiled layer: the tile repeated over the screen plus one tile on
    /// the sides it comes from, shifted by `baseOffset` and drifting by
    /// `drift` while `drifting` (the keyframe's `to` translate).
    private func layer(_ layer: Layer, drifting: Bool, screen: CGSize) -> some View {
        let columns = Int(ceil((screen.width + layer.tileSize) / layer.tileSize))
        let rows = Int(ceil((screen.height + layer.tileSize) / layer.tileSize))
        return Image(Self.tileName, bundle: bundle)
            .resizable(resizingMode: .tile)
            .frame(
                width: CGFloat(columns) * layer.tileSize,
                height: CGFloat(rows) * layer.tileSize, alignment: .topLeading
            )
            .offset(
                x: layer.baseOffset.width + (drifting ? layer.drift.width : 0),
                y: layer.baseOffset.height + (drifting ? layer.drift.height : 0)
            )
            .opacity(layer.opacity)
    }
}
