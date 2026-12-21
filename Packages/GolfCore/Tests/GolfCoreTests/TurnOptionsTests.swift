import Foundation
import XCTest
import GolfCore

/// B1 · Translate decisions into exact moves.
///
/// The server is the only rules engine: these tests prove ``TurnOptions`` only
/// ever surfaces the targets the server marked legal for the viewer, carries the
/// observed room version into each ``Move``, and refuses to act on rooms whose
/// rules, version or mandatory decisions this build does not support.
final class TurnOptionsTests: XCTestCase {

    // MARK: - Decision matrix

    func testSeatOneOpeningAllowsOnlyLegalFlips() throws {
        let options = TurnOptions(room: try fixture("seatOne", as: RoomSnapshot.self))
        for index in 0..<6 {
            XCTAssertEqual(options.move(for: .flip(index)), .flip(index: index, version: 1))
        }
        XCTAssertNil(options.move(for: .draw))
        XCTAssertNil(options.move(for: .discard))
        XCTAssertNil(options.move(for: .endTurn))
        XCTAssertNil(options.move(for: .swap(0)))
    }

    func testChooseAllowsDrawSwapAndFlipTwoThroughFive() throws {
        let options = TurnOptions(room: try fixture("choose", as: RoomSnapshot.self))
        XCTAssertEqual(options.move(for: .draw), .draw(version: 5))
        for index in 0..<6 {
            XCTAssertEqual(options.move(for: .swap(index)), .swap(index: index, version: 5))
        }
        for index in 2..<6 {
            XCTAssertEqual(options.move(for: .flip(index)), .flip(index: index, version: 5))
        }
        XCTAssertNil(options.move(for: .flip(0)))
        XCTAssertNil(options.move(for: .flip(1)))
        XCTAssertNil(options.move(for: .endTurn))
        XCTAssertNil(options.move(for: .discard))
    }

    func testDrawnAllowsDiscardSwapAndFlipButNotDraw() throws {
        let options = TurnOptions(room: try fixture("drawn", as: RoomSnapshot.self))
        XCTAssertEqual(options.move(for: .discard), .discard(version: 6))
        for index in 0..<6 {
            XCTAssertEqual(options.move(for: .swap(index)), .swap(index: index, version: 6))
        }
        for index in 2..<6 {
            XCTAssertEqual(options.move(for: .flip(index)), .flip(index: index, version: 6))
        }
        XCTAssertNil(options.move(for: .draw))
        XCTAssertNil(options.move(for: .endTurn))
    }

    func testRevealedAllowsEndTurnDrawAndSwapSlotTwo() throws {
        let options = TurnOptions(room: try fixture("revealed", as: RoomSnapshot.self))
        XCTAssertEqual(options.move(for: .endTurn), .endTurn(version: 9))
        XCTAssertEqual(options.move(for: .draw), .draw(version: 9))
        XCTAssertEqual(options.move(for: .swap(2)), .swap(index: 2, version: 9))
        XCTAssertNil(options.move(for: .swap(1)))
        XCTAssertNil(options.move(for: .flip(2)))
        XCTAssertNil(options.move(for: .discard))
    }

    func testNarrowAllowsOnlyDiscardAndSwapSlotFour() throws {
        let options = TurnOptions(room: try fixture("narrow", as: RoomSnapshot.self))
        XCTAssertEqual(options.move(for: .discard), .discard(version: 7))
        XCTAssertEqual(options.move(for: .swap(4)), .swap(index: 4, version: 7))
        XCTAssertNil(options.move(for: .swap(3)))
        XCTAssertNil(options.move(for: .flip(2)))
        XCTAssertNil(options.move(for: .endTurn))
        XCTAssertNil(options.move(for: .draw))
    }

    func testKeptViewerPassedTurnReturnsNoMoves() throws {
        let options = TurnOptions(room: try fixture("kept", as: RoomSnapshot.self))
        let intents: [TurnIntent] = [.flip(0), .flip(4), .draw, .swap(0), .swap(4), .discard, .endTurn]
        for intent in intents {
            XCTAssertNil(options.move(for: intent))
        }
    }

    // MARK: - Brief assertion

    func testFlipAfterDrawingNarrowsTargets() throws {
        let room = try fixture("narrow", as: RoomSnapshot.self)
        let options = TurnOptions(room: room)
        XCTAssertEqual(options.move(for: .swap(4)), .swap(index: 4, version: 7))
        XCTAssertNil(options.move(for: .swap(3)))
        XCTAssertEqual(options.move(for: .discard), .discard(version: 7))
    }

    // MARK: - Variations

    func testOutOfRangeIndicesReturnNoMoves() throws {
        let options = TurnOptions(room: try fixture("choose", as: RoomSnapshot.self))
        XCTAssertNil(options.move(for: .flip(-1)))
        XCTAssertNil(options.move(for: .flip(6)))
        XCTAssertNil(options.move(for: .swap(-1)))
        XCTAssertNil(options.move(for: .swap(6)))
    }

    func testNonmemberViewerReturnsNoMoves() throws {
        let options = TurnOptions(room: try mutatedFixture("narrow") { $0["viewer"] = 5 })
        XCTAssertNil(options.move(for: .discard))
        XCTAssertNil(options.move(for: .swap(4)))
    }

    func testClosedStatusReturnsNoMoves() throws {
        let options = TurnOptions(room: try mutatedFixture("narrow") { $0["status"] = "closed" })
        XCTAssertNil(options.move(for: .discard))
        XCTAssertNil(options.move(for: .swap(4)))
    }

    // MARK: - Narrowed targets across the opening

