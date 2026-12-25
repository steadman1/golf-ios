import Foundation
import GolfCore
import GolfTestSupport
import Testing

@Suite struct ResultWordsTests {
    private func resultTable(
        _ mutate: (inout [String: Any]) -> Void
    ) throws -> TableSnapshot {
        try reference("choose") { doc in
            doc["status"] = "round_over"
            doc["viewer"] = 0
            doc["names"] = ["Alex", "Golfbot"]
            doc["solo"] = true
            doc["best_of"] = NSNull()
            doc["wins"] = [1, 0]
            doc["points"] = [8, 14]
            doc["ready"] = [false, true]
            doc["history"] = [
                ["round": 1, "scores": [8, 14], "winner": 0],
            ]
            mutate(&doc)
        }
    }

    @Test func returnsNilWhilePlaying() throws {
        let playing: TableSnapshot = try reference("choose")
        #expect(ResultWords(table: playing) == nil)
    }

    @Test func playerWinLoseAndDrawSentences() throws {
        let gameWin = try #require(ResultWords(table: try resultTable { _ in }))
        #expect(gameWin.mood == .win)
        #expect(gameWin.title == "You win this game!")
        #expect(gameWin.big == "You Win!")
        #expect(gameWin.small == "Lowest score this game")
        #expect(gameWin.match == "Play until you leave · 1 game played")
        #expect(gameWin.tiles.map(\.id) == [0, 1])
        #expect(gameWin.tiles[0].isWinner && gameWin.tiles[0].isMe)
        #expect(gameWin.tiles[0].points == "8")
        #expect(gameWin.tiles[0].series == "1 win")

        let gameLose = try #require(
            ResultWords(
                table: try resultTable {
                    $0["history"] = [["round": 1, "scores": [18, 4], "winner": 1]]
                }
            )
        )
        #expect(gameLose.mood == .lose)
        #expect(gameLose.title == "Golfbot wins this game")
        #expect(gameLose.big == "You Lose")
        #expect(gameLose.small == "Golfbot wins this game")
        #expect(gameLose.tiles.map(\.id) == [1, 0])

