import CoreText
import Foundation
import SwiftUI
import os

#if canImport(UIKit)
    import UIKit
#elseif canImport(AppKit)
    import AppKit
#endif

/// The one seam between the app and the two font families (DESIGN §3.2 O1,
/// §8.4): Seurat for words, SF Pro Rounded for sticker numerals and the
/// arched titles. A substitute face is a one-line change here — O1 keeps
/// Seurat in Debug/internal builds only until licensed, so the swap must
/// never ripple past this type.
///
/// Sizes are design points `Unit` has already scaled (DESIGN §8.4, §12):
/// `seurat(size:)` uses `fixedSize:` so the face never double-scales with
/// Dynamic Type; reading surfaces that want Dynamic Type opt in explicitly
/// with `scalesWithDynamicType: true`.
///
/// The rough-cut ladder for sticker text is NOT here — it is pure logic in
/// `RoughEdge.cut` (GolfCore, Task 5); `StickerText` (Task 10) asks it for
/// the cut and uses `seuratCTFont`/`ellipsisCTFont` for the outlines.
public enum Typography: Sendable {
    private static let logger = Logger(subsystem: "dev.sleptsov.golf", category: "Typography")

    /// The bundled Seurat face's PostScript name (web: style.css:6-14 —
    /// family "FOT-Seurat Pro", the 700 "B" face; the name table carries
    /// "SeuratPro-B" as both nameID 4 and 6).
    public static let seuratPostScriptName = "SeuratPro-B"

    /// Seurat at `size` design points — the body face for every label,
    /// button, title, hint, table and paragraph (web: style.css:185-186
    /// `--text`; B §3.2). Only one weight exists: this face answers 600–900
    /// whatever a rule asks for (B §3.1), so there is no weight parameter.
    /// Fixed size by default — `Unit` owns all screen scaling (DESIGN §8.4,
    /// §12); pass `scalesWithDynamicType: true` only on reading surfaces.
    public static func seurat(size: CGFloat, scalesWithDynamicType: Bool = false) -> Font {
        FontRegistration.registerFonts()
        if scalesWithDynamicType {
            return .custom(seuratPostScriptName, size: size)
        }
        return .custom(seuratPostScriptName, fixedSize: size)
    }

    /// The Seurat face as a Core Text font — `StickerText` (Task 10) draws
    /// glyph outlines from it and roughens them at the `RoughEdge.cut` step.
    /// Resolves the bundled OTF directly through the font manager, so the
    /// face is always the file in this bundle. Degrades to the system face
    /// (logged) if the bundle is missing the file, so a broken build renders
    /// in the wrong face instead of crashing (DESIGN §14.16).
    public static func seuratCTFont(size: CGFloat) -> CTFont {
        FontRegistration.registerFonts()
        if let font = seuratCTFace(size: size) {
            return font
        }
        logger.error("Seurat face unavailable — sticker text falls back to the system face")
        return fallbackCTFont(size: size)
    }

    /// SF Pro Rounded at `size`, weights 700 (.bold) and 800 (.heavy) — the
    /// sticker-numeral and arched-title face (web: style.css:105-122,
    /// 187-189 `--round`; B §3.2, §3.6). No bundling: the system rounded
    /// design is SF Pro Rounded on the OS (B §3.6).
    public static func rounded(size: CGFloat, weight: Font.Weight = .bold) -> Font {
        Font.system(size: size, weight: weight, design: .rounded)
    }

    /// The rounded system face as a Core Text font, for the same Core Text
    /// pipeline as `seuratCTFont`. "SF Pro Rounded" is not name-resolvable
    /// on either platform (verified: it falls back to Helvetica); the
    /// supported route is the system font's rounded design descriptor, which
    /// resolves to the system UI rounded face — family
    /// ".AppleSystemUIFontRounded", which IS SF Pro Rounded on the OS
    /// (B §3.6). Degrades to the system face (logged) if the design
    /// descriptor cannot be built.
    public static func roundedCTFont(size: CGFloat, weight: Font.Weight = .bold) -> CTFont {
        if let font = roundedCTFace(size: size, weight: weight) {
            return font
        }
        logger.error("Rounded system face unavailable — falling back to the system face")
        return fallbackCTFont(size: size)
    }

