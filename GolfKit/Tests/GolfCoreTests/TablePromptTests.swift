import Foundation
import GolfCore
import GolfTestSupport
import Testing

@Suite struct TablePromptTests {
    private struct Row {
        let name: String
        let mutate: (inout [String: Any]) -> Void
        let expectedText: String?
        let expectedSide: TableSide?
    }

    @Test func allTwentyFourRowsOfC1Section81() throws {
        let rows = Self.spectatorAndSetupRows + Self.otherPlayerRows + Self.myTurnRows
        for row in rows {
            let table: TableSnapshot = try reference("choose", changing: row.mutate)
            let prompt = TablePrompt(table: table)
            #expect(prompt?.text == row.expectedText, "row \(row.name)")
            #expect(prompt?.side == row.expectedSide, "row \(row.name)")
        }
    }

    private static var spectatorAndSetupRows: [Row] {
        [
            // 1. closed, spectator
            Row(
                name: "1: closed spectator",
                mutate: {
                    $0["status"] = "closed"
                    $0["spectator"] = true
                },
                expectedText: "Table closed · waiting for their next game…",
                expectedSide: .mine
            ),
            // 2. closed, player
            Row(
                name: "2: closed player",
                mutate: { $0["status"] = "closed" },
                expectedText: "Table closed",
                expectedSide: .mine
            ),
            // 3. status != playing
            Row(
                name: "3: round_over",
                mutate: { $0["status"] = "round_over" },
                expectedText: nil,
                expectedSide: nil
            ),
            // 4. spectator, setup
            Row(
                name: "4: spectator setup",
                mutate: {
                    $0["spectator"] = true
                    $0.change("game") { $0["phase"] = "setup" }
                },
                expectedText: "Opening flips…",
                expectedSide: .theirs
            ),
            // 5a. spectator, watched seat's turn
            Row(
                name: "5a: spectator watched seat",
                mutate: {
                    $0["spectator"] = true
                    $0["viewer"] = 0
                    $0["names"] = ["Alex", "Golfbot"]
                    $0.change("game") {
                        $0["phase"] = "choose"
                        $0["decision_player"] = 0
                        $0["final_turn"] = true
                    }
                },
                expectedText: "Final turn · Alex's turn",
                expectedSide: .mine
            ),
            // 5b. spectator, other seat's turn
            Row(
                name: "5b: spectator other seat",
                mutate: {
                    $0["spectator"] = true
                    $0["viewer"] = 0
                    $0["names"] = ["Alex", "Golfbot"]
                    $0.change("game") {
                        $0["phase"] = "choose"
                        $0["decision_player"] = 1
                    }
                },
                expectedText: "Golfbot's turn",
                expectedSide: .theirs
            ),
            // 6a. setup, two cards left
            Row(
                name: "6a: setup two left",
                mutate: { doc in
                    doc.change("game") { game in
                        game["phase"] = "setup"
                        if var players = game["players"] as? [[[String: Any]]] {
                            for idx in 0..<6 {
                                players[0][idx]["visible"] = false
                            }
                            game["players"] = players
                        }
                        game.change("legal") { $0["flip"] = [0, 1, 2, 3, 4, 5] }
                    }
                },
                expectedText: "Double-tap two cards to flip",
                expectedSide: .mine
            ),
            // 6b. setup, one more card left
            Row(
                name: "6b: setup one left",
                mutate: { doc in
                    doc.change("game") { game in
                        game["phase"] = "setup"
                        if var players = game["players"] as? [[[String: Any]]] {
                            for idx in 0..<6 {
                                players[0][idx]["visible"] = (idx == 0)
                            }
                            game["players"] = players
                        }
                        game.change("legal") { $0["flip"] = [1, 2, 3, 4, 5] }
                    }
                },
                expectedText: "Double-tap one more card to flip",
                expectedSide: .mine
            ),
            // 7. setup, waiting
            Row(
                name: "7: setup waiting",
                mutate: { doc in
                    doc.change("game") { game in
                        game["phase"] = "setup"
                        game.change("legal") { $0["flip"] = [] }
                    }
                },
                expectedText: "Waiting for opening flips…",
                expectedSide: .theirs
            ),
        ]
    }

