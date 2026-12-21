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

    func testPracticeOpeningsAllowServerFlips() throws {
        for key in ["practice", "soloAgain"] {
            let room = try fixture(key, as: RoomSnapshot.self)
            let legal = try XCTUnwrap(room.game?.legal)
            XCTAssertTrue(legal.setRules)
            XCTAssertEqual(legal.flip, Array(0..<6))
            let options = TurnOptions(room: room)
            for index in legal.flip {
                XCTAssertEqual(options.move(for: .flip(index)),
                               .flip(index: index, version: room.version), key)
            }
            XCTAssertNil(options.move(for: .draw))
        }
    }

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

    func testBothActionOrdersAllowOnlyTheServerSelectedSwapAndDiscard() throws {
        let drawn = try fixture("drawn", as: RoomSnapshot.self)
        XCTAssertEqual(TurnOptions(room: drawn).move(for: .flip(4)), .flip(index: 4, version: 6))
        assertNarrowedDecision(try fixture("narrow", as: RoomSnapshot.self), target: 4)

        // Seat 1 can draw after revealing slot 2. Also script slot 4 to match the captured order.
        for target in [2, 4] {
            var response = try fixtureObject("revealed")
            var game = try XCTUnwrap(response["game"] as? [String: Any])
            var legal = try XCTUnwrap(game["legal"] as? [String: Any])
            if target == 4 {
                legal["swap"] = [4]
                game["legal"] = legal
                response["game"] = game
            }
            let revealed = try decodeFixture(response, as: RoomSnapshot.self)
            XCTAssertEqual(revealed.viewer, 1)
            let options = TurnOptions(room: revealed)
            XCTAssertEqual((0..<6).filter { options.move(for: .swap($0)) != nil }, [target])
            XCTAssertEqual(options.move(for: .draw), .draw(version: 9))

            // Synthetic server response to the draw.
            game["phase"] = "drawn_revealed"
            game["held"] = ["rank": 1, "label": "A", "suit": "C", "points": 1]
            legal["draw"] = false
            legal["end_turn"] = false
            legal["discard"] = true
            legal["swap"] = [target]
            game["legal"] = legal
            response["game"] = game
            response["version"] = 10
            assertNarrowedDecision(try decodeFixture(response, as: RoomSnapshot.self), target: target)
        }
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

    func testMissingViewerBlocksPracticeOpening() throws {
        let room = try mutatedFixture("practice") { $0["viewer"] = nil }
        XCTAssertNil(TurnOptions(room: room).move(for: .flip(0)))
    }

    func testExtraEnabledRuleBlocksPracticeOpening() throws {
        let room = try mutatedFixture("practice") { object in
            var rules = try XCTUnwrap(object["rules"] as? [String: Any])
            rules["future_rule"] = true
            object["rules"] = rules
        }
        XCTAssertNil(TurnOptions(room: room).move(for: .flip(0)))
    }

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
        for decision in ["pick", "arrange", "trade"] {
            for key in ["practice", "narrow"] {
                let room = try mutatedFixture(key) { object in
                    var game = try XCTUnwrap(object["game"] as? [String: Any])
                    var legal = try XCTUnwrap(game["legal"] as? [String: Any])
                    legal[decision] = decision == "trade" ? [[], [1]] : [["forced": true]]
                    game["legal"] = legal
                    object["game"] = game
                }
                let options = TurnOptions(room: room)
                XCTAssertNil(options.move(for: .flip(0)), decision)
                XCTAssertNil(options.move(for: .discard), decision)
                XCTAssertNil(options.move(for: .swap(4)), decision)
            }
        }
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

    private func assertNarrowedDecision(_ room: RoomSnapshot, target: Int) {
        let options = TurnOptions(room: room)
        XCTAssertEqual((0..<6).filter { options.move(for: .swap($0)) != nil }, [target])
        XCTAssertEqual(options.move(for: .swap(target)), .swap(index: target, version: room.version))
        XCTAssertEqual(options.move(for: .discard), .discard(version: room.version))
        XCTAssertNil(options.move(for: .draw))
        XCTAssertNil(options.move(for: .endTurn))
        XCTAssertTrue((0..<6).allSatisfy { options.move(for: .flip($0)) == nil })
    }

    private func mutatedFixture(_ name: String, _ mutate: (inout [String: Any]) throws -> Void) throws -> RoomSnapshot {
        var object = try fixtureObject(name)
        try mutate(&object)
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
