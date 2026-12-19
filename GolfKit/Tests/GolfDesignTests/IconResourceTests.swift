import Foundation
import Testing

// `@testable` exposes the `Bundle.module` accessor SwiftPM generates inside
// GolfDesign (internal to that target) so the tests can resolve the icon
// resource from the test bundle — the same mechanism every SPM test target
// uses to read a dependency's resources.
@testable import GolfDesign

/// M0 Task 2 contract: the icon resource `GolfBot/tools/ios/gen_icons.py`
/// generates from the web's `web/icons.js` (DESIGN §16.2 step 1; B §9.1):
///
/// ```json
/// { "<name>": { "b": [x, y, w, h], "d": "...", "l": [[isCutOut, "d"], ...] } }
/// ```
///
/// One entry per SF Symbol name — 158 symbols, 66 of them layered (B §9.1).
/// `IconPath`/`StickerIcon` (M0 Tasks 9–10) assume this shape and the path
/// subset `^[MLHVCZ0-9.,\s-]+$` that gen_icons.py validates at sync time;
/// these tests pin both sides of that contract.
///
/// The resource is declared in `GolfKit/Package.swift`
/// (`GolfDesign`, `resources: [.process("Resources")]`).

/// The symbol count B §9.1 pins: 158 (the 145 of 1.4.0, unchanged, plus the
/// 13 marked "(new)" in B §9.4).
private let expectedSymbolCount = 158

/// One `icons.json` entry: `bounds` is always present; exactly one of `path`
/// (single path) or `layers` (ordered layers) carries the artwork (B §9.1).
/// The property names are the Swift-side names; the JSON keys stay the web's
/// `b`, `d`, `l` (B §9.1) via the coding keys.
private struct Icon: Decodable {
    let bounds: [Double]
    let path: String?
    let layers: [Layer]?

    private enum CodingKeys: String, CodingKey {
        case bounds = "b"
        case path = "d"
        case layers = "l"
    }
}

/// One layer of a layered symbol: `[isCutOut, path]` (B §9.1) — `isCutOut`
/// 0 = body (fill color with outline), 1 = cut-out (outline color, no
/// stroke). Decoded from its two-element JSON array form.
private struct Layer: Decodable {
    let isCutOut: Int
    let path: String

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let parts = try container.decode([LayerPart].self)
        guard parts.count == 2 else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "a layer must be [isCutOut, path], got \(parts.count) parts"
            )
        }
        guard case .number(let cutOut) = parts[0], case .string(let path) = parts[1] else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "a layer must be [isCutOut: number, path: string]"
            )
        }
        isCutOut = Int(cutOut)
        self.path = path
    }
}

/// One element of a layer's JSON array — a layer mixes an int and a string,
/// so each element decodes as whichever of the two it is.
private enum LayerPart: Decodable {
    case number(Double)
    case string(String)

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let number = try? container.decode(Double.self) {
            self = .number(number)
        } else if let string = try? container.decode(String.self) {
            self = .string(string)
        } else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "expected a number or a string"
            )
        }
    }
}

/// The character set of the path subset gen_icons.py validates: the commands
/// `M L H V C Z`, digits, `.`, `,`, whitespace, and `-` — mirroring the
/// Python regex `^[MLHVCZ0-9.,\s-]+$` (\s = space, tab, newline, CR, VT, FF).
private let allowedPathCharacters: CharacterSet = {
    var characters = CharacterSet(charactersIn: "MLHVCZ0123456789.,-")
    characters.formUnion(CharacterSet(charactersIn: " \t\n\r\u{000B}\u{000C}"))
    return characters
}()

/// Loads and decodes `icons.json` from the module resource bundle; fails the
/// test when the resource is missing or does not decode.
private func loadIcons() throws -> [String: Icon] {
    let url = try #require(
        Bundle.module.url(forResource: "icons", withExtension: "json"),
        """
        icons.json is missing — run GolfBot's tools/ios/gen_icons.py against \
        this checkout (DESIGN §16.2 step 1).
        """
    )
    let data = try Data(contentsOf: url)
    return try JSONDecoder().decode([String: Icon].self, from: data)
}

/// True when `path` is empty/whitespace-only (ignored by the contract) or
/// every character lies in the path subset.
private func pathIsValid(_ path: String) -> Bool {
    guard !path.trimmingCharacters(in: .whitespaces).isEmpty else { return true }
    return path.unicodeScalars.allSatisfy { allowedPathCharacters.contains($0) }
}

@Test func testIconsResourceExistsAndDecodes() throws {
    let icons = try loadIcons()
    #expect(!icons.isEmpty)
}

@Test func testIconsResourceHasExactly158Symbols() throws {
    let icons = try loadIcons()
    #expect(icons.count == expectedSymbolCount)
}

@Test func testEveryIconSymbolHasBoundsAndValidPaths() throws {
    let icons = try loadIcons()
    for (name, icon) in icons {
        // bounds = glyph bounds [x, y, w, h] at 100 pt (B §9.1) — present, four
        // numbers, positive width and height.
        #expect(icon.bounds.count == 4, "\(name): b must be [x, y, w, h]")
        if icon.bounds.count == 4 {
            #expect(icon.bounds[2] > 0, "\(name): glyph width must be positive")
            #expect(icon.bounds[3] > 0, "\(name): glyph height must be positive")
        }
        // Exactly one of path (single) or layers (ordered) carries the
        // artwork — never both, never neither (B §9.1).
        let hasPath = !(icon.path ?? "").isEmpty
        let hasLayers = !(icon.layers ?? []).isEmpty
        #expect(
            hasPath != hasLayers,
            "\(name): must have either d or l, not both and not neither"
        )
        for path in [icon.path].compactMap({ $0 }) + (icon.layers ?? []).map(\.path) {
            #expect(pathIsValid(path), "\(name): path outside the subset MLHVCZ0-9.,<ws>-")
        }
    }
}
