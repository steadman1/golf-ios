import Foundation
import GolfCore
import GolfTestSupport
import Testing

/// Moves come from the server's `legal` and from nothing else.
@Suite struct MoveDeriverTests {
    private static let basics: [Move] =
        (0..<6).map { .flip(index: $0) } + (0..<6).map { .swap(index: $0) }
        + [.draw, .discard, .endTurn]

    private func offered(
        _ name: String, _ change: (inout [String: Any]) -> Void = { _ in }
    ) throws -> Set<Move> {
        let deriver = MoveDeriver(table: try reference(name, changing: change))
        return Set(Self.basics.filter(deriver.allows))
    }

    private let flips = { (indices: [Int]) in Set(indices.map { Move.flip(index: $0) }) }
    private let swaps = { (indices: [Int]) in Set(indices.map { Move.swap(index: $0) }) }

    // MARK: - A turn

    @Test(arguments: ["practice", "soloAgain", "seatOne"])
    func theOpeningOffersEveryFlip(name: String) throws {
        #expect(try offered(name) == flips(Array(0..<6)))
    }

    @Test func eachPhaseOffersWhatTheServerLists() throws {
        #expect(
            try offered("choose") == flips([2, 3, 4, 5]).union(swaps(Array(0..<6))).union([.draw]))
        #expect(
            try offered("drawn")
                == flips([2, 3, 4, 5]).union(swaps(Array(0..<6))).union([.discard]))
        #expect(try offered("revealed") == [.swap(index: 2), .draw, .endTurn])
        #expect(try offered("narrow") == [.swap(index: 4), .discard])
        #expect(try offered("kept") == [])
    }

    @Test func aMoveCarriesTheVersionItWasDecidedOn() throws {
        let table: TableSnapshot = try reference("choose")
        #expect(MoveDeriver(table: table).versioned(.draw) == VersionedMove(.draw, version: 5))
        #expect(MoveDeriver(table: table).versioned(.endTurn) == nil)
    }

    @Test func nothingIsOfferedWhenTheTableTakesNoMoves() throws {
        let stopped: [(inout [String: Any]) -> Void] = [
            { $0["status"] = "closed" },
            { $0["spectator"] = true },
            { $0["viewer"] = 5 },
            { $0["void_offer"] = ["by": 1, "expires_at": 1.5] },
            { table in table.change("game") { $0["phase"] = "quantum" } },
        ]
        for change in stopped { #expect(try offered("choose", change) == []) }
    }

    /// The rules in force change what is legal, and the server has already worked that out.
    @Test func theRulesInForceDoNotMatter() throws {
        let table = try offered("choose") { table in
            table["house_version"] = "99"
            table.change("rules") { $0["a_rule_from_the_future"] = true }
        }
        #expect(try table == offered("choose"))
    }

    // MARK: - Decisions

    @Test func aGuessNeedsARealRank() throws {
        let table = try reference("choose", as: TableSnapshot.self) { table in
            table.change("game") { $0.change("legal") { $0["guess"] = true } }
        }
        let deriver = MoveDeriver(table: table)
        #expect(
            deriver.allows(.guess(rank: 1, save: true))
                && deriver.allows(.guess(rank: 13, save: false)))
        #expect(!deriver.allows(.guess(rank: 0, save: false)))
        #expect(!deriver.allows(.guess(rank: 14, save: false)))
    }

    @Test func aTradeTakesOneCardFromEachList() throws {
        let table = try reference("choose", as: TableSnapshot.self) { table in
            table.change("game") {
                $0.change("legal") { $0["trade"] = [[[0, 1]], [[1, 2], [1, 3]]] }
            }
        }
        let deriver = MoveDeriver(table: table)
        let mine = CardRef.hand(player: 0, index: 1)
        let (one, two) = (CardRef.hand(player: 1, index: 2), CardRef.hand(player: 1, index: 3))
        #expect(deriver.allows(.exchange(mine, one)) && deriver.allows(.exchange(two, mine)))
        #expect(!deriver.allows(.exchange(one, two)))
    }

    @Test func aBonusSwapLeavesLockedAndBurnedPlacesAlone() throws {
        let table = try reference("choose", as: TableSnapshot.self) { table in
            table.change("game") { game in
                var hands = game["players"] as? [[[String: Any]]] ?? []
                hands[0][0]["locked"] = true
                hands[0][1] = ["visible": false, "card": NSNull(), "burned": true]
                game["players"] = hands
                game["discard_locked"] = true
                game["table_refs"] = [
                    [0, 0], [0, 1], [0, 2], [1, 0], ["draw", NSNull()], ["discard", NSNull()],
                ]
                game.change("legal") { $0["bonus"] = true }
            }
        }
        let deriver = MoveDeriver(table: table)
        let free = CardRef.hand(player: 0, index: 2)
        #expect(deriver.allows(.exchange(free, .hand(player: 1, index: 0))))
        #expect(deriver.allows(.exchange(free, .draw)))
        for stuck in [CardRef.hand(player: 0, index: 0), .hand(player: 0, index: 1), .discard] {
            #expect(!deriver.allows(.exchange(free, stuck)))
        }
    }

    // MARK: - Between games

    @Test func theHostStartsABigTableWithThree() throws {
        func canStart(players: Int, viewer: Int) throws -> Bool {
            let table = try reference("waiting", as: TableSnapshot.self) { table in
                table["game_type"] = "many"
                (table["players"], table["viewer"]) = (players, viewer)
            }
            return MoveDeriver(table: table).allows(.start)
        }
        #expect(try canStart(players: 3, viewer: 0))
        #expect(try !canStart(players: 2, viewer: 0))
        #expect(try !canStart(players: 3, viewer: 1))
    }

    @Test func theNextGameWaitsForThisOneToEnd() throws {
        #expect(MoveDeriver(table: try reference("result")).allows(.nextRound))
        #expect(!MoveDeriver(table: try reference("choose")).allows(.nextRound))
    }

    @Test func aRematchNeedsAFinishedSeries() throws {
        func canRematch(_ change: @escaping (inout [String: Any]) -> Void) throws -> Bool {
            MoveDeriver(table: try reference("finished", changing: change)).allows(.rematch)
        }
        #expect(try canRematch { _ in })
        #expect(try !canRematch { $0["quick"] = true })
        #expect(try !canRematch { $0["puzzle"] = ["number": 1] })
        #expect(try canRematch { ($0["status"], $0["viewer"]) = ("round_over", 0) })
        #expect(try !canRematch { ($0["status"], $0["viewer"]) = ("round_over", 1) })
        #expect(try !canRematch { $0["status"] = "playing" })
    }

    @Test func onlyTheDailyPuzzleIsTriedAgain() throws {
        func canRetry(_ puzzle: [String: Any]?) throws -> Bool {
            MoveDeriver(table: try reference("choose") { $0["puzzle"] = puzzle }).allows(.retry)
        }
        #expect(try canRetry(["number": 3]))
        #expect(try !canRetry(["kind": "move"]))
        #expect(try !canRetry(nil))
    }

    // MARK: - On the wire

    /// The server refuses a field it does not know, so each body is checked whole.
    @Test func eachMoveSendsItsOwnFieldsAndNoOthers() throws {
        let bodies: [(Move, String)] = [
            (.flip(index: 2), #"{"action":"flip","index":2,"version":5}"#),
            (.draw, #"{"action":"draw","version":5}"#),
            (.swap(index: 4), #"{"action":"swap","index":4,"version":5}"#),
            (
                .exchange(.hand(player: 0, index: 3), .discard),
                #"{"action":"swap","refs":[[0,3],["discard",null]],"version":5}"#
            ),
            (.discard, #"{"action":"discard","version":5}"#),
            (.endTurn, #"{"action":"end_turn","version":5}"#),
            (.guess(rank: 9, save: false), #"{"action":"guess","rank":9,"version":5}"#),
            (.guess(rank: 9, save: true), #"{"action":"guess","rank":9,"save":true,"version":5}"#),
            (.arrange(columns: [0, 2]), #"{"action":"arrange","columns":[0,2],"version":5}"#),
            (.arrange(columns: nil), #"{"action":"arrange","version":5}"#),
            (.pick(.hand(player: 1, index: 0)), #"{"action":"pick","refs":[[1,0]],"version":5}"#),
            (.draftPick(rule: "v3"), #"{"action":"draft_pick","rule":"v3","version":5}"#),
            (
                .setRule("v3", enabled: false),
                #"{"action":"set_rule","enabled":false,"rule":"v3","version":5}"#
            ),
            (.setRules(["v3": true]), #"{"action":"set_rules","rules":{"v3":true},"version":5}"#),
            (.ready, #"{"action":"ready","version":5}"#),
            (.start, #"{"action":"start","version":5}"#),
            (.nextRound, #"{"action":"next_round","version":5}"#),
            (.rematch, #"{"action":"rematch","version":5}"#),
            (.retry, #"{"action":"retry","version":5}"#),
        ]
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        for (move, body) in bodies {
            let data = try encoder.encode(VersionedMove(move, version: 5))
            #expect(String(decoding: data, as: UTF8.self) == body)
        }
    }
}
