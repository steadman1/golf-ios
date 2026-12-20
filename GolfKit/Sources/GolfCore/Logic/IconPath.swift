import CoreGraphics
import Foundation

/// The SVG path parser the sticker icons need (M0 Task 9). SwiftUI's `Path`
/// has no usable SVG-string initializer — the plan verified
/// `Path("M10 10 H 30 V 30 Z")` returns nil — so icons.json's path data is
/// parsed here into a `CGPath` once and cached (DESIGN §8.3).
///
/// `parse` accepts exactly the absolute subset the icons use — M L H V C Z,
/// plus a lowercase z to close — which is the subset `gen_icons.py` validates
/// every path against at sync time (`^[MLHVCZ0-9.,\s-]+$`, GolfBot
/// tools/ios/gen_icons.py:46), and the subset roughen.py's `parse_path`
/// reads (roughen.py:124-171, the Python twin of the icon walk). Anything
/// else returns nil — an unknown command (Q, S, T, A), a relative command, a
/// malformed number count, or an empty path. The web draws unknown-command
/// icons smooth (ui.js:146); iOS logs and draws smooth instead of
/// failing (plan, Task 9), so nil is the "I could not parse this" signal the
/// caller turns into that fallback.
///
/// `parseRelative` reads `RoughEdge.roughPath`'s own output — the
/// `"M x y l dx dy … z"` multi-contour format (ui.js:166-178) — so a roughened
/// icon can be drawn from its roughened string without a second parser. The
/// deltas are added in the string's own order, which is what a browser doing
/// `M x y l dx dy` would compute.
public enum IconPath: Sendable {
    // MARK: - The absolute subset (icons.json's path data)

    /// Parses the absolute SVG path subset the icons use into a `CGPath`.
    ///
    /// - Parameters:
    ///   - pathData: the smooth path data — `M L H V C` with absolute
    ///     coordinates, `Z`/`z` to close a contour. Extra coordinate pairs
    ///     after an `M` implicitly continue as `L` lines (roughen.py:151:
    ///     "more pairs after a move are lines"; icons.json relies on it —
    ///     xmark.circle.fill's cut-out opens `M58.94 90.26 90.29 58.84C…`).
    ///     Commas and whitespace are separators (the subset's `[\s,]`).
    /// - Returns: the parsed path — every contour closed (`Z` closes it where
    ///   written; a contour still open at the next `M` or at the end of the
    ///   data is closed there, matching roughen.py's `parse_path`, which
    ///   appends the open contour at both points, roughen.py:148-170, and
    ///   ui.js, which renders every contour closed) — or nil for anything
    ///   outside the subset: an unknown or relative command, a coordinate
    ///   command before any `M`, a malformed number count, an unrecognized
    ///   character, or empty path data.
    public static func parse(_ pathData: String) -> CGPath? {
        guard let tokens = tokenize(pathData, allowedCommands: absoluteCommands) else {
            return nil
        }
        guard !tokens.isEmpty else { return nil }
        let path = CGMutablePath()
        var parser = AbsolutePathParser(tokens: tokens)
        while parser.tokenIndex < parser.tokens.count {
            let token = parser.tokens[parser.tokenIndex]
            if isCommandToken(token) {
                parser.command = token
                parser.tokenIndex += 1
                if parser.command == "Z" || parser.command == "z" {
                    parser.closeContour(into: path)
                    continue
                }
            }
            if !parser.advanceCommand(into: path) { return nil }
        }
        parser.closeContour(into: path)
        return path
    }

    // MARK: - roughPath's own output format

    /// Parses `RoughEdge.roughPath`'s output — one or more contours of
    /// `"M x y l dx dy … z"` (ui.js:166-178), concatenated with no separator
    /// — into a `CGPath`. The relative deltas are added to the running cursor
    /// in order, so the vertices match the roughened polygon the string
    /// describes (Task 5's `roughContours` renders the same points).
    ///
    /// - Parameters:
    ///   - pathData: the roughened path data, exactly as `roughPath` or the
    ///     `Fixtures/logic/rough-paths.json` fixtures carry it.
    /// - Returns: the parsed path, or nil for anything outside the format:
    ///     empty data, a contour that never closes with `z`, an `M` without
    ///     its coordinate pair, an absolute command other than `M`, a stray
    ///     `z`, or any character that is neither `M`/`l`/`z` nor a number.
    public static func parseRelative(_ pathData: String) -> CGPath? {
        guard let tokens = tokenize(pathData, allowedCommands: relativeCommands) else {
            return nil
        }
        guard !tokens.isEmpty else { return nil }
        let path = CGMutablePath()
        var parser = RelativePathParser(tokens: tokens)
        while parser.tokenIndex < parser.tokens.count {
            guard parser.advanceContour(into: path) else { return nil }
        }
        return parser.sawContour ? path : nil
    }

