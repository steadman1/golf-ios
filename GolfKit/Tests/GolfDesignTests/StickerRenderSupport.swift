import CoreGraphics
import GolfDesign
import SwiftUI

// M0 Task 10 — the render-pipeline helpers the sticker tests share, kept out
// of `StickerTests.swift` so each file stays within the lint budgets
// (DESIGN §14.6). Nothing here is production code: it renders views offscreen
// and reads their pixels so the tests can pin geometry and paint.

/// Renders `view` offscreen at `scale` and returns its image.
@MainActor
func renderImage(_ view: some View, scale: CGFloat = 2) -> CGImage? {
    let renderer = ImageRenderer(content: view)
    renderer.scale = scale
    return renderer.cgImage
}

/// Stages a view in `theme` with Reduce Motion forced to `reduceMotion`.
///
/// The theme carries its context triple too: on the web, switching `data-theme`
/// re-points `--c`/`--c2`/`--ct` at the theme's own fairway colors
/// (style.css:193-195 under each theme block), so a faithful stage sets the
/// palette the theme would wear. A caller that scopes a surface's own triple
/// (`.golfPalette(.seat(2))`) inside the view still wins — the inner
/// environment value overrides the stage's (probed).
///
/// This SDK exposes `accessibilityReduceMotion` as get-only; the underscored
/// key is the settable environment backing the public getter reads — the same
/// seam `IdleDriftModifier` gates on (B §7.5).
@MainActor
func stickerStage(_ view: some View, theme: Theme, reduceMotion: Bool) -> some View {
    view
        .golfTheme(theme)
        .golfPalette(.context(in: theme))
        .environment(\._accessibilityReduceMotion, reduceMotion)
}

/// One rendered pixel — sRGB RGBA with premultiplied alpha, as read back.
struct Pixel: Equatable {
    let red: Int
    let green: Int
    let blue: Int
    let alpha: Int
}

/// One rendered image's pixels, plus the helpers the sticker tests read it
/// with: ink presence, the ink bounding box, enclosed (real) holes, and the
/// top/bottom ink split that catches a flipped glyph.
struct Pixels {
    let width: Int
    let height: Int
    let bytes: [UInt8]

    init(_ image: CGImage) {
        width = image.width
        height = image.height
        var buffer = [UInt8](repeating: 0, count: width * height * 4)
        let context = CGContext(
            data: &buffer,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
        // A failed allocation here would mean the test harness is broken,
        // not the sticker (§14.2 allows force unwraps in tests).
        guard let context else {
            bytes = buffer
            return
        }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        bytes = buffer
    }

    /// The pixel at point `(x, y)` in image coordinates (origin top-left).
    func pixel(atX x: Int, atY y: Int) -> Pixel {
        let index = (y * width + x) * 4
        guard bytes.indices.contains(index + 3) else {
            return Pixel(red: 0, green: 0, blue: 0, alpha: 0)
        }
        return Pixel(
            red: Int(bytes[index]), green: Int(bytes[index + 1]),
            blue: Int(bytes[index + 2]), alpha: Int(bytes[index + 3]))
    }

    /// Whether a pixel carries ink — anything not fully transparent.
    func isInk(atX x: Int, atY y: Int) -> Bool {
        pixel(atX: x, atY: y).alpha > 8
    }

    /// The bounding box of every inked pixel, or nil when nothing is drawn.
    var inkBounds: CGRect? {
        var minX = width
        var minY = height
        var maxX = -1
        var maxY = -1
        for y in 0..<height {
            for x in 0..<width where isInk(atX: x, atY: y) {
                minX = min(minX, x)
                minY = min(minY, y)
                maxX = max(maxX, x)
                maxY = max(maxY, y)
            }
        }
        guard maxX >= minX, maxY >= minY else { return nil }
        return CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
    }

    /// Transparent pixels enclosed by ink — pixels with alpha <= 8 that no
    /// path of transparent pixels can reach from the image border. A solid
    /// disc has none; a symbol whose holes are real (the gear's wedge gaps,
    /// B §4.2) leaves a few hundred enclosed by its outline.
    func interiorTransparentCount() -> Int {
        var outside = [Bool](repeating: false, count: width * height)
        var queue: [Int] = []
        func flood(_ x: Int, _ y: Int) {
            guard x >= 0, y >= 0, x < width, y < height else { return }
            let index = y * width + x
            if !outside[index], !isInk(atX: x, atY: y) {
                outside[index] = true
                queue.append(index)
            }
        }
        for x in 0..<width {
            flood(x, 0)
            flood(x, height - 1)
        }
        for y in 0..<height {
            flood(0, y)
            flood(width - 1, y)
        }
        while let index = queue.popLast() {
            flood(index % width + 1, index / width)
            flood(index % width - 1, index / width)
            flood(index % width, index / width + 1)
            flood(index % width, index / width - 1)
        }
        var enclosed = 0
        for y in 0..<height {
            for x in 0..<width where !isInk(atX: x, atY: y) && !outside[y * width + x] {
                enclosed += 1
            }
        }
        return enclosed
    }

    /// The inked-pixel count in the top versus bottom third of the ink
    /// bounding box — an upright letterform with a bowl (a "b") is bottom
    /// heavy; a vertically flipped one is top heavy.
    func inkSplitTopBottom() -> (top: Int, bottom: Int)? {
        guard let bounds = inkBounds else { return nil }
        let third = Int(bounds.height / 3)
        let topEdge = Int(bounds.minY)
        var top = 0
        var bottom = 0
        for y in 0..<height {
            for x in 0..<width where isInk(atX: x, atY: y) {
                if y < topEdge + third {
                    top += 1
                } else if y >= topEdge + 2 * third {
                    bottom += 1
                }
            }
        }
        return (top, bottom)
    }
}
