import Foundation
import GolfCore
import GolfTestSupport
import Testing

@Suite struct CardNamesTests {
    @Test func cardNamesExpandFacesAndSuits() {
        #expect(
            CardNames.name(of: Card(rank: 1, label: "A", suit: .spades, points: 1))
                == "Ace of spades"
        )
        #expect(
            CardNames.name(of: Card(rank: 7, label: "7", suit: .hearts, points: 7))
                == "7 of hearts"
        )
        #expect(
            CardNames.name(of: Card(rank: 11, label: "J", suit: .diamonds, points: 10))
                == "Jack of diamonds"
        )
        #expect(
            CardNames.name(of: Card(rank: 12, label: "Q", suit: .clubs, points: 10))
                == "Queen of clubs"
        )
        #expect(
            CardNames.name(of: Card(rank: 13, label: "K", suit: .spades, points: 0))
                == "King of spades"
        )
    }

    @Test func spotLabelsMatchC1Section28() throws {
        let table: TableSnapshot = try reference("choose") { doc in
            doc["viewer"] = 0
            doc["names"] = ["Alex", "Golfbot"]
            doc.change("game") { game in
                game["discard"] = NSNull()
                game["held"] = ["rank": 1, "label": "A", "suit": "S", "points": 1]
                if var players = game["players"] as? [[[String: Any]]] {
                    players[0][0] = ["visible": false]
                    players[0][1] = [
                        "visible": false,
                        "peeked": ["rank": 12, "label": "Q", "suit": "D", "points": 10],
                    ]
                    players[0][2] = ["visible": false, "burned": true]
                    players[1][5] = [
                        "visible": true,
                        "card": ["rank": 7, "label": "7", "suit": "H", "points": 7],
                        "locked": true,
                    ]
                    game["players"] = players
                }
            }
        }

        #expect(CardNames.label(for: .card(.draw), in: table) == "Go-fish pile")
        #expect(CardNames.label(for: .card(.discard), in: table) == "Discard pile, empty")
        #expect(CardNames.label(for: .held, in: table) == "Drawn card, Ace of spades")
        #expect(
            CardNames.label(for: .card(.hand(player: 0, index: 0)), in: table)
                == "Your face-down card, row 1, column 1"
        )
        #expect(
            CardNames.label(for: .card(.hand(player: 0, index: 1)), in: table)
                == "Your face-down card you peeked at, Queen of diamonds, row 1, column 2"
        )
        #expect(
            CardNames.label(for: .card(.hand(player: 0, index: 2)), in: table)
                == "Your empty place (a card was burned), row 1, column 3"
        )
        #expect(
            CardNames.label(for: .card(.hand(player: 1, index: 5)), in: table)
                == "Golfbot's 7 of hearts, row 2, column 3, locked"
        )

        let withDiscard: TableSnapshot = try reference("choose") { doc in
            doc.change("game") { game in
                game["discard"] = ["rank": 13, "label": "K", "suit": "C", "points": 0]
                game["held"] = NSNull()
            }
        }
        #expect(
            CardNames.label(for: .card(.discard), in: withDiscard)
                == "Discard pile, King of clubs"
        )
        #expect(CardNames.label(for: .held, in: withDiscard) == "Drawn card, none")
    }
}
