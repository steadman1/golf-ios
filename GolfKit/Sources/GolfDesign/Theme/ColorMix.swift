import SwiftUI

// M0 Task 7 — the color construction and `color-mix` machinery the themes
// transcribe the web's tokens with (B §2; DESIGN §8.2). These are the only
// color literals in the codebase apart from the theme tables themselves:
// §8.2 keeps every color literal inside `GolfDesign`'s `Theme`, and
// SwiftLint's `no_color_literal_outside_golf_design` rule enforces it.

extension Color {
    // MARK: - Constructing the web's colors

    /// The color a CSS `#hex` literal names — the web's own notation
    /// (style.css:143-182, 292-474), kept verbatim in the theme tables so
    /// every value stays greppable against style.css (DESIGN §14.10–11).
    ///
    /// Accepts `#rgb` (each digit doubled: `#fff` = `#ffffff`), `#rrggbb`
    /// and `#rrggbbaa`, all in sRGB — the space CSS colors live in and
    /// `color-mix(in srgb, …)` interpolates in (B §2.5).
    ///
    /// - Parameter srgbHex: the literal, `#` included.
    public init(srgbHex: String) {
        let characters = Array(srgbHex.dropFirst())
        precondition(
            srgbHex.hasPrefix("#") && [3, 6, 8].contains(characters.count)
                && characters.allSatisfy(\.isHexDigit),
            "srgbHex must be #rgb, #rrggbb or #rrggbbaa, got \"\(srgbHex)\""
        )
        let digits = characters.count == 3 ? characters.flatMap { [$0, $0] } : characters
        func channel(at start: Int) -> Double {
            // Unreachable failure mode: every character passed the
            // hex-digit check above, so the pair always parses.
            guard let parsed = UInt(String([digits[start], digits[start + 1]]), radix: 16) else {
                return 0
            }
            return Double(parsed) / 255.0
        }
        self.init(
            red: channel(at: 0),
            green: channel(at: 2),
            blue: channel(at: 4),
            opacity: digits.count == 8 ? channel(at: 6) : 1
        )
    }

    /// The color of 8-bit sRGB channels — the `rgb(r g b / a)` notation the
    /// web writes its shadows and scrims in (style.css:126, 183, 347).
    ///
    /// - Parameters:
    ///   - srgbRed: the red channel, 0…255.
    ///   - green: the green channel, 0…255.
    ///   - blue: the blue channel, 0…255.
    ///   - alpha: the alpha, 0…1 (default 1 — fully opaque).
    public init(srgbRed: Int, green: Int, blue: Int, alpha: Double = 1) {
        precondition((0...255).contains(srgbRed), "srgbRed must be 0...255, got \(srgbRed)")
        precondition((0...255).contains(green), "green must be 0...255, got \(green)")
        precondition((0...255).contains(blue), "blue must be 0...255, got \(blue)")
        precondition((0...1).contains(alpha), "alpha must be 0...1, got \(alpha)")
        self.init(
            red: Double(srgbRed) / 255.0,
            green: Double(green) / 255.0,
            blue: Double(blue) / 255.0,
            opacity: alpha
        )
    }

    // MARK: - color-mix(in srgb, …)

    /// CSS `color-mix(in srgb, first p%, second (100-p)%)`, ported per CSS
    /// Color 5: per-channel interpolation in sRGB with premultiplied alpha —
    /// `outAlpha = a1·p + a2·(1-p)`, and while `outAlpha > 0` each channel
    /// is `(c1·a1·p + c2·a2·(1-p)) / outAlpha` (B §2.5).
    ///
    /// Mixing into `transparent` therefore keeps the color's channels and
    /// scales only its alpha: `color-mix(in srgb, var(--p1) 14%, transparent)`
    /// is `--p1` at 14% alpha — the drop-target wash (style.css:3348;
    /// B §2.5). `p == 0` gives `second`, `p == 1` gives `first`.
    ///
    /// The channels are read from `Color.resolve(in:)`'s sRGB components
    /// (`.red`/`.green`/`.blue`, *not* the `.linear*` ones) — the space CSS
    /// `in srgb` works in.
    ///
    /// - Parameters:
    ///   - first: the color at `proportion` weight.
    ///   - second: the color at the remaining weight.
    ///   - proportion: the first color's share, 0…1.
    /// - Returns: the mixed color, ready to paint.
    public static func mix(_ first: Color, _ second: Color, _ proportion: Double) -> Color {
        precondition((0...1).contains(proportion), "proportion must be 0...1, got \(proportion)")
        let environment = EnvironmentValues()
        // `Color.Resolved`'s channels are Float sRGB components; the mix
        // arithmetic runs in Double so the 8-bit result is exact.
        let firstResolved = first.resolve(in: environment)
        let secondResolved = second.resolve(in: environment)
        let firstRed = Double(firstResolved.red)
        let firstGreen = Double(firstResolved.green)
        let firstBlue = Double(firstResolved.blue)
        let firstAlpha = Double(firstResolved.opacity)
        let secondRed = Double(secondResolved.red)
        let secondGreen = Double(secondResolved.green)
        let secondBlue = Double(secondResolved.blue)
        let secondAlpha = Double(secondResolved.opacity)
        let outAlpha = firstAlpha * proportion + secondAlpha * (1 - proportion)
        guard outAlpha > 0 else {
            return Color(srgbRed: 0, green: 0, blue: 0, alpha: 0)
        }
        let red =
            (firstRed * firstAlpha * proportion + secondRed * secondAlpha * (1 - proportion))
            / outAlpha
        let green =
            (firstGreen * firstAlpha * proportion + secondGreen * secondAlpha * (1 - proportion))
            / outAlpha
        let blue =
            (firstBlue * firstAlpha * proportion + secondBlue * secondAlpha * (1 - proportion))
            / outAlpha
        return Color(
            srgbRed: Int((red * 255).rounded()),
            green: Int((green * 255).rounded()),
            blue: Int((blue * 255).rounded()),
            alpha: outAlpha
        )
    }
}
