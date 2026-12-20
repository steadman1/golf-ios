import GolfCore
import GolfDesign
import SwiftUI
import UIKit

@testable import Golf

// M0 Task 15 — the gallery snapshot render seam (DESIGN §15.1's snapshot
// layer, §15.3's reference sizes): renders the REAL ComponentGallery — the
// surface the sticker work is verified on — at the phone and iPad point
// sizes, Reduce Motion frozen, through the view hierarchy the screen shows.
//
// Why a window and not ImageRenderer: a ScrollView renders zero ink through
// ImageRenderer (probed on this toolchain: a framed ScrollView drew nothing,
// the same finding Task 13's scrolls ruling recorded), and the gallery is a
// ScrollView. A UIHostingController in a UIWindow draws the real hierarchy —
// backdrop assets from the app's catalog, the caustics sheet, every sticker —
// exactly as the simulator shows it.
//
// Why the render waits to settle: the backdrop art arrives from the asset
// system asynchronously (`Image(imageName:)` — Backdrop.swift), and the app
// root's own window warms only the golf fairway at launch; a poker or night
// render taken on the first display pass can draw before its backdrop has
// landed (measured: whole-screen mismatches against the recorded baseline,
// 97% of pixels off on poker). Two consecutive draws inside the
// rasterization-jitter tolerance mean the hierarchy is done changing — that
// is what makes the capture a baseline rather than a frame of an in-flight
// load.

/// The two screen sizes the gallery is verified at (DESIGN §15.3): the
/// iPhone point size and the iPad point size.
enum GallerySize: String, CaseIterable, Sendable, CustomStringConvertible {
    /// 402×874 pt — the iPhone size the web reference shots use.
    case phone
    /// 820×1180 pt — the iPad size the web reference shots use.
    case ipad

    /// The point size of the frame.
    var frame: CGSize {
        switch self {
        case .phone: return CGSize(width: 402, height: 874)
        case .ipad: return CGSize(width: 820, height: 1180)
        }
    }

    /// The pixel scale the committed baselines carry — the phone's 3x and the
    /// iPad's 2x, the same scales `Reference/gallery-*.png` use, so a
    /// baseline and its web reference read at one size.
    var snapshotScale: CGFloat {
        switch self {
        case .phone: return 3
        case .ipad: return 2
        }
    }

    var description: String { rawValue }
}

/// One gallery snapshot: a theme at a size.
struct GalleryCase: Hashable, Sendable, CustomStringConvertible {
    /// The theme the gallery wears.
    let theme: ThemeID
    /// The size the gallery is framed at.
    let size: GallerySize

    /// All ten cases — five themes × two sizes, themes in ui.js:375-381's
    /// order (golf, poker, night, pool, focus).
    static let all: [GalleryCase] = ThemeID.allCases.flatMap { theme in
        GallerySize.allCases.map { size in GalleryCase(theme: theme, size: size) }
    }

    /// The baseline's file stem: `gallery-<theme>-<size>` — the same stem the
    /// web reference shot carries (golf-ios `Reference/`).
    var stem: String { "gallery-\(theme.rawValue)-\(size.rawValue)" }

    var description: String { stem }
}

/// The fraction of pixels two consecutive draws may differ in and still count
/// as settled: the pipeline's rasterization jitter (measured at 0.0086%
/// between two full renders; see the determinism test's ruling) with headroom.
/// A real change — a drifting pose, a backdrop that has landed — moves whole
/// stickers (thousands of pixels), far past it.
let galleryRenderStableFraction = 0.0005

/// The whole wait for the settle loop, in seconds: an asset that has not
/// landed by then is a finding, not a longer wait.
let galleryRenderSettleDeadline: TimeInterval = 8.0

/// Renders the component gallery in the given theme at the given size, with
/// Reduce Motion on so nothing drifts (B §7.5; DESIGN §15.1's "Reduce Motion
/// on so nothing drifts"), waiting for the render to settle first (the file
/// header's asset-race note).
///
/// The gallery is framed at the size's point size and rendered at its pixel
/// scale; the unit is the page unit the web would compute for that width
/// (B §1.1), the same environment the app root sets (GolfApp's
/// `Unit.page(width:)`).
///
/// - Parameters:
///   - theme: the theme to wear.
///   - size: the screen size to frame and render at.
/// - Returns: the settled render, at the size's pixel scale.
@MainActor
func renderGallery(theme: Theme, size: GallerySize) -> UIImage {
    let gallery = ComponentGallery()
        .golfTheme(theme)
        .golfUnit(Unit.page(width: size.frame.width))
        .environment(\._accessibilityReduceMotion, true)
        .frame(width: size.frame.width, height: size.frame.height)

    let hosting = UIHostingController(rootView: gallery)
    hosting.view.frame = CGRect(origin: .zero, size: size.frame)
    let window = UIWindow(frame: hosting.view.bounds)
    window.rootViewController = hosting
    window.isHidden = false
    defer {
        window.rootViewController = nil
        window.isHidden = true
    }

    // The first display pass: layout plus a beat for SwiftUI's initial
    // render (the test owns the main thread, so the run loop is spun rather
    // than waiting on a display link the test thread would block).
    spinMainRunLoop(for: 1.0)
    hosting.view.layoutIfNeeded()

    // The settle loop: draw, beat, draw again; two draws inside the jitter
    // tolerance mean the hierarchy stopped changing.
    var image = normalizedSnapshot(drawGallery(hosting, size: size))
    var previous: UIImage?
    let deadline = Date().addingTimeInterval(galleryRenderSettleDeadline)
    while Date() < deadline {
        spinMainRunLoop(for: 0.5)
        hosting.view.layoutIfNeeded()
        let next = normalizedSnapshot(drawGallery(hosting, size: size))
        if let previous, isStable(previous, next) {
            return next
        }
        previous = next
        image = next
    }
    return image
}

