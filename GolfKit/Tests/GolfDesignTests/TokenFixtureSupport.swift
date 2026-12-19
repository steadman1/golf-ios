import Foundation

/// Test-side support for M0 Task 7: locates `Fixtures/logic/tokens.json`
/// (Task 4's capture of every `:root` custom property that applies to each
/// theme) and resolves its raw CSS values — `#hex`, `rgb()`, `var()`
/// aliases and `color-mix(in srgb, …)` — to plain RGBA numbers.
///
/// This resolution is deliberately independent of `GolfDesign`'s
/// `Color.mix`/`Color(srgbHex:)`: the theme tests compare the two
/// implementations against each other, so a bug in either one fails a test
/// instead of cancelling out. GolfCoreTests' `FixtureSupport` is the same
/// locator pattern; test targets do not share code, so it lives here too.

/// One CSS custom property as captured by `capture_tokens.mjs` — the name
/// and its raw declared value, verbatim from style.css (B §2; Task 4).
struct CssTokenCapture: Decodable, Sendable {
    /// The custom property name, including the `--` prefix (e.g. `--bg`).
    let name: String
    /// The declared value exactly as written (may reference other tokens).
    let value: String
}

/// Locates the repository root and loads `Fixtures/logic/tokens.json`.
enum TokenFixtureLocator {
    /// Walks up from a source file's path until it finds the directory that
    /// carries `Fixtures/` or `WEB_COMMIT` — the golf-ios repository root.
    ///
    /// - Parameter filePath: the caller's file path; defaults to the calling
    ///   file's `#filePath`.
    /// - Returns: the repository root directory.
    static func repositoryRoot(filePath: String = #filePath) -> URL {
        var directory = URL(fileURLWithPath: filePath).deletingLastPathComponent()
        while true {
            let fixtures = directory.appendingPathComponent("Fixtures", isDirectory: true)
            let webCommit = directory.appendingPathComponent("WEB_COMMIT", isDirectory: false)
            let fileManager = FileManager.default
            let hasFixtures = fileManager.fileExists(atPath: fixtures.path)
            let hasWebCommit = fileManager.fileExists(atPath: webCommit.path)
            if hasFixtures || hasWebCommit {
                return directory
            }
            let parent = directory.deletingLastPathComponent()
            precondition(
                parent.path != directory.path, "no Fixtures/ or WEB_COMMIT above \(filePath)")
            directory = parent
        }
    }

    /// `Fixtures/logic/tokens.json`: theme id → the ordered `:root` custom
    /// properties that apply to it, in CSS source order. A token a later
    /// block redeclares appears again at its later position; its effective
    /// value is the last entry (the CSS cascade — Task 4's ruling).
    static func loadTokens() throws -> [String: [CssTokenCapture]] {
        let url = repositoryRoot().appendingPathComponent("Fixtures/logic/tokens.json")
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode([String: [CssTokenCapture]].self, from: data)
    }

    /// The effective value of every token in one theme's ordered capture:
    /// the last occurrence of each name wins, exactly as the CSS cascade
    /// resolves a redeclaration (Task 4's ruling; style.css:130, 215).
    static func effectiveValues(_ entries: [CssTokenCapture]) -> [String: String] {
        var values: [String: String] = [:]
        for entry in entries {
            values[entry.name] = entry.value
        }
        return values
    }
}

/// One resolved color: sRGB channel values and alpha in `[0, 1]`, exactly as
/// the test's CSS resolver computes them (no rounding — the comparison
/// tolerance absorbs display rounding).
struct ResolvedRGBA: Equatable, Sendable {
    let red: Double
    let green: Double
    let blue: Double
    let alpha: Double
}

/// Resolves one raw CSS custom-property value to an RGBA color.
///
/// - Parameters:
///   - value: the raw declared value (`#hex`, `rgb(...)`, `var(...)` or
///     `color-mix(in srgb, ...)`).
///   - tokens: the theme's effective token map (name → last declared value).
/// - Returns: the resolved color.
/// - Throws: when the value is not a color expression or references a token
///   that is not in the map (the fixture is newer than the capture, or the
///   test's grammar has drifted from the web's).
enum CSSTokenResolver {
    /// Whether a raw value denotes a color: `#hex`, `rgb()`, `var()` or
    /// `color-mix()`. Everything else in the fixture (`--u`, `--text`,
    /// `--round`, `--spring`, `--glide`, `--home-bar`, `--shadow-alpha`,
    /// `--scrim-blur`) is a non-color token.
    static func isColor(_ value: String) -> Bool {
        value.hasPrefix("#")
            || value.hasPrefix("rgb(")
            || value.hasPrefix("var(")
            || value.hasPrefix("color-mix(")
    }