    // MARK: - The tokenizer

    /// The command letters `parse` accepts (roughen.py's `parse_path`
    /// handles M L H V C Q Z and rejects the relative forms; the icons'
    /// subset adds nothing beyond the uppercase six, and Q is rejected here —
    /// icons.json never carries it, and gen_icons.py's validation excludes
    /// it). // web: gen_icons.py:46 (the validated subset)
    private static let absoluteCommands: Set<Character> = ["M", "L", "H", "V", "C", "Z", "z"]

    /// The command letters `parseRelative` accepts: exactly the three
    /// `roughPath` writes (ui.js:166-178).
    private static let relativeCommands: Set<Character> = ["M", "l", "z"]

    /// Tokenizes path data into single-letter command tokens and number
    /// tokens, or nil when a character is neither a command in
    /// `allowedCommands`, a separator (comma or whitespace), nor the start of
    /// a number. Numbers are scanned by `RoughEdge`'s validated scanner
    /// (ui.js:101's number alternative), the same one `roughPath` tokenizes
    /// with — one scanner for both parsers.
    private static func tokenize(_ pathData: String, allowedCommands: Set<Character>) -> [String]? {
        let characters = Array(pathData)
        var tokens: [String] = []
        var index = 0
        while index < characters.count {
            let character = characters[index]
            if character.isASCIILetter {
                guard allowedCommands.contains(character) else { return nil }
                tokens.append(String(character))
                index += 1
                continue
            }
            if isSeparator(character) {
                index += 1
                continue
            }
            guard let tokenEnd = RoughEdge.numberTokenEnd(characters, from: index) else {
                return nil
            }
            tokens.append(String(characters[index..<tokenEnd]))
            index = tokenEnd
        }
        return tokens
    }

    /// Whether a character separates tokens — a comma or whitespace, the
    /// subset's `[\s,]` (gen_icons.py:46 allows both; icons.json uses spaces).
    private static func isSeparator(_ character: Character) -> Bool {
        ", \t\n\r".contains(character)
    }
}

// MARK: - The relative parse loop's state

/// The `parseRelative` loop's state: the token stream position, the running
/// cursor, and whether at least one contour has been read. Modeled on
/// `RoughEdge`'s `PathParser` (RoughEdgeParsing.swift).
private struct RelativePathParser {
    let tokens: [String]
    var tokenIndex = 0
    var cursor = CGPoint.zero
    var sawContour = false

    /// Reads the next token as a number, or nil when the data runs out or the
    /// token is not a number.
    mutating func nextNumber() -> Double? {
        guard tokenIndex < tokens.count else { return nil }
        defer { tokenIndex += 1 }
        return Double(tokens[tokenIndex])
    }

    /// Parses one `"M x y l dx dy … z"` contour into the path. Returns false
    /// when the data is malformed: no `M` here, an `M` without its pair, no
    /// `l` after the start, a pair that runs out of numbers, or a contour
    /// that never closes with `z`.
    mutating func advanceContour(into path: CGMutablePath) -> Bool {
        guard tokens[tokenIndex] == "M" else { return false }
        tokenIndex += 1
        guard let startX = nextNumber(), let startY = nextNumber() else { return false }
        cursor = CGPoint(x: startX, y: startY)
        path.move(to: cursor)
        guard tokenIndex < tokens.count, tokens[tokenIndex] == "l" else { return false }
        tokenIndex += 1
        while tokenIndex < tokens.count, !isCommandToken(tokens[tokenIndex]) {
            guard let deltaX = nextNumber(), let deltaY = nextNumber() else { return false }
            cursor.x += deltaX
            cursor.y += deltaY
            path.addLine(to: cursor)
        }
        guard tokenIndex < tokens.count, tokens[tokenIndex] == "z" else { return false }
        tokenIndex += 1
        path.closeSubpath()
        sawContour = true
        return true
    }
}

// MARK: - The parse loop's state