        let gameDraw = try #require(
            ResultWords(
                table: try resultTable {
                    $0["history"] = [["round": 1, "scores": [10, 10], "winner": NSNull()]]
                }
            )
        )
        #expect(gameDraw.mood == .draw)
        #expect(gameDraw.title == "Game drawn")
        #expect(gameDraw.big == "Draw")
        #expect(gameDraw.small == "Nobody takes this game")

        let seriesWin = try #require(
            ResultWords(
                table: try resultTable {
                    $0["status"] = "finished"
                    $0["champion"] = 0
                    $0["best_of"] = 3
                }
            )
        )
        #expect(seriesWin.mood == .win)
        #expect(seriesWin.title == "You win the series!")
        #expect(seriesWin.big == "You Win!")
        #expect(seriesWin.small == "The series is yours")
        #expect(seriesWin.match == "Best of 3 · Match over")

        let seriesDraw = try #require(
            ResultWords(
                table: try resultTable {
                    $0["status"] = "finished"
                    $0["champion"] = NSNull()
                    $0["best_of"] = 2
                    $0["series_mode"] = "points"
                }
            )
        )
        #expect(seriesDraw.mood == .draw)
        #expect(seriesDraw.title == "Series drawn")
        #expect(seriesDraw.big == "Draw")
        #expect(seriesDraw.small == "The series is tied")
        #expect(seriesDraw.match == "Lowest total over 2 games · Match over")

        let spectatorGame = try #require(
            ResultWords(table: try resultTable { $0["spectator"] = true })
        )
        #expect(spectatorGame.mood == .draw)
        #expect(spectatorGame.big == "Game Over")
        #expect(spectatorGame.small == "Alex wins this game")
    }

    @Test func matchProgressLines() throws {
        let bestOf5 = try #require(
            ResultWords(
                table: try resultTable {
                    $0["best_of"] = 5
                    $0["wins"] = [1, 0]
                }
            )
        )
        #expect(bestOf5.match == "Best of 5 · 2–4 games left")

        let single = try #require(
            ResultWords(table: try resultTable { $0["best_of"] = 1 })
        )
        #expect(single.match == "Single game")
        #expect(single.tiles[0].series == nil)

        let points = try #require(
            ResultWords(
                table: try resultTable {
                    $0["best_of"] = 3
                    $0["series_mode"] = "points"
                }
            )
        )
        #expect(points.match == "Lowest total over 3 games · 2 games left")
        #expect(points.tiles[0].series == "8 total")

        let quick = try #require(
            ResultWords(table: try resultTable { $0["quick"] = true })
        )
        #expect(quick.match == "Quick Play · 1 game played")

        let draft = try #require(
            ResultWords(table: try resultTable { $0["rule_draft"] = true })
        )
        #expect(draft.match == "Rule Draft · 1 game played")
    }

    @Test func closedTableShowsServerMessage() throws {
        let closed = try #require(
            ResultWords(
                table: try resultTable {
                    $0["status"] = "closed"
                    $0["series_complete"] = false
                    $0["message"] = "The other player left."
                }
            )
        )
        #expect(closed.title == "Table closed")
        #expect(closed.closedMessage == "The other player left.")

        let closedQuick = try #require(
            ResultWords(
                table: try resultTable {
                    $0["status"] = "closed"
                    $0["quick"] = true
                    $0["series_complete"] = false
                    $0["message"] = "Your opponent left."
                }
            )
        )
        #expect(closedQuick.title == "Lobby closed")
        #expect(closedQuick.closedMessage == "Your opponent left.")
    }

    @Test func mainButtonRows() throws {
        // 1: tournament finished
        let tournament = try #require(
            ResultWords(
                table: try resultTable {
                    $0["status"] = "finished"
                    $0["tournament"] = [
                        "id": "t1",
                        "match": "m1",
                        "slots": [0, 1],
                        "name": "Cup",
                        "label": "Final",
                    ]
                }
            )
        )
        #expect(tournament.main == .none)

        // 2: spectator
        let spectator = try #require(
            ResultWords(table: try resultTable { $0["spectator"] = true })
        )
        #expect(spectator.main == .waiting(label: "Watching…", symbol: "binoculars.fill"))

        // 3 & 4: pass-and-play
        let localBetween = try #require(
            ResultWords(table: try resultTable { $0["local"] = true })
        )
        #expect(
            localBetween.main
                == .play(label: "Next game", symbol: "checkmark.circle.fill", move: .nextRound)
        )
        let localFinished = try #require(
            ResultWords(
                table: try resultTable {
                    $0["local"] = true
                    $0["status"] = "finished"
                }
            )
        )
        #expect(
            localFinished.main
                == .play(label: "Play again", symbol: "arrow.clockwise", move: .rematch)
        )

        // 5: between, ready
        let ready = try #require(
            ResultWords(table: try resultTable { $0["ready"] = [true, false] })
        )
        #expect(ready.main == .waiting(label: "Waiting…", symbol: "hourglass"))

        // 6: between, solo
        let solo = try #require(ResultWords(table: try resultTable { _ in }))
        #expect(
            solo.main == .play(label: "Play Again", symbol: "arrow.clockwise", move: .nextRound)
        )

        // 7 & 8: between, quick
        let quickAccept = try #require(
            ResultWords(
                table: try resultTable {
                    $0["solo"] = false
                    $0["quick"] = true
                    $0["ready"] = [false, true]
                }
            )
        )
        #expect(
            quickAccept.main
                == .play(label: "Accept\nrematch", symbol: "checkmark.circle.fill", move: .nextRound)
        )
        let quickRematch = try #require(
            ResultWords(
                table: try resultTable {
                    $0["solo"] = false
                    $0["quick"] = true
                    $0["ready"] = [false, false]
                }
            )
        )
        #expect(
            quickRematch.main
                == .play(label: "Rematch", symbol: "arrow.clockwise", move: .nextRound)
        )

        // 9: between, normal
        let normalReady = try #require(
            ResultWords(table: try resultTable { $0["solo"] = false })
        )
        #expect(
            normalReady.main
                == .play(label: "Ready", symbol: "checkmark.circle.fill", move: .nextRound)
        )
    }

    @Test func mainButtonRowsFinishedAndRated() throws {
        // 10: left
        let left = try #require(
            ResultWords(
                table: try resultTable {
                    $0["solo"] = false
                    $0["status"] = "closed"
                    $0["series_complete"] = true
                }
            )
        )
        #expect(left.main == .waiting(label: "Rematch", symbol: "arrow.clockwise"))

        // 11 & 12: rated rematch votes
        let ratedWaiting = try #require(
            ResultWords(
                table: try resultTable {
                    $0["solo"] = false
                    $0["status"] = "finished"
                    $0["rated"] = true
                    $0["rematch_votes"] = [0]
                }
            )
        )
        #expect(ratedWaiting.main == .waiting(label: "Waiting…", symbol: "hourglass"))

        let ratedAccept = try #require(
            ResultWords(
                table: try resultTable {
                    $0["solo"] = false
                    $0["status"] = "finished"
                    $0["rated"] = true
                    $0["rematch_votes"] = [1]
                }
            )
        )
        #expect(
            ratedAccept.main
                == .play(label: "Accept\nrematch", symbol: "checkmark.circle.fill", move: .rematch)
        )

        // 13: finished normal / solo
        let finishedSolo = try #require(
            ResultWords(table: try resultTable { $0["status"] = "finished" })
        )
        #expect(
            finishedSolo.main
                == .play(label: "Play again", symbol: "arrow.clockwise", move: .rematch)
        )
    }

    @Test(arguments: CapturedTable.kinds)
    func everyTableBetweenGamesHasResults(kind: String) throws {
        let decoder = JSONDecoder()
        for capture in try CapturedTable.all(kind) {
            let table = try decoder.decode(TableSnapshot.self, from: capture.data)
            if table.status == .roundOver || table.status == .finished || table.status == .closed {
                #expect(ResultWords(table: table) != nil, "\(capture) missing results")
            }
        }
    }
}