    /// Resolves `value` against `tokens`, following `var()` aliases (with
    /// their fallbacks) and `color-mix(in srgb, A p%, B)` expressions.
    static func resolve(_ value: String, in tokens: [String: String]) throws -> ResolvedRGBA {
        let trimmed = value.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("#") {
            return try resolveHex(trimmed)
        }
        if trimmed.hasPrefix("rgb(") {
            return try resolveRGB(trimmed)
        }
        if trimmed.hasPrefix("var(") {
            return try resolveVar(trimmed, in: tokens)
        }
        if trimmed.hasPrefix("color-mix(") {
            return try resolveColorMix(trimmed, in: tokens)
        }
        throw FixtureParseError.notAColor(value: value)
    }

    /// Splits on commas that sit at paren depth zero, so `var(--c, var(--fw))`
    /// inside a `color-mix()` argument stays one piece.
    private static func splitTopLevel(_ body: String) -> [String] {
        var pieces: [String] = []
        var current = ""
        var depth = 0
        for character in body {
            switch character {
            case "(":
                depth += 1
                current.append(character)
            case ")":
                depth -= 1
                current.append(character)
            case "," where depth == 0:
                pieces.append(current)
                current = ""
            default:
                current.append(character)
            }
        }
        pieces.append(current)
        return pieces
    }

    /// The contents between the first `(` and the last `)` of a function
    /// call, or nil when the value is not shaped like one.
    private static func callBody(_ value: String) -> String? {
        guard value.hasSuffix(")"), let open = value.firstIndex(of: "(") else { return nil }
        return String(value[value.index(after: open)..<value.index(before: value.endIndex)])
    }

    /// `#rgb`, `#rrggbb` or `#rrggbbaa` — each channel is a hex pair over
    /// 255 (3-digit forms double each digit, `#fff` = `#ffffff`;
    /// style.css:143-182, 292-474).
    private static func resolveHex(_ value: String) throws -> ResolvedRGBA {
        let characters = Array(value.dropFirst())
        guard [3, 6, 8].contains(characters.count), characters.allSatisfy(\.isHexDigit) else {
            throw FixtureParseError.badHex(value: value)
        }
        let digits = characters.count == 3 ? characters.flatMap { [$0, $0] } : characters
        func channel(at start: Int) -> Double {
            let pair = String([digits[start], digits[start + 1]])
            guard let parsed = UInt(pair, radix: 16) else {
                // Unreachable: every character was validated as a hex digit.
                return 0
            }
            return Double(parsed) / 255.0
        }
        let alpha = digits.count == 8 ? channel(at: 6) : 1
        return ResolvedRGBA(
            red: channel(at: 0),
            green: channel(at: 2),
            blue: channel(at: 4),
            alpha: alpha
        )
    }

    /// `rgb(r g b / a)` — space-separated with an optional slash alpha
    /// (style.css:126, 183, 347).
    private static func resolveRGB(_ value: String) throws -> ResolvedRGBA {
        guard let body = callBody(value) else { throw FixtureParseError.badRGB(value: value) }
        let pieces = body.split(whereSeparator: { $0 == " " || $0 == "/" })
        guard pieces.count >= 3 else { throw FixtureParseError.badRGB(value: value) }
        func number(_ index: Int) throws -> Double {
            guard let parsed = Double(pieces[index]) else {
                throw FixtureParseError.badRGB(value: value)
            }
            return parsed
        }
        var alpha = 1.0
        if let slash = body.firstIndex(of: "/") {
            let alphaText = String(body[body.index(after: slash)...]).trimmingCharacters(
                in: .whitespaces)
            guard let parsed = Double(alphaText) else {
                throw FixtureParseError.badRGB(value: value)
            }
            alpha = parsed
        }
        return ResolvedRGBA(
            red: try number(0) / 255.0,
            green: try number(1) / 255.0,
            blue: try number(2) / 255.0,
            alpha: alpha
        )
    }

