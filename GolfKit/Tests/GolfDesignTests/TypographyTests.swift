import CoreText
import GolfDesign
import SwiftUI
import Testing

/// M0 Task 8 contract: `Typography` is the one seam between the app and the
/// two font families (DESIGN §3.2 O1, §8.4), and `FontRegistration` makes the
/// bundled Seurat face available at runtime:
///
/// - Seurat — `web/fonts/seurat-pro-b.woff2` (FOT-Seurat Pro B, the 700 "B"
///   face) converted to `Fonts/SeuratProB-Regular.otf`, registered from
///   `Bundle.module` (web: style.css:6-14; B §3.1, §3.6). One weight exists:
///   "whatever weight a rule asks for" is answered by this face (B §3.1), so
///   `seurat(size:)` never asks for a weight variant.
/// - SF Pro Rounded — the system rounded design, no bundling (web:
///   style.css:105-122; B §3.6: "On iOS, SF Pro Rounded is available natively
///   as the system font with the rounded design … at weights .bold (700) and
///   .heavy (800)"). It resolves as the system UI rounded font — family
///   ".AppleSystemUIFontRounded", UI design trait rounded — which IS SF Pro
///   Rounded on the OS; the family name "SF Pro Rounded" is not
///   name-resolvable on either platform (verified: it falls back to Helvetica
///   on macOS).
/// - The ellipsis — Seurat's own U+2026 floats at mid-height (a Japanese
///   face), so the web draws that one character from SF Pro Rounded Bold
///   (web: style.css:15-28; B §3.1). `ellipsisCTFont` is therefore the
///   rounded 700 face.
///
/// On the Seurat face's symbolic traits: CoreText sets the bold bit because
/// the source font's `usWeightClass` is 700 — it IS the "B" (bold) face, and
/// the web declares it `font-weight: 700` (web: style.css:13). The
/// invariants pinned here are the ones the spec states: the face resolves,
/// it is not italic, its weight is the declared 700 class, and the bundle
/// carries exactly this one face (one PostScript name, one file).

/// Reads a numeric Core Text trait (weight, slant, …) from a font's trait
/// dictionary, or nil when the font exposes none.
private func numericTrait(_ font: CTFont, _ key: CFString) -> Double? {
    guard let traits = CTFontCopyTraits(font) as? [CFString: Any] else { return nil }
    return (traits[key] as? NSNumber)?.doubleValue
}

/// The font's symbolic traits (bold/italic/… bits), or empty when unreadable.
private func symbolicTraits(_ font: CTFont) -> CTFontSymbolicTraits {
    guard let traits = CTFontCopyTraits(font) as? [CFString: Any],
        let raw = traits[kCTFontSymbolicTrait] as? NSNumber
    else { return [] }
    return CTFontSymbolicTraits(rawValue: raw.uint32Value)
}

/// Whether the font resolves to the system's rounded UI design — SF Pro
/// Rounded on the OS (B §3.6). The design is reported under CoreText's
/// private trait key "NSCTFontUIFontDesignTrait" (iOS 13+/macOS 10.15+;
/// value "NSCTFontUIFontDesignRounded" for the rounded design) — there is no
/// public constant for it (verified against the SDK headers), and the key is
/// the same one `UIFontDescriptor`/`NSFontDescriptor` designs write.
private func isSystemRoundedDesign(_ font: CTFont) -> Bool {
    let designKey = "NSCTFontUIFontDesignTrait" as CFString
    guard let traits = CTFontCopyTraits(font) as? [CFString: Any],
        let design = traits[designKey] as? String
    else { return false }
    return design.contains("Rounded")
}

/// The bundled Seurat face resolves under its web names: family contains
/// "Seurat" (FOT-Seurat Pro B), PostScript name "SeuratPro-B"
/// (web: style.css:6-14), and the face is the single 700-weight design the
/// web declares — not italic, weight trait 0.4 (the 700 class of
/// web: style.css:13). See the file doc comment for why the bold bit is
/// expected set, not clear.
@Test func testSeuratFamilyResolves() {
    FontRegistration.registerFonts()
    let font = Typography.seuratCTFont(size: 20)

    let family = CTFontCopyFamilyName(font) as String
    #expect(family.contains("Seurat"), "family \(family) should contain Seurat")
    #expect(CTFontCopyPostScriptName(font) as String == Typography.seuratPostScriptName)
    #expect(Typography.seuratPostScriptName == "SeuratPro-B")

    let symbolic = symbolicTraits(font)
    #expect(!symbolic.contains(.italicTrait), "Seurat is not an italic face")
    #expect(
        abs((numericTrait(font, kCTFontWeightTrait) ?? -1) - 0.4) < 1e-3,
        "the single Seurat weight is the declared 700 class (weight trait 0.4)")
}

/// The ellipsis and the rounded weights resolve to SF Pro Rounded
/// (web: style.css:15-28, 105-122): system rounded design, weights 700
/// (.bold) and 800 (.heavy) landing on different faces with different weight
/// traits, and the ellipsis drawn from the rounded BOLD face.
@Test func testEllipsisUsesRounded() {
    let ellipsis = Typography.ellipsisCTFont(size: 20)
    let bold = Typography.roundedCTFont(size: 20, weight: .bold)
    let heavy = Typography.roundedCTFont(size: 20, weight: .heavy)

    for font in [ellipsis, bold, heavy] {
        let family = CTFontCopyFamilyName(font) as String
        #expect(family.contains("Rounded"), "family \(family) should be the rounded system face")
        #expect(isSystemRoundedDesign(font), "font should carry the rounded UI design trait")
    }

    // Weight 700 (.bold) and 800 (.heavy) are different faces
    // (web: style.css:111, 120) — weight traits 0.4 and 0.56.
    let boldWeight = numericTrait(bold, kCTFontWeightTrait) ?? -1
    let heavyWeight = numericTrait(heavy, kCTFontWeightTrait) ?? -1
    #expect(abs(boldWeight - 0.4) < 1e-3, "rounded .bold should be weight 700 (trait 0.4)")
    #expect(abs(heavyWeight - 0.56) < 1e-3, "rounded .heavy should be weight 800 (trait 0.56)")
    #expect(boldWeight != heavyWeight, "bold and heavy must resolve to different faces")

    // The ellipsis is SF Pro Rounded Bold — the same face as rounded(.bold)
    // (web: style.css:19-28: unicode-range U+2026 from "SF Pro Rounded Bold").
    #expect(
        CTFontCopyPostScriptName(ellipsis) as String == CTFontCopyPostScriptName(bold) as String)
}

/// `registerFonts()` runs the registration once (a static-let, thread-safe
/// under Swift 6 strict concurrency); repeat calls — from the launch hook,
/// from tests, from any thread — must not fail, throw, or crash, and the
/// face must still resolve afterwards.
@Test func testFontRegistrationIsIdempotent() {
    for _ in 0..<3 {
        FontRegistration.registerFonts()
    }
    let font = Typography.seuratCTFont(size: 20)
    #expect((CTFontCopyFamilyName(font) as String).contains("Seurat"))
}