    /// The ellipsis face — Seurat's own U+2026 floats at mid-height (a
    /// Japanese face), so the web draws that one character from SF Pro
    /// Rounded Bold: the second `@font-face` under the same family, limited
    /// to `unicode-range: U+2026` (web: style.css:15-28; B §3.1). It is the
    /// rounded 700 face.
    public static func ellipsisFont(size: CGFloat) -> Font {
        rounded(size: size, weight: .bold)
    }

    /// The ellipsis face as a Core Text font (web: style.css:15-28) —
    /// `StickerText` substitutes it for U+2026 wherever Seurat would draw
    /// it. Same face as `rounded(size:weight: .bold)`.
    public static func ellipsisCTFont(size: CGFloat) -> CTFont {
        roundedCTFont(size: size, weight: .bold)
    }

    // MARK: - Internals

    /// The bundled Seurat OTF resolved through the font manager — works
    /// whether or not registration has run, and is always the file in this
    /// bundle rather than whatever a stale name lookup might return.
    private static func seuratCTFace(size: CGFloat) -> CTFont? {
        guard let url = Bundle.module.url(forResource: "SeuratProB-Regular", withExtension: "otf"),
            let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL)
                as? [CTFontDescriptor],
            let descriptor = descriptors.first
        else { return nil }
        return CTFontCreateWithFontDescriptor(descriptor, size, nil)
    }

    /// The system rounded design as a Core Text font. The design descriptor's
    /// attribute dictionary bridges to Core Text unchanged — the keys are the
    /// shared NSFont*/NSCTFont* namespace (`kCTFontFamilyNameAttribute`'s
    /// value is literally "NSFontFamilyAttribute"). Verified to resolve to
    /// ".AppleSystemUIFontRounded" with weight traits 0.4 (.bold) and 0.56
    /// (.heavy) on both macOS and the iOS Simulator.
    private static func roundedCTFace(size: CGFloat, weight: Font.Weight) -> CTFont? {
        #if canImport(UIKit)
            let font = UIFont.systemFont(ofSize: size, weight: systemWeight(weight))
        #elseif canImport(AppKit)
            let font = NSFont.systemFont(ofSize: size, weight: systemWeight(weight))
        #else
            return nil
        #endif
        guard let designDescriptor = font.fontDescriptor.withDesign(.rounded) else { return nil }
        let descriptor = CTFontDescriptorCreateWithAttributes(
            designDescriptor.fontAttributes as CFDictionary)
        return CTFontCreateWithFontDescriptor(descriptor, size, nil)
    }

    /// The system UI face — the web's own fallback end-stop (`system-ui`,
    /// web: style.css:185-186). Only used when a face cannot resolve; every
    /// call site logs alongside (DESIGN §14.16).
    private static func fallbackCTFont(size: CGFloat) -> CTFont {
        if let systemFont = CTFontCreateUIFontForLanguage(.system, size, nil) {
            return systemFont
        }
        return CTFontCreateWithName("Helvetica" as CFString, size, nil)
    }

    #if canImport(UIKit)
        /// Maps a SwiftUI weight to the UIKit system weight; the nine standard
        /// weights correspond one-to-one, anything else degrades to regular.
        private static func systemWeight(_ weight: Font.Weight) -> UIFont.Weight {
            switch weight {
            case .ultraLight: return .ultraLight
            case .thin: return .thin
            case .light: return .light
            case .regular: return .regular
            case .medium: return .medium
            case .semibold: return .semibold
            case .bold: return .bold
            case .heavy: return .heavy
            case .black: return .black
            default: return .regular
            }
        }
    #elseif canImport(AppKit)
        /// Maps a SwiftUI weight to the AppKit system weight; the nine standard
        /// weights correspond one-to-one, anything else degrades to regular.
        private static func systemWeight(_ weight: Font.Weight) -> NSFont.Weight {
            switch weight {
            case .ultraLight: return .ultraLight
            case .thin: return .thin
            case .light: return .light
            case .regular: return .regular
            case .medium: return .medium
            case .semibold: return .semibold
            case .bold: return .bold
            case .heavy: return .heavy
            case .black: return .black
            default: return .regular
            }
        }
    #endif
}