    /// `var(--name)` or `var(--name, fallback)` — the alias resolves against
    /// the same effective token map (style.css:154, 193-198, 210-219,
    /// 246-279, 1125-1130).
    private static func resolveVar(
        _ value: String, in tokens: [String: String]
    ) throws -> ResolvedRGBA {
        guard let body = callBody(value) else { throw FixtureParseError.badVar(value: value) }
        let pieces = splitTopLevel(body)
        guard let first = pieces.first else { throw FixtureParseError.badVar(value: value) }
        let name = first.trimmingCharacters(in: .whitespaces)
        if let target = tokens[name] {
            return try resolve(target, in: tokens)
        }
        guard pieces.count == 2 else {
            throw FixtureParseError.unknownToken(name: name)
        }
        let fallback = pieces[1].trimmingCharacters(in: .whitespaces)
        guard !fallback.isEmpty else { throw FixtureParseError.badVar(value: value) }
        return try resolve(fallback, in: tokens)
    }

    /// `color-mix(in srgb, A p%, B)` — per-channel sRGB mix with CSS Color 5
    /// premultiplied alpha: `outAlpha = a1·p + a2·(1-p)`; when `outAlpha > 0`
    /// each channel is `(c1·a1·p + c2·a2·(1-p)) / outAlpha` (B §2.5).
    private static func resolveColorMix(
        _ value: String, in tokens: [String: String]
    ) throws -> ResolvedRGBA {
        guard let body = callBody(value) else { throw FixtureParseError.badMix(value: value) }
        let pieces = splitTopLevel(body)
        guard pieces.count == 3, pieces[0].trimmingCharacters(in: .whitespaces) == "in srgb" else {
            throw FixtureParseError.badMix(value: value)
        }
        // The percentage sits at the end of its color argument:
        // "var(--flame) 38%" or "#000". The mix's second color carries no
        // percentage — CSS Color 5 gives it the complement (or half when
        // neither side states one).
        func split(_ piece: String) throws -> (color: String, proportion: Double?) {
            let words = piece.split(whereSeparator: { $0 == " " || $0 == "\t" })
            guard let last = words.last else {
                throw FixtureParseError.badMix(value: value)
            }
            if last.hasSuffix("%") {
                guard let percent = Double(last.dropLast()) else {
                    throw FixtureParseError.badMix(value: value)
                }
                return (words.dropLast().joined(separator: " "), percent / 100.0)
            }
            return (piece.trimmingCharacters(in: .whitespaces), nil)
        }
        let first = try split(pieces[1])
        let second = try split(pieces[2])
        let firstColor = try resolve(first.color, in: tokens)
        let secondColor = try resolve(second.color, in: tokens)
        let proportion: Double
        if let stated = first.proportion {
            proportion = stated
        } else if let other = second.proportion {
            proportion = 1 - other
        } else {
            proportion = 0.5
        }
        let outAlpha = firstColor.alpha * proportion + secondColor.alpha * (1 - proportion)
        guard outAlpha > 0 else {
            return ResolvedRGBA(red: 0, green: 0, blue: 0, alpha: 0)
        }
        func channel(_ ch1: Double, _ al1: Double, _ ch2: Double, _ al2: Double) -> Double {
            (ch1 * al1 * proportion + ch2 * al2 * (1 - proportion)) / outAlpha
        }
        return ResolvedRGBA(
            red: channel(firstColor.red, firstColor.alpha, secondColor.red, secondColor.alpha),
            green: channel(
                firstColor.green, firstColor.alpha, secondColor.green, secondColor.alpha),
            blue: channel(firstColor.blue, firstColor.alpha, secondColor.blue, secondColor.alpha),
            alpha: outAlpha
        )
    }
}

/// Why a fixture value could not be resolved — every case is a test failure
/// with the offending value named.
enum FixtureParseError: Error, CustomStringConvertible {
    case notAColor(value: String)
    case badHex(value: String)
    case badRGB(value: String)
    case badVar(value: String)
    case badMix(value: String)
    case unknownToken(name: String)

    var description: String {
        switch self {
        case .notAColor(let value): "not a CSS color expression: \(value)"
        case .badHex(let value): "malformed #hex value: \(value)"
        case .badRGB(let value): "malformed rgb() value: \(value)"
        case .badVar(let value): "malformed var() value: \(value)"
        case .badMix(let value): "malformed color-mix() value: \(value)"
        case .unknownToken(let name): "var() references token \(name), absent from the fixture"
        }
    }
}
