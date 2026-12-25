import CoreText
import Foundation
import os

/// Registers `GolfDesign`'s bundled fonts with the process font manager so
/// Core Text and SwiftUI resolve them by name (B §3.1, §3.6; DESIGN §8.4).
///
/// Seurat — FOT-Seurat Pro B (`SeuratProB-Regular.otf`, converted once from
/// the web's `web/fonts/seurat-pro-b.woff2`; the conversion is committed and
/// CI does not redo it) — is a bundled commercial typeface (DESIGN §3.2 O1:
/// Debug/internal builds only; no App Store submission until licensed). It
/// lives in this package's resource bundle (`Bundle.module`) and is registered
/// here through `CTFontManagerRegisterFontsForURL`; the app calls
/// `registerFonts()` from `GolfApp.init` before the first render.
/// `UIAppFonts` is deliberately omitted: exactly one copy of the font ships
/// and font ownership stays inside `GolfDesign` — the O1 seam.
///
/// Registration runs exactly once through a static `let`, which is atomic and
/// thread-safe under Swift 6 strict concurrency without a lock, so repeat
/// calls from any thread are no-ops. "Already registered" (the face is up —
/// e.g. the launch hook and a test both register) counts as success; any
/// other failure is logged (DESIGN §14.16–17) and `Typography` degrades to
/// the system face rather than crashing.
public enum FontRegistration: Sendable {
    private static let logger = Logger(subsystem: "dev.sleptsov.golf", category: "Typography")

    /// Consuming this runs registration exactly once, before any caller
    /// proceeds (static `let` initialization is thread-safe and happens once
    /// per process).
    private static let registered: Void = {
        registerSeurat()
    }()

    /// Ensures the bundled fonts are registered with the process font
    /// manager. Idempotent and safe from any thread; `GolfApp.init` calls it
    /// at launch so the faces resolve before the first render (the web waits
    /// for its fonts before its first page too — web: style.css:1-5).
    public static func registerFonts() {
        _ = registered
    }

    private static func registerSeurat() {
        guard let url = Bundle.module.url(forResource: "SeuratProB-Regular", withExtension: "otf")
        else {
            logger.error(
                "SeuratProB-Regular.otf missing from the GolfDesign bundle — sticker text falls back to the system face"
            )
            return
        }
        var error: Unmanaged<CFError>?
        guard CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error) else {
            guard let cfError = error?.takeRetainedValue() as CFError? else {
                logger.error("Seurat registration failed with no error object")
                return
            }
            let nsError = cfError as NSError
            if isAlreadyRegistered(nsError) {
                return
            }
            logger.error(
                "Seurat registration failed: \(nsError.localizedDescription, privacy: .private)")
            return
        }
    }

    /// Re-registering a face already registered at this scope means the face
    /// is up, not a failure (CTFontManagerErrors.h:
    /// kCTFontManagerErrorAlreadyRegistered = 105).
    private static func isAlreadyRegistered(_ error: NSError) -> Bool {
        error.domain == (kCTFontManagerErrorDomain as String)
            && error.code == CTFontManagerError.alreadyRegistered.rawValue
    }
}