/// Whether two draws count as the same frame: the share of differing pixels
/// sits inside the settle tolerance (a nil fraction means the images could
/// not be compared at all, which is never stable).
///
/// - Parameters:
///   - left: the earlier draw.
///   - right: the later draw.
/// - Returns: true when the two are within tolerance.
func isStable(_ left: UIImage, _ right: UIImage) -> Bool {
    (differingPixelFraction(left, right) ?? 1) <= galleryRenderStableFraction
}

/// Redraws a rendered image into an 8-bit sRGB context before it leaves the
/// seam.
///
/// `UIGraphicsImageRenderer` hands back the device's wide-gamut space at
/// 16 bits per channel (probed: `kCGColorSpaceExtendedSRGB`, 64 bpp), while
/// the bytes the snapshot library reloads from disk come back Display P3 at
/// 64 bpp — and its comparison path diffs the raw CGImages when the fast
/// byte compare misses, so two renders of one screen would never match
/// themselves across a record/assert boundary (measured: 97% of poker's
/// pixels "differing" between byte-identical renders). Drawing through an
/// explicit sRGB 8-bit context gives every capture the same bytes to carry.
///
/// - Parameter image: the renderer's output.
/// - Returns: the image redrawn in 8-bit sRGB at the same size and scale;
///   the input itself when it cannot be read.
func normalizedSnapshot(_ image: UIImage) -> UIImage {
    guard let cgImage = image.cgImage else { return image }
    let width = cgImage.width
    let height = cgImage.height
    var pixels = [UInt8](repeating: 0, count: width * height * 4)
    guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return image }
    guard
        let context = CGContext(
            data: &pixels, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: width * 4, space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
    else { return image }
    context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
    guard let normalized = context.makeImage() else { return image }
    return UIImage(
        cgImage: normalized, scale: image.scale, orientation: image.imageOrientation
    )
}

/// One draw of the hosted gallery at the size's pixel scale.
@MainActor
private func drawGallery<Content: View>(
    _ hosting: UIHostingController<Content>, size: GallerySize
) -> UIImage {
    let format = UIGraphicsImageRendererFormat()
    format.scale = size.snapshotScale
    let renderer = UIGraphicsImageRenderer(size: size.frame, format: format)
    return renderer.image { _ in
        hosting.view.drawHierarchy(in: hosting.view.bounds, afterScreenUpdates: true)
    }
}

/// Spins the main run loop for `seconds`, letting SwiftUI's display passes
/// run while the test thread owns it.
@MainActor
private func spinMainRunLoop(for seconds: TimeInterval) {
    let deadline = Date().addingTimeInterval(seconds)
    while Date() < deadline {
        RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.05))
    }
}

/// The fraction of pixels whose channels differ between two same-size
/// images; nil when the images are not the same size or cannot be read.
func differingPixelFraction(_ left: UIImage, _ right: UIImage) -> Double? {
    guard let leftImage = left.cgImage, let rightImage = right.cgImage,
        leftImage.width == rightImage.width, leftImage.height == rightImage.height
    else { return nil }
    let width = leftImage.width
    let height = rightImage.height
    var leftPixels = [UInt8](repeating: 0, count: width * height * 4)
    var rightPixels = [UInt8](repeating: 0, count: width * height * 4)
    let space = CGColorSpaceCreateDeviceRGB()
    let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
    guard
        let leftContext = CGContext(
            data: &leftPixels, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: width * 4, space: space, bitmapInfo: bitmapInfo
        ),
        let rightContext = CGContext(
            data: &rightPixels, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: width * 4, space: space, bitmapInfo: bitmapInfo
        )
    else { return nil }
    leftContext.draw(leftImage, in: CGRect(x: 0, y: 0, width: width, height: height))
    rightContext.draw(rightImage, in: CGRect(x: 0, y: 0, width: width, height: height))
    var differing = 0
    for index in stride(from: 0, to: leftPixels.count, by: 4) {
        let differs =
            leftPixels[index] != rightPixels[index]
            || leftPixels[index + 1] != rightPixels[index + 1]
            || leftPixels[index + 2] != rightPixels[index + 2]
            || leftPixels[index + 3] != rightPixels[index + 3]
        if differs { differing += 1 }
    }
    return Double(differing) / Double(width * height)
}