    func testFlipThenDrawAndDrawThenFlipKeepTheSameNarrowedTargets() throws {
        let afterOpeningFlip = TurnOptions(room: try fixture("choose", as: RoomSnapshot.self))
        let afterDraw = TurnOptions(room: try fixture("drawn", as: RoomSnapshot.self))
        // Reached by flipping or by drawing, the same slots stay swappable.
        let swappableAfterFlip = (0..<6).filter { afterOpeningFlip.move(for: .swap($0)) != nil }
        let swappableAfterDraw = (0..<6).filter { afterDraw.move(for: .swap($0)) != nil }
        XCTAssertEqual(swappableAfterFlip, swappableAfterDraw)
        XCTAssertEqual(swappableAfterFlip, [0, 1, 2, 3, 4, 5])
        // And the same slots stay flippable.
        let flippableAfterFlip = (0..<6).filter { afterOpeningFlip.move(for: .flip($0)) != nil }
        let flippableAfterDraw = (0..<6).filter { afterDraw.move(for: .flip($0)) != nil }
        XCTAssertEqual(flippableAfterFlip, flippableAfterDraw)
        XCTAssertEqual(flippableAfterFlip, [2, 3, 4, 5])
        // The follow-up decision differs: only the pre-draw state may draw.
        XCTAssertEqual(afterOpeningFlip.move(for: .draw), .draw(version: 5))
        XCTAssertNil(afterDraw.move(for: .draw))
        XCTAssertEqual(afterDraw.move(for: .discard), .discard(version: 6))
    }

    // MARK: - Exact request bodies

    func testMoveBodiesAreExactJSONObjectsIgnoringKeyOrder() throws {
        try assertMoveJSON(.flip(index: 2, version: 5), equals: ["action": "flip", "index": 2, "version": 5])
        try assertMoveJSON(.draw(version: 5), equals: ["action": "draw", "version": 5])
        try assertMoveJSON(.swap(index: 4, version: 7), equals: ["action": "swap", "version": 7, "index": 4])
        try assertMoveJSON(.discard(version: 7), equals: ["action": "discard", "version": 7])
        try assertMoveJSON(.endTurn(version: 9), equals: ["action": "end_turn", "version": 9])
    }

    // MARK: - Unsupported rooms produce no moves

    func testUnsupportedRuleSetProducesNoMoves() throws {
        let options = TurnOptions(room: try mutatedFixture("narrow") { object in
            var rules = object["rules"] as! [String: Any]
            rules["royal_pairs"] = false
            object["rules"] = rules
        })
        XCTAssertNil(options.move(for: .discard))
        XCTAssertNil(options.move(for: .swap(4)))
    }

    func testUnsupportedHouseVersionProducesNoMoves() throws {
        let options = TurnOptions(room: try mutatedFixture("narrow") { $0["house_version"] = 13 })
        XCTAssertNil(options.move(for: .discard))
        XCTAssertNil(options.move(for: .swap(4)))
    }

    func testUnknownMandatoryDecisionProducesNoMoves() throws {
        let options = TurnOptions(room: try mutatedFixture("narrow") { object in
            var game = object["game"] as! [String: Any]
            var legal = game["legal"] as! [String: Any]
            legal["pick"] = [["forced": true]]
            game["legal"] = legal
            object["game"] = game
        })
        XCTAssertNil(options.move(for: .discard))
        XCTAssertNil(options.move(for: .swap(4)))
    }

    func testUnsupportedDecisionFlagsProduceNoMoves() throws {
        // The mapper only supports flip, draw, swap, discard and end-turn. Any
        // other decision flag the server sets is an unsupported mechanic and
        // must stop play instead of guessing.
        for flag in ["guess", "bonus", "keep_layout", "set_rules"] {
            let options = TurnOptions(room: try mutatedFixture("narrow") { object in
                var game = object["game"] as! [String: Any]
                var legal = game["legal"] as! [String: Any]
                legal[flag] = true
                game["legal"] = legal
                object["game"] = game
            })
            XCTAssertNil(options.move(for: .discard), "legal.\(flag) must stop play")
            XCTAssertNil(options.move(for: .swap(4)), "legal.\(flag) must stop play")
        }
    }

    func testSetupFlipWithInvalidViewerProducesNoMoves() throws {
        // A snapshot whose viewer is not a seat cannot be acted on, even while
        // the opening flips are still listed.
        let options = TurnOptions(room: try mutatedFixture("seatOne") { $0["viewer"] = 5 })
        XCTAssertNil(options.move(for: .flip(0)))
        XCTAssertNil(options.move(for: .flip(5)))
    }

    func testUnknownPhaseProducesNoMoves() throws {
        // An unknown phase must not offer moves just because legal flags remain
        // populated; the board requires a refresh instead.
        let options = TurnOptions(room: try mutatedFixture("choose") { object in
            var game = object["game"] as! [String: Any]
            game["phase"] = "quantum"
            object["game"] = game
        })
        XCTAssertNil(options.move(for: .draw))
        XCTAssertNil(options.move(for: .flip(2)))
    }

    // MARK: - Helpers

    private func mutatedFixture(_ name: String, _ mutate: (inout [String: Any]) -> Void) throws -> RoomSnapshot {
        var object = try fixtureObject(name)
        mutate(&object)
        return try decodeFixture(object, as: RoomSnapshot.self)
    }

    private func assertMoveJSON(
        _ move: Move,
        equals expected: [String: Any],
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        let data = try JSONEncoder().encode(move)
        let object = try JSONSerialization.jsonObject(with: data)
        let actual = try JSONSerialization.data(withJSONObject: object, options: .sortedKeys)
        let wanted = try JSONSerialization.data(withJSONObject: expected, options: .sortedKeys)
        XCTAssertEqual(actual, wanted, file: file, line: line)
    }
}