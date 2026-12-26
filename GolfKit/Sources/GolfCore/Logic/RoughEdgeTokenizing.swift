import Foundation

/// `roughPath`'s tokenizer (ui.js:101) and number formatting (ui.js:149,
/// 174). Split out of `RoughEdge.swift` so each file stays within the lint
/// budgets; the web keeps it all inside `roughPath`.
extension RoughEdge {
    /// The web's token regex, ui.js:101:
    /// `[MLHVCZ]|-?(?:\d+\.?\d*|\.\d+)(?:e-?\d+)?` with the `i` flag —
    /// command letters (case-insensitive) or numbers (optional sign, optional
    /// fraction, optional exponent, `e`/`E` both accepted). Scanned by hand
    /// so the port stays free of `NSRegularExpression`'s non-Sendable
    /// surface; the scan reproduces the regex's leftmost-match semantics.
    static func tokenizePath(_ pathData: String) -> [String] {
        let characters = Array(pathData)
        var tokens: [String] = []
        var index = 0
        while index < characters.count {
            let character = characters[index]
            if commandLetters.contains(character) {
                tokens.append(String(character))
                index += 1
                continue
            }
            guard let tokenEnd = numberTokenEnd(characters, from: index) else {
                index += 1  // no match here — the regex advances one code unit
                continue
            }
            tokens.append(String(characters[index..<tokenEnd]))
            index = tokenEnd
        }
        return tokens
    }

    /// The end index of a number token starting at `start` — the second
    /// alternative of the web's regex, `-?(?:\d+\.?\d*|\.\d+)(?:e-?\d+)?`
    /// (ui.js:101) — or nil when no number matches there. Internal (not
    /// private) so `IconPath`'s tokenizer (M0 Task 9) scans numbers with this
    /// one validated scanner instead of a second copy.
    static func numberTokenEnd(_ characters: [Character], from start: Int) -> Int? {
        guard let baseEnd = scanNumberBaseEnd(characters, from: start) else { return nil }
        return scanExponentEnd(characters, from: baseEnd)
    }

    /// `-?(?:\d+\.?\d*|\.\d+)` — ui.js:101: the end index of the number's
    /// base (sign, digits, optional fraction), or nil when no base matches
    /// at `start`.
    private static func scanNumberBaseEnd(
        _ characters: [Character], from start: Int
    ) -> Int? {
        var cursor = start
        if characters[cursor] == "-" {
            cursor += 1
        }
        guard cursor < characters.count else { return nil }
        if characters[cursor].isASCIIDigit {
            while cursor < characters.count, characters[cursor].isASCIIDigit {
                cursor += 1
            }
            if cursor < characters.count, characters[cursor] == "." {
                cursor += 1
                while cursor < characters.count, characters[cursor].isASCIIDigit {
                    cursor += 1
                }
            }
            return cursor
        }
        // `\.\d+` — at least one digit must follow the dot.
        guard characters[cursor] == "." else { return nil }
        let afterDot = cursor + 1
        guard afterDot < characters.count, characters[afterDot].isASCIIDigit else {
            return nil
        }
        cursor = afterDot
        while cursor < characters.count, characters[cursor].isASCIIDigit {
            cursor += 1
        }
        return cursor
    }

    /// `(?:e-?\d+)?` — ui.js:101: the end index once an exponent is
    /// consumed, or `start` unchanged when there is none. `e` matches `E`
    /// under the regex's `i` flag, and only a minus (never a plus) may
    /// follow it; the exponent needs at least one digit to count.
    private static func scanExponentEnd(_ characters: [Character], from start: Int) -> Int {
        guard start < characters.count else { return start }
        guard characters[start] == "e" || characters[start] == "E" else { return start }
        var cursor = start + 1
        if cursor < characters.count, characters[cursor] == "-" {
            cursor += 1
        }
        let digitsStart = cursor
        while cursor < characters.count, characters[cursor].isASCIIDigit {
            cursor += 1
        }
        return cursor > digitsStart ? cursor : start
    }

    /// The command letters the tokenizer recognizes — the regex's first
    /// alternative, `[MLHVCZ]` under the `i` flag (ui.js:101).
    static let commandLetters: Set<Character> = [
        "M", "L", "H", "V", "C", "Z", "m", "l", "h", "v", "c", "z",
    ]

    /// Whether a token is a command letter — the regex's first alternative,
    /// `[MLHVCZ]` under the `i` flag (ui.js:101). Only these letters reach
    /// the command switch; every other token is a number.
    static func isCommandLetter(_ token: String) -> Bool {
        guard token.count == 1, let letter = token.first else { return false }
        return commandLetters.contains(letter)
    }

    /// `r(v)` — ui.js:149: `Math.round(v * 10) / 10`. JS rounds halves
    /// toward +∞ (`Math.round(2.5) === 3`, `Math.round(-2.5) === -2`), so
    /// this is `floor(v * 10 + 0.5) / 10` — not Swift's `.rounded()`, which
    /// goes away from zero. `-0.0` normalizes to `0.0`: JS's `String(-0)` is
    /// `"0"`, and a `-0` coordinate must print as `"0"` too.
    static func roundToTenths(_ value: Double) -> Double {
        let rounded = floor(value * 10.0 + 0.5) / 10.0
        return rounded == 0 ? 0 : rounded
    }

    /// A tenth-rounded value as JS `String(n)` prints it: whole numbers
    /// without a decimal point ("136", "0", "-59"), fractional ones with
    /// exactly one ("76.8", "-0.3") — ui.js:174 interpolates these. Working
    /// in integer tenths keeps the float string surprises out:
    /// `floor(v * 10 + 0.5)` recovers the exact tenths integer from the
    /// (already rounded) double. Non-finite values print as JS does ("NaN",
    /// "Infinity") rather than trapping the integer conversion; valid path
    /// data never produces them.
    static func formatTenths(_ value: Double) -> String {
        guard value.isFinite else {
            if value.isNaN { return "NaN" }
            return value > 0 ? "Infinity" : "-Infinity"
        }
        let tenths = Int64(floor(value * 10.0 + 0.5))
        if tenths % 10 == 0 {
            return String(tenths / 10)
        }
        let sign = tenths < 0 ? "-" : ""
        let magnitude = abs(tenths)
        return "\(sign)\(magnitude / 10).\(magnitude % 10)"
    }
}

extension Character {
    /// An ASCII digit — the `\d` of the web's token regex (ui.js:101). The
    /// icons' path data is ASCII; a non-ASCII digit is not a `\d` match.
    fileprivate var isASCIIDigit: Bool {
        self >= "0" && self <= "9"
    }
}
