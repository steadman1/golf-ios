import Foundation
import GolfCore
import GolfTestSupport
import Testing

@Suite struct DestinationTests {
    @Test func choosePhaseSwapsHandAndDiscard() throws {
        let deriver = MoveDeriver(table: try reference("choose"))

        let fromHand = deriver.destinations(from: .card(.hand(player: 0, index: 2)))
        #expect(
            fromHand == [
                Destination(
                    spot: .card(.discard),
                    label: "swap with discard",
                    move: .swap(index: 2)
                ),
            ]
        )

        let fromDiscard = deriver.destinations(from: .card(.discard))
        #expect(fromDiscard.count == 6)
        #expect(fromDiscard.map(\.label) == Array(repeating: "swap", count: 6))
        #expect(fromDiscard.map(\.spot) == (0..<6).map { .card(.hand(player: 0, index: $0)) })
        #expect(fromDiscard.map(\.move) == (0..<6).map { .swap(index: $0) })

        #expect(deriver.destinations(from: .card(.draw)).isEmpty)
        #expect(deriver.destinations(from: .card(.hand(player: 1, index: 2))).isEmpty)
    }

    @Test func theDrawnCardGoesToTheDiscardsOrIntoMyHand() throws {
        let deriver = MoveDeriver(table: try reference("drawn"))
        let found = deriver.destinations(from: .held)
        #expect(found.map(\.label) == ["discard"] + Array(repeating: "swap", count: 6))
        #expect(found.first == Destination(spot: .card(.discard), label: "discard", move: .discard))
        #expect(found.dropFirst().map(\.move) == (0..<6).map { .swap(index: $0) })

        let fromHand = deriver.destinations(from: .card(.hand(player: 0, index: 4)))
        #expect(
            fromHand == [
                Destination(spot: .held, label: "swap with go-fish", move: .swap(index: 4)),
            ]
        )

        #expect(deriver.destinations(from: .card(.discard)).isEmpty)
    }

    @Test func drawnRevealedOnlySwapsTheFlippedCard() throws {
        let deriver = MoveDeriver(table: try reference("narrow"))
        let fromHeld = deriver.destinations(from: .held)
        #expect(
            fromHeld == [
                Destination(spot: .card(.discard), label: "discard", move: .discard),
                Destination(
                    spot: .card(.hand(player: 0, index: 4)),
                    label: "swap",
                    move: .swap(index: 4)
                ),
            ]
        )
        #expect(deriver.destinations(from: .card(.hand(player: 0, index: 1))).isEmpty)
    }

    @Test func bonusSwapTargetsEveryOtherMovableTableRef() throws {
        let table: TableSnapshot = try reference("choose") { doc in
            doc.change("game") { game in
                game["phase"] = "bonus"
                game["held"] = NSNull()
                var refs: [[Any]] = []
                for seat in 0..<2 {
                    for idx in 0..<6 {
                        refs.append([seat, idx])
                    }
                }
                refs.append(["draw", NSNull()])
                refs.append(["discard", NSNull()])
                game["table_refs"] = refs
                game["legal"] = [
                    "flip": [],
                    "swap": [],
                    "draw": false,
                    "discard": false,
                    "end_turn": false,
                    "bonus": true,
                    "guess": false,
                    "trade": [[], []],
                    "pick": [],
                    "arrange": [],
                    "keep_layout": false,
                    "set_rules": false,
                ]
            }
        }
        let deriver = MoveDeriver(table: table)
        let source = CardRef.hand(player: 1, index: 5)
        let found = deriver.destinations(from: .card(source))
        #expect(found.count == 13)
        #expect(found.allSatisfy { $0.label == "bonus swap" })
        #expect(found.allSatisfy { $0.spot != .card(source) })
        #expect(found.first?.move == .exchange(source, .hand(player: 0, index: 0)))
        #expect(deriver.destinations(from: .held).isEmpty)
    }

    @Test func bonusSwapSkipsLockedCards() throws {
        let table: TableSnapshot = try reference("choose") { doc in
            doc.change("game") { game in
                game["phase"] = "bonus"
                if var players = game["players"] as? [[[String: Any]]] {
                    players[0][0]["locked"] = true
                    game["players"] = players
                }
                game["table_refs"] = [[0, 0], [0, 1], [1, 0]]
                game["legal"] = [
                    "flip": [],
                    "swap": [],
                    "draw": false,
                    "discard": false,
                    "end_turn": false,
                    "bonus": true,
                    "guess": false,
                    "trade": [[], []],
                    "pick": [],
                    "arrange": [],
                    "keep_layout": false,
                    "set_rules": false,
                ]
            }
        }
        let deriver = MoveDeriver(table: table)
        #expect(deriver.destinations(from: .card(.hand(player: 0, index: 0))).isEmpty)
        let fromUnlocked = deriver.destinations(from: .card(.hand(player: 0, index: 1)))
        #expect(
            fromUnlocked == [
                Destination(
                    spot: .card(.hand(player: 1, index: 0)),
                    label: "bonus swap",
                    move: .exchange(.hand(player: 0, index: 1), .hand(player: 1, index: 0))
                ),
            ]
        )
    }

    @Test func beggarsTradeAndSocialismUseRightLabels() throws {
        let tradeTable: TableSnapshot = try reference("choose") { doc in
            doc["viewer"] = 1
            doc.change("game") { game in
                game["phase"] = "guess_trade"
                game["decision_player"] = 1
                game["legal"] = [
                    "flip": [],
                    "swap": [],
                    "draw": false,
                    "discard": false,
                    "end_turn": false,
                    "bonus": false,
                    "guess": false,
                    "trade": [[[1, 0], [1, 3]], [[0, 2]]],
                    "pick": [],
                    "arrange": [],
                    "keep_layout": false,
                    "set_rules": false,
                ]
            }
        }
        let tradeDeriver = MoveDeriver(table: tradeTable)
        #expect(
            tradeDeriver.destinations(from: .card(.hand(player: 1, index: 3))) == [
                Destination(
                    spot: .card(.hand(player: 0, index: 2)),
                    label: "trade",
                    move: .exchange(.hand(player: 1, index: 3), .hand(player: 0, index: 2))
                ),
            ]
        )
        #expect(
            tradeDeriver.destinations(from: .card(.hand(player: 0, index: 2))) == [
                Destination(
                    spot: .card(.hand(player: 1, index: 0)),
                    label: "trade",
                    move: .exchange(.hand(player: 0, index: 2), .hand(player: 1, index: 0))
                ),
                Destination(
                    spot: .card(.hand(player: 1, index: 3)),
                    label: "trade",
                    move: .exchange(.hand(player: 0, index: 2), .hand(player: 1, index: 3))
                ),
            ]
        )

        let socialismTable: TableSnapshot = try reference("choose") { doc in
            doc.change("game") { game in
                game["phase"] = "socialism"
                game["legal"] = [
                    "flip": [],
                    "swap": [],
                    "draw": false,
                    "discard": false,
                    "end_turn": false,
                    "bonus": false,
                    "guess": false,
                    "trade": [[[0, 0], [0, 3]], [[1, 1]]],
                    "pick": [],
                    "arrange": [],
                    "keep_layout": false,
                    "set_rules": false,
                ]
            }
        }
        let socialismDeriver = MoveDeriver(table: socialismTable)
        #expect(
            socialismDeriver.destinations(from: .card(.hand(player: 0, index: 3))) == [
                Destination(
                    spot: .card(.hand(player: 1, index: 1)),
                    label: "swap",
                    move: .exchange(.hand(player: 0, index: 3), .hand(player: 1, index: 1))
                ),
            ]
        )
    }

    @Test func gateBlocksDestinationsAndFlip() throws {
        let voidTable: TableSnapshot = try reference("choose") { doc in
            doc["void_offer"] = ["by": 1, "expires_at": 1.5]
        }
        let deriver = MoveDeriver(table: voidTable)
        #expect(deriver.destinations(from: .card(.hand(player: 0, index: 0))).isEmpty)
        #expect(deriver.flip(at: .card(.draw)) == nil)
        #expect(deriver.flip(at: .card(.hand(player: 0, index: 2))) == nil)
    }

    @Test func lockedDiscardAndLockedSlotExcludeSwaps() throws {
        let lockedSlot: TableSnapshot = try reference("choose") { doc in
            doc.change("game") { game in
                game.change("legal") { legal in
                    legal["swap"] = [0, 1, 2, 3, 5]
                }
            }
        }
        let slotDeriver = MoveDeriver(table: lockedSlot)
        #expect(slotDeriver.destinations(from: .card(.hand(player: 0, index: 4))).isEmpty)
        #expect(slotDeriver.destinations(from: .card(.discard)).count == 5)

        let lockedDiscard: TableSnapshot = try reference("choose") { doc in
            doc.change("game") { game in
                game["discard_locked"] = true
                game.change("legal") { legal in
                    legal["swap"] = []
                }
            }
        }
        let discardDeriver = MoveDeriver(table: lockedDiscard)
        #expect(discardDeriver.destinations(from: .card(.hand(player: 0, index: 2))).isEmpty)
        #expect(discardDeriver.destinations(from: .card(.discard)).isEmpty)
    }
}
