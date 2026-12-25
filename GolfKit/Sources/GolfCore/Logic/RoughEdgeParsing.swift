import Foundation

#if canImport(CoreGraphics)
    import CoreGraphics
#endif

/// `roughPath`'s parse half (ui.js:103-147): the token stream into dense
/// contours — cubics flattened at 24 pieces, contours kept at more than one
/// point — and the command dispatch that feeds them. Split out of
/// `RoughEdge.swift` so each file stays within the lint budgets; the web
/// keeps it all inside one `roughPath`.
extension RoughEdge {
    /// Parses the token stream into dense contours, or nil when the path
    /// carries a command this does not know (ui.js:146: drawn smooth).
    ///
    /// A coordinate command before any `M` would throw in the web (ui.js:130
    /// pushes onto a null `dense`); icons.js data always opens with M, so the
    /// port draws such a path smooth instead — the same fallback as an
    /// unknown command.
    static func parseContours(_ tokens: [String]) -> [[CGPoint]]? {
        var parser = PathParser(tokens: tokens)
        while parser.tokenIndex < parser.tokens.count {
            let token = parser.tokens[parser.tokenIndex]
            if isCommandLetter(token) {
                parser.command = token
                parser.tokenIndex += 1
                if "Zz".contains(parser.command) {
                    parser.closeContour()
                    continue
                }
            }
            switch parser.command {
            case "M":
                parser.closeContour()
                parser.cursor.x = parser.nextNumber()
                parser.cursor.y = parser.nextNumber()
                parser.denseContour = [parser.cursor]
                parser.command = "L"  // web: ui.js:126 — M is followed by implicit L
            case "L", "H", "V", "C":
                guard appendCoordinatePoints(parser.command, parser: &parser) else { return nil }
            default:
                return nil  // web: ui.js:146 — an unknown command: drawn smooth
            }
        }
        parser.closeContour()
        return parser.contours
    }

    /// L, H, V and C: reads the command's numbers and appends the points they
    /// describe to the contour being built (ui.js:127-145). Returns false
    /// when there is no contour to append to (see `parseContours`).
    private static func appendCoordinatePoints(
        _ command: String, parser: inout PathParser
    ) -> Bool {
        guard var dense = parser.denseContour else { return false }
        switch command {
        case "L":
            parser.cursor.x = parser.nextNumber()
            parser.cursor.y = parser.nextNumber()
            dense.append(parser.cursor)
        case "H":
            parser.cursor.x = parser.nextNumber()
            dense.append(parser.cursor)
        case "V":
            parser.cursor.y = parser.nextNumber()
            dense.append(parser.cursor)
        case "C":
            let controlOne = CGPoint(x: parser.nextNumber(), y: parser.nextNumber())
            let controlTwo = CGPoint(x: parser.nextNumber(), y: parser.nextNumber())
            let endPoint = CGPoint(x: parser.nextNumber(), y: parser.nextNumber())
            dense.append(
                contentsOf: cubicPoints(
                    from: parser.cursor,
                    controlOne: controlOne,
                    controlTwo: controlTwo,
                    to: endPoint
                )
            )
            parser.cursor = endPoint
        default:
            return true  // unreachable: command is one of L H V C here
        }
        parser.denseContour = dense
        return true
    }

    /// A cubic as 24 straight pieces (ui.js:139-143: `k` from 1 to 24,
    /// `t = k / 24`, `u = 1 − t`). The expression order matches the web's
    /// term for term — floating-point association is part of the parity.
    private static func cubicPoints(
        from startPoint: CGPoint,
        controlOne: CGPoint,
        controlTwo: CGPoint,
        to endPoint: CGPoint
    ) -> [CGPoint] {
        (1...24).map { subdivision in
            let parameter = Double(subdivision) / 24.0
            let complement = 1.0 - parameter
            let horizontal =
                complement * complement * complement * startPoint.x
                + 3.0 * complement * complement * parameter * controlOne.x
                + 3.0 * complement * parameter * parameter * controlTwo.x
                + parameter * parameter * parameter * endPoint.x
            let vertical =
                complement * complement * complement * startPoint.y
                + 3.0 * complement * complement * parameter * controlOne.y
                + 3.0 * complement * parameter * parameter * controlTwo.y
                + parameter * parameter * parameter * endPoint.y
            return CGPoint(x: horizontal, y: vertical)
        }
    }
}

/// The parse loop's state (ui.js:103-112): the token stream position, the
/// current command, the cursor, the contour being built, and the finished
/// contours.
private struct PathParser {
    let tokens: [String]
    var tokenIndex = 0
    var command = ""
    var cursor = CGPoint.zero
    var denseContour: [CGPoint]?
    var contours: [[CGPoint]] = []

    /// `parseFloat(tokens[i++])` — ui.js:108. An out-of-range read is
    /// `parseFloat(undefined)` = NaN; validated icon paths never reach it.
    /// The token regex only captures numeric tokens, and `Double(String)`
    /// parses every form it can produce (".5", "12.", "1e5", "1.5E3" —
    /// verified against `parseFloat`); anything else reads as NaN.
    mutating func nextNumber() -> Double {
        guard tokenIndex < tokens.count else {
            tokenIndex += 1
            return .nan
        }
        defer { tokenIndex += 1 }
        return Double(tokens[tokenIndex]) ?? .nan
    }

    /// ui.js:109-112: contours of more than one point are kept.
    mutating func closeContour() {
        if let dense = denseContour, dense.count > 1 {
            contours.append(dense)
        }
        denseContour = nil
    }
}