/// The absolute parse loop's state: the token stream position, the current
/// command, the cursor, and whether the current contour is positioned and
/// drawing. Modeled on `RoughEdge`'s `PathParser` (RoughEdgeParsing.swift)
/// and roughen.py's `parse_path` loop (roughen.py:128-170).
private struct AbsolutePathParser {
    let tokens: [String]
    var tokenIndex = 0
    var command = ""
    var cursor = CGPoint.zero
    /// Whether the current subpath has drawing elements (an `M` alone opens
    /// a subpath but draws nothing).
    var hasContour = false
    /// Whether an `M` has positioned the cursor within the current contour.
    /// A coordinate command before any `M` — or after a `Z` closed the
    /// contour — has no point to continue from (roughen.py's loop would push
    /// onto its null contour); the icons' data always opens with M and never
    /// draws after a Z, so the port returns nil — the same "draw smooth"
    /// signal as an unknown command.
    var hasPosition = false

    /// Reads the next token as a number, or nil when the data runs out or the
    /// token is not a number.
    mutating func nextNumber() -> Double? {
        guard tokenIndex < tokens.count else { return nil }
        defer { tokenIndex += 1 }
        return Double(tokens[tokenIndex])
    }

    /// Closes the current subpath if it has drawing elements — the `Z`/`z`
    /// case, and the implicit close an `M` or the end of the data performs on
    /// a contour still open (roughen.py:147-148: `if current: contours.append`,
    /// roughen.py:170: the same at the end; ui.js renders every contour
    /// closed). Ends the contour's positioning either way.
    mutating func closeContour(into path: CGMutablePath) {
        if hasContour {
            path.closeSubpath()
        }
        hasContour = false
        hasPosition = false
    }

    /// Dispatches one command's numbers into the path. Returns false when the
    /// data is malformed for the command — a coordinate command with no
    /// positioned contour, a command outside the subset, or a short number
    /// count.
    mutating func advanceCommand(into path: CGMutablePath) -> Bool {
        switch command {
        case "M":
            closeContour(into: path)
            guard let startX = nextNumber(), let startY = nextNumber() else { return false }
            cursor = CGPoint(x: startX, y: startY)
            path.move(to: cursor)
            hasPosition = true
            command = "L"  // roughen.py:151 — more pairs after a move are lines
        case "L", "H", "V", "C":
            guard hasPosition, advanceCoordinate(into: path) else { return false }
        default:
            return false  // an unknown command (Q, S, T, A, m, l, …) or none yet
        }
        return true
    }

    /// L, H, V, C: reads the command's numbers and appends the points they
    /// describe to the path. Returns false when the number count is short —
    /// the positioned-contour check is the caller's.
    mutating func advanceCoordinate(into path: CGMutablePath) -> Bool {
        switch command {
        case "L":
            guard let x = nextNumber(), let y = nextNumber() else { return false }
            cursor = CGPoint(x: x, y: y)
            path.addLine(to: cursor)
        case "H":
            guard let x = nextNumber() else { return false }
            cursor.x = x
            path.addLine(to: cursor)
        case "V":
            guard let y = nextNumber() else { return false }
            cursor.y = y
            path.addLine(to: cursor)
        case "C":
            guard
                let controlOneX = nextNumber(),
                let controlOneY = nextNumber(),
                let controlTwoX = nextNumber(),
                let controlTwoY = nextNumber(),
                let endX = nextNumber(),
                let endY = nextNumber()
            else { return false }
            path.addCurve(
                to: CGPoint(x: endX, y: endY),
                control1: CGPoint(x: controlOneX, y: controlOneY),
                control2: CGPoint(x: controlTwoX, y: controlTwoY)
            )
            cursor = CGPoint(x: endX, y: endY)
        default:
            return false  // unreachable: the caller passes only L H V C
        }
        hasContour = true
        return true
    }
}

extension Character {
    /// An ASCII letter — an SVG command character. The icons' path data is
    /// ASCII (gen_icons.py's validation excludes everything else); a non-ASCII
    /// letter is not a command and is rejected as an unrecognized character.
    fileprivate var isASCIILetter: Bool {
        (self >= "a" && self <= "z") || (self >= "A" && self <= "Z")
    }
}

/// Whether a token is a command letter — a single ASCII letter. Number
/// tokens are never single letters, so this never confuses the two.
private func isCommandToken(_ token: String) -> Bool {
    guard token.count == 1, let letter = token.first else { return false }
    return letter.isASCIILetter
}