    private static var otherPlayerRows: [Row] {
        [
            // 8a. guess, someone else guessing your card
            Row(
                name: "8a: guessing your card",
                mutate: { doc in
                    doc["viewer"] = 0
                    doc["names"] = ["Alex", "Golfbot"]
                    doc.change("game") { game in
                        game["phase"] = "guess"
                        game["current"] = 0
                        game["decision_player"] = 1
                    }
                },
                expectedText: "Golfbot is guessing your card…",
                expectedSide: .mine
            ),
            // 8b. guess, someone else guessing third player's card
            Row(
                name: "8b: guessing another's card",
                mutate: { doc in
                    doc["viewer"] = 0
                    doc["names"] = ["Alex", "Golfbot", "Spencer"]
                    doc.change("game") { game in
                        game["phase"] = "guess"
                        game["current"] = 2
                        game["decision_player"] = 1
                    }
                },
                expectedText: "Golfbot is guessing Spencer's card…",
                expectedSide: .theirs
            ),
            // 9. guess_trade, someone else
            Row(
                name: "9: guess_trade other",
                mutate: { doc in
                    doc["viewer"] = 0
                    doc["names"] = ["Alex", "Golfbot"]
                    doc.change("game") { game in
                        game["phase"] = "guess_trade"
                        game["current"] = 0
                        game["decision_player"] = 1
                    }
                },
                expectedText: "Golfbot guessed right! Trading cards…",
                expectedSide: .mine
            ),
            // 10a-d. abilities by someone else
            Row(
                name: "10a: socialism other",
                mutate: { doc in
                    doc["names"] = ["Alex", "Golfbot"]
                    doc.change("game") { game in
                        game["phase"] = "socialism"
                        game["decision_player"] = 1
                        game["ability"] = ["kind": "socialism", "player": 1, "left": 1]
                    }
                },
                expectedText: "Golfbot is swapping a card (Socialism)…",
                expectedSide: .theirs
            ),
            Row(
                name: "10b: peek other",
                mutate: { doc in
                    doc["names"] = ["Alex", "Golfbot"]
                    doc.change("game") { game in
                        game["phase"] = "peek"
                        game["decision_player"] = 1
                        game["ability"] = ["kind": "peek", "player": 1, "left": 1]
                    }
                },
                expectedText: "Golfbot is peeking at a card…",
                expectedSide: .theirs
            ),
            Row(
                name: "10c: lock other",
                mutate: { doc in
                    doc["names"] = ["Alex", "Golfbot"]
                    doc.change("game") { game in
                        game["phase"] = "lock"
                        game["decision_player"] = 1
                        game["ability"] = ["kind": "lock", "player": 1, "left": 1]
                    }
                },
                expectedText: "Golfbot is locking a card…",
                expectedSide: .theirs
            ),
            Row(
                name: "10d: burn other",
                mutate: { doc in
                    doc["names"] = ["Alex", "Golfbot"]
                    doc.change("game") { game in
                        game["phase"] = "burn"
                        game["decision_player"] = 1
                        game["ability"] = ["kind": "burn", "player": 1, "left": 1]
                    }
                },
                expectedText: "Golfbot is burning a card…",
                expectedSide: .theirs
            ),
            // 11. other player's turn
            Row(
                name: "11: other turn",
                mutate: { doc in
                    doc["names"] = ["Alex", "Golfbot"]
                    doc.change("game") { game in
                        game["phase"] = "choose"
                        game["decision_player"] = 1
                    }
                },
                expectedText: "Golfbot's turn",
                expectedSide: .theirs
            ),
        ]
    }

