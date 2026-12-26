import CryptoKit
import Foundation
import Testing

// `@testable` exposes the `Bundle.module` accessor SwiftPM generates inside
// GolfEngine (internal to that target) so the tests can resolve the engine
// bundle from the test bundle — the same mechanism IconResourceTests uses
// for GolfDesign's icons.json.
@testable import GolfEngine

/// M0 spike contract (DESIGN §6.7; the CPython spike plan's Task 1): the
/// engine bundle `GolfBot/tools/ios/bundle_engine.py` stamps from the pinned
/// web source — the offline table's exact import closure plus `RULES.md`,
/// baked into the app instead of fetched (D14, guideline 2.5.2):
///
/// ```json
/// { "version": "<sha256 of the file set>",
///   "files":   { "<module>.py": "<source>", ... },
///   "rules":   "<RULES.md text>" }
/// ```
///
/// These tests pin both sides of that contract: the resource loads, carries
/// the engine's entry module and rules, and its `version` stamp is exactly
/// the sha256 of the concatenated file set (sorted names, NUL-separated) —
/// the stamp the app refuses a stale save with (§6.7: the engine's own
/// SCHEMA/patch check, mirrored by the app with the bundle version). The
/// regeneration gate in CI (`git diff --exit-code` over this file) keeps it
/// honest against the pin.

/// One `engine-bundle.json`: the version stamp, the import-closure sources by
/// module file name, and the rules text `rule_help.py` reads as it loads.
private struct EngineBundle: Decodable {
    let version: String
    let files: [String: String]
    let rules: String
}

/// The modules `offline_bundle.python_modules()` must carry (the closure the
/// web's Pyodide loads — `tests/test_offline_table.py`'s own list, minus the
/// entry): the engine is more than its entry module, and a bundle missing one
/// of these fails at import time on device, not on desktop (spike plan,
/// Review Focus 2).
private let closureModules = [
    "offline_table.py",
    "server.py",
    "game.py",
    "scoring.py",
    "bot.py",
    "practice_save.py",
    "match_settings.py",
    "rule_help.py",
    "patches.py",
    "rule_puzzles.py",
    "avatars.py",
]

/// Loads and decodes `engine-bundle.json` from the module resource bundle;
/// fails the test when the resource is missing or does not decode.
private func loadBundle() throws -> EngineBundle {
    let url = try #require(
        Bundle.module.url(forResource: "engine-bundle", withExtension: "json"),
        """
        engine-bundle.json is missing — run GolfBot's tools/ios/bundle_engine.py \
        against this checkout (DESIGN §6.7, §16.2 step 1).
        """
    )
    let data = try Data(contentsOf: url)
    return try JSONDecoder().decode(EngineBundle.self, from: data)
}

/// The version stamp `bundle_engine.py` computes: the full sha256 of the
/// concatenated file set — every module's name and contents, sorted by name,
/// NUL-separated, `RULES.md` (the rules text) last.
private func stampedVersion(of bundle: EngineBundle) -> String {
    var payload = Data()
    for name in bundle.files.keys.sorted() {
        payload.append(Data(name.utf8))
        payload.append(Data([0]))
        payload.append(Data((bundle.files[name] ?? "").utf8))
        payload.append(Data([0]))
    }
    payload.append(Data("RULES.md".utf8))
    payload.append(Data([0]))
    payload.append(Data(bundle.rules.utf8))
    return SHA256.hash(data: payload).map { String(format: "%02x", $0) }.joined()
}

@Test func testEngineBundleResourceLoads() throws {
    let bundle = try loadBundle()
    #expect(!bundle.files.isEmpty, "the bundle carries the engine's import closure")
    #expect(
        !bundle.rules.isEmpty,
        "the bundle carries RULES.md (rule_help.py reads it as it loads)"
    )
}

@Test func testEngineBundleVersionIsASha256OfTheFileSet() throws {
    let bundle = try loadBundle()
    #expect(
        bundle.version.range(of: "^[0-9a-f]{64}$", options: .regularExpression) != nil,
        "version is the full sha256 hex of the file set"
    )
    #expect(
        bundle.version == stampedVersion(of: bundle),
        "the stamp is the sha256 of the sorted, NUL-separated file set + rules"
    )
}

@Test func testEngineBundleCarriesTheEngineClosure() throws {
    let bundle = try loadBundle()
    for name in closureModules {
        #expect(bundle.files[name] != nil, "\(name) is part of offline_table's import closure")
    }
    let entry = try #require(
        bundle.files["offline_table.py"],
        "offline_table.py is the bundle's entry module"
    )
    #expect(entry.contains("def start("), "the entry module is the real offline_table source")
    #expect(!entry.contains("RULES.md"), "RULES.md is carried under `rules`, not inside files")
}

@Test func testEngineBundleCarriesTheRulesText() throws {
    let bundle = try loadBundle()
    #expect(
        bundle.rules.hasPrefix("# Golf rules"),
        "rules is RULES.md's text, the single source of truth for Golf"
    )
    #expect(bundle.rules.count > 1000, "RULES.md is the full rules document, not a stub")
}
