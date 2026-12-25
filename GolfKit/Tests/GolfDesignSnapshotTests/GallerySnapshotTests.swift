import GolfCore
import GolfDesign
import SnapshotTesting
import Testing
import UIKit

@testable import Golf

// M0 Task 15 — the snapshot layer (DESIGN §15.1, §15.3, §16.2 step 4): the
// component gallery held against committed iOS baselines, per theme and
// size, Reduce Motion on so nothing drifts.
//
// The baselines live in `__Snapshots__/` next to this file — one PNG per
// case (`gallery-<theme>-<size>.png`, the stem the web reference shots in
// golf-ios `Reference/` carry). They are recorded once on the iPhone
// simulator, reviewed by eye against the web references, and committed; the
// CI step (`xcodebuild test`) asserts against them with
// `SNAPSHOT_TESTING_RECORD` unset. Recording is a dev-only act:
//
//   SNAPSHOT_TESTING_RECORD=all xcodebuild test -project Golf.xcodeproj \
//     -scheme Golf -destination 'platform=iOS Simulator,name=iPhone 18 Pro'
//
// These tests run on the iOS Simulator only — the project's
// GolfDesignSnapshotTests target, hosted by Golf.app (the gallery and the
// Backdrop assets live there) — so `swift test --package-path GolfKit` never
// sees them and the macOS suite stays green. Record and run on the iPhone
// simulator: the phone baselines carry the phone's 3x scale and the suite's
// render draws the window's own layers.
//
// The web shots stay the human-review reference (DESIGN §15.3: text
// rasterization differs between WebKit and Core Text); these baselines hold
// the iOS side against regression — a changed pixel is a finding, and the
// side-by-side sheets (tools/ios/reference_shots.mjs --compare) judge it.

@Suite("Gallery snapshots", .serialized)
struct GallerySnapshotTests {
    /// Every theme × size matches its committed baseline. The tolerance is
    /// per-pixel perceptual 0.95: two settled renders of one gallery differ
    /// in ~19 pixels, all ±1/255 on near-black antialiased edges (the
    /// renderer's dither entropy across processes), which the library's
    /// minimum-perceptual check fails at 0.98 but passes at 0.95 — while a
    /// real regression (wrong palette, shifted sticker) is ΔE 20+ over whole
    /// regions and fails either way. The 98% example in the handoff cannot
    /// pass across a record/assert boundary on a near-black theme; see the
    /// ledger's Task 15 ruling.
    ///
    /// The cases run in one test (not `arguments:`) so the baseline file
    /// names stay the library's stable `<testName>.<named>.png` shape,
    /// without Swift Testing's parameterized-name mangling in the prefix.
    @Test("gallery matches its committed baseline")
    @MainActor
    func galleryMatchesBaseline() {
        for galleryCase in GalleryCase.all {
            let start = Date()
            FileHandle.standardError.write(Data("SNAPSHOT_TRACE start \(galleryCase.stem)\n".utf8))
            let image = renderGallery(
                theme: Theme.resolve(galleryCase.theme), size: galleryCase.size)
            let renderSecs = String(format: "%.2f", Date().timeIntervalSince(start))
            FileHandle.standardError.write(
                Data("SNAPSHOT_TRACE rendered \(galleryCase.stem) in \(renderSecs)s\n".utf8))
            assertSnapshot(
                of: image,
                as: .image(
                    precision: 1,
                    perceptualPrecision: 0.95,
                    scale: galleryCase.size.snapshotScale
                ),
                named: galleryCase.stem
            )
            let totalSecs = String(format: "%.2f", Date().timeIntervalSince(start))
            FileHandle.standardError.write(
                Data("SNAPSHOT_TRACE asserted \(galleryCase.stem) in \(totalSecs)s\n".utf8))
        }
    }

    /// Two renders of one gallery are pixel-identical up to the pipeline's
    /// rasterization jitter: the render seam is deterministic in pose
    /// (Reduce Motion freezes every drift, B §7.5), which is what makes a
    /// baseline a baseline — a pose that moves between renders is not one.
    /// The tolerance is the shared settle fraction (the measured jitter,
    /// 0.0086%, with headroom): a real regression — a drift that restarted,
    /// a wrong palette — moves whole stickers, thousands of pixels.
    @Test("two renders of one gallery are pixel-identical")
    @MainActor
    func galleryRenderIsDeterministic() {
        let first = renderGallery(theme: .golf, size: .phone)
        let second = renderGallery(theme: .golf, size: .phone)
        let differing = differingPixelFraction(first, second)
        let percent = differing.map { String(format: "%.4f%%", $0 * 100) } ?? "an unknown fraction"
        #expect(
            (differing ?? 1) <= galleryRenderStableFraction,
            """
            two renders of the golf gallery at the phone size differ in \(percent) \
            of their pixels — over the shared settle tolerance
            """
        )
    }
}