    private static var myTurnRows: [Row] {
        [
            // 12. choose
            Row(
                name: "12: choose",
                mutate: { _ in },
                expectedText: "Your turn",
                expectedSide: .mine
            ),
            // 13. revealed + final_turn
            Row(
                name: "13: revealed final",
                mutate: { doc in
                    doc.change("game") { game in
                        game["phase"] = "revealed"
                        game["final_turn"] = true
                    }
                },
                expectedText: "Final turn · Swap it, draw, or end turn",
                expectedSide: .mine
            ),
            // 14. drawn
            Row(
                name: "14: drawn",
                mutate: { doc in doc.change("game") { $0["phase"] = "drawn" } },
                expectedText: "Place your card or discard it",
                expectedSide: .mine
            ),
            // 15. drawn_revealed
            Row(
                name: "15: drawn_revealed",
                mutate: { doc in doc.change("game") { $0["phase"] = "drawn_revealed" } },
                expectedText: "Swap with the flipped card or discard",
                expectedSide: .mine
            ),
            // 16. bonus
            Row(
                name: "16: bonus",
                mutate: { doc in doc.change("game") { $0["phase"] = "bonus" } },
                expectedText: "Bonus swap! Drag any two cards together",
                expectedSide: .mine
            ),
            // 17. guess
            Row(
                name: "17: guess",
                mutate: { doc in doc.change("game") { $0["phase"] = "guess" } },
                expectedText: "Guess the hidden card",
                expectedSide: .mine
            ),
            // 18. guess_trade
            Row(
                name: "18: guess_trade",
                mutate: { doc in doc.change("game") { $0["phase"] = "guess_trade" } },
                expectedText: "Correct! Trade the highlighted cards",
                expectedSide: .mine
            ),
            // 19. arrange
            Row(
                name: "19: arrange",
                mutate: { doc in doc.change("game") { $0["phase"] = "arrange" } },
                expectedText: "Arrange your four of a kind",
                expectedSide: .mine
            ),
            // 20. socialism
            Row(
                name: "20: socialism",
                mutate: { doc in doc.change("game") { $0["phase"] = "socialism" } },
                expectedText: "Socialism! Swap a card with theirs",
                expectedSide: .mine
            ),
            // 21a. peek (2 left)
            Row(
                name: "21a: peek 2 left",
                mutate: { doc in
                    doc.change("game") { game in
                        game["phase"] = "peek"
                        game["ability"] = ["kind": "peek", "player": 0, "left": 2]
                    }
                },
                expectedText: "Tap a face-down card to peek (2 left)",
                expectedSide: .mine
            ),
            // 21b. peek (1 left)
            Row(
                name: "21b: peek 1 left",
                mutate: { doc in
                    doc.change("game") { game in
                        game["phase"] = "peek"
                        game["ability"] = ["kind": "peek", "player": 0, "left": 1]
                    }
                },
                expectedText: "Tap a face-down card to peek",
                expectedSide: .mine
            ),
            // 22. lock
            Row(
                name: "22: lock",
                mutate: { doc in doc.change("game") { $0["phase"] = "lock" } },
                expectedText: "Tap any card to lock it in place",
                expectedSide: .mine
            ),
            // 23. burn
            Row(
                name: "23: burn",
                mutate: { doc in doc.change("game") { $0["phase"] = "burn" } },
                expectedText: "Tap any card in a hand to burn it",
                expectedSide: .mine
            ),
            // 24. any other phase
            Row(
                name: "24: fallback",
                mutate: { doc in doc.change("game") { $0["phase"] = "over" } },
                expectedText: "Your turn",
                expectedSide: .mine
            ),
        ]
    }

    @Test(arguments: CapturedTable.kinds)
    func everyPlayableTableInPlayHasAPrompt(kind: String) throws {
        let decoder = JSONDecoder()
        for capture in try CapturedTable.all(kind) {
            let table = try decoder.decode(TableSnapshot.self, from: capture.data)
            if table.isPlayable, table.status == .playing, table.game != nil {
                let prompt = TablePrompt(table: table)
                #expect(prompt != nil, "\(capture) missing prompt")
                #expect(prompt?.text.isEmpty == false, "\(capture) empty prompt")
            }
        }
    }
}
