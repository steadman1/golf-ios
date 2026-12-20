import Foundation
import Testing

@testable import PythonSpike

/// The spike's smoke stub (the plan's Task 2: "a stub check ... so everything
/// links cleanly"; Task 3's full transcript lands here): the embedded
/// interpreter initializes lazily on the first call, deals a Solo game, and
/// the answer is the engine's own snapshot JSON — the load pattern
/// tests/test_offline_table.py mirrors, through the app's shim and the
/// PEP 730 XCFramework (§6.7, §17-M0). iOS/simulator only: the target links
/// libPython, so this suite never runs on macOS (§5.1's exception).
///
/// Each test gets its own engine — one interpreter per process, and the
/// engine's table is global (offline_table keeps one room), so a fresh
/// engine per test keeps the starts independent of any earlier state.
@Test func testSpikeStartsASoloGameThroughTheShim() async throws {
    let engine = SpikeEngine()
    let answer = await engine.call(
        .start,
        arguments: #"{"username": "Spence", "avatar": "", "deck": {"5D": "ripped-5d"}}"#
    )
    #expect(answer.initMilliseconds != nil, "the first call pays for the lazy init (§6.7)")
    let snapshot = try tryDecode(answer.json)
    let id = try #require(snapshot["id"] as? String, "the snapshot carries the table's id")
    #expect(id.hasPrefix("offline-"), "the table is an offline table (offline_table.PREFIX)")
    #expect(snapshot["status"] as? String == "playing", "Play solo deals straight into a game")
    #expect(snapshot["offline"] as? Bool == true, "the snapshot says it is offline")
    let names = snapshot["names"] as? [String]
    #expect(names == ["Spence", "Golfbot"], "the player sits across from Golfbot")
}

/// The §6.7 failure policy's witness: a malformed argument comes back as the
/// engine's own error JSON — never a crash (the web's table-error words).
@Test func testMalformedActAnswersWithTheEngineErrorShape() async throws {
    let engine = SpikeEngine()
    _ = await engine.call(.start, arguments: #"{"username": "Spence"}"#)
    let answer = await engine.call(.act, arguments: "{not json")
    let refusal = try tryDecode(answer.json)
    #expect(refusal["error"] is String, "the refusal carries the engine's error words")
    #expect(refusal["status"] as? Int == 422, "refused as the server would (422)")
}

/// Decodes the engine's JSON answer into a dictionary; fails the test with
/// the raw answer beside it when the engine answered something else.
private func tryDecode(_ json: String) throws -> [String: Any] {
    guard
        let object = try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any]
    else {
        Issue.record("the engine's answer is not a JSON object: \(json.prefix(200))")
        throw CocoaError(.coderReadCorrupt)
    }
    return object
}
