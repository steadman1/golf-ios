import Foundation
import GolfCore
import GolfTestSupport
import Testing

@Suite struct TableActionTests {
    @Test func actionLabelsAndSymbolsMatchSpec() {
        #expect(TableAction.flip.label == "Flip")
        #expect(TableAction.flip.symbol == "rectangle.portrait.rotate")
        #expect(TableAction.swap.label == "Swap")
        #expect(TableAction.swap.symbol == "rectangle.2.swap")
        #expect(TableAction.draw.label == "Draw")
        #expect(TableAction.draw.symbol == "figure.fishing")
        #expect(TableAction.discard.label == "Discard")
        #expect(TableAction.discard.symbol == "trash.fill")
        #expect(TableAction.endTurn.label == "End Turn")
        #expect(TableAction.endTurn.symbol == "flag.pattern.checkered")
    }

    @Test func actionsDeriveExpectedMovesFromSelection() throws {
        let choose = MoveDeriver(table: try reference("choose"))
        #expect(choose.move(for: .draw, selection: []) == .draw)
        #expect(choose.move(for: .discard, selection: []) == nil)
        #expect(choose.move(for: .endTurn, selection: []) == nil)
        #expect(choose.move(for: .flip, selection: []) == nil)
        #expect(choose.move(for: .flip, selection: [.card(.draw)]) == .draw)
        #expect(
            choose.move(for: .flip, selection: [.card(.hand(player: 0, index: 2))])
                == .flip(index: 2)
        )
        #expect(choose.move(for: .flip, selection: [.card(.hand(player: 0, index: 0))]) == nil)
        #expect(
            choose.move(for: .swap, selection: [.card(.hand(player: 0, index: 1))])
                == .swap(index: 1)
        )
        #expect(
            choose.move(
                for: .swap,
                selection: [.card(.discard), .card(.hand(player: 0, index: 3))]
            ) == .swap(index: 3)
        )

        let revealed = MoveDeriver(table: try reference("revealed"))
        #expect(revealed.move(for: .endTurn, selection: []) == .endTurn)
        #expect(revealed.pinned == .card(.hand(player: revealed.table.viewer, index: 2)))

        let drawn = MoveDeriver(table: try reference("drawn"))
        #expect(drawn.move(for: .discard, selection: []) == .discard)
        #expect(drawn.move(for: .draw, selection: []) == nil)
    }

    @Test func turnAndChoiceHelpers() throws {
        let choose = MoveDeriver(table: try reference("choose"))
        #expect(choose.isMyTurn)
        #expect(choose.pinned == nil)
        #expect(choose.choice == nil)

        let spectator = MoveDeriver(table: try reference("choose") { $0["spectator"] = true })
        #expect(!spectator.isMyTurn)

        let voided = MoveDeriver(
            table: try reference("choose") { $0["void_offer"] = ["by": 1, "expires_at": 1.0] }
        )
        #expect(!voided.isMyTurn)

        let otherSeat = MoveDeriver(
            table: try reference("choose") { doc in
                doc.change("game") { $0["decision_player"] = 1 }
            }
        )
        #expect(!otherSeat.isMyTurn)

        let guessTable: TableSnapshot = try reference("choose") { doc in
            doc.change("game") { game in
                game["phase"] = "guess"
                game["guess_target"] = 4
                game.change("legal") { $0["guess"] = true }
            }
        }
        #expect(MoveDeriver(table: guessTable).choice == .guess(row: 2, column: 2))

        let arrangeTable: TableSnapshot = try reference("choose") { doc in
            doc.change("game") { game in
                game["phase"] = "arrange"
                game.change("legal") { legal in
                    legal["keep_layout"] = true
                    legal["arrange"] = [[0, 1], [1, 2]]
                }
            }
        }
        #expect(MoveDeriver(table: arrangeTable).choice == .arrange(pairs: [[0, 1], [1, 2]]))
    }

    /// Whatever the server allows, the player can do by tapping.
    @Test(arguments: CapturedTable.kinds)
    func everyLegalMoveCanBeReached(kind: String) throws {
        let decoder = JSONDecoder()
        for capture in try CapturedTable.all(kind) {
            let table = try decoder.decode(TableSnapshot.self, from: capture.data)
            guard table.acceptsMoves, let game = table.game else { continue }
            if let draft = table.draft, !draft.done { continue }

            let reached = gatherReachedMoves(table: table, game: game)
            verifyAllLegalReached(legal: game.legal, reached: reached, capture: capture)
        }
    }

    private func gatherReachedMoves(table: TableSnapshot, game: GameState) -> Set<Move> {
        let deriver = MoveDeriver(table: table)
        var spots: [TableSpot] = [.held, .card(.draw), .card(.discard)]
        for seat in game.players.indices {
            for index in 0..<game.players[seat].count {
                spots.append(.card(.hand(player: seat, index: index)))
            }
        }

        var reached: Set<Move> = []
        for spot in spots {
            if let flip = deriver.flip(at: spot) {
                reached.insert(flip)
            }
            for dest in deriver.destinations(from: spot) {
                reached.insert(dest.move)
            }
        }
        for action in TableAction.allCases {
            if let move = deriver.move(for: action, selection: []) {
                reached.insert(move)
            }
            for spot in spots {
                if let move = deriver.move(for: action, selection: [spot]) {
                    reached.insert(move)
                }
            }
        }
        for ref in game.legal.pick {
            reached.insert(.pick(ref))
        }
        if let choice = deriver.choice {
            switch choice {
            case .guess:
                reached.insert(.guess(rank: 7, save: false))
            case .arrange(let pairs):
                for pair in pairs {
                    reached.insert(.arrange(columns: pair))
                }
                reached.insert(.arrange(columns: nil))
            }
        }
        return reached
    }

    private func verifyAllLegalReached(
        legal: LegalMoves,
        reached: Set<Move>,
        capture: CapturedTable
    ) {
        for index in legal.flip {
            #expect(reached.contains(.flip(index: index)), "\(capture) missing flip \(index)")
        }
        for index in legal.swap {
            #expect(reached.contains(.swap(index: index)), "\(capture) missing swap \(index)")
        }
        if legal.draw {
            #expect(reached.contains(.draw), "\(capture) missing draw")
        }
        if legal.discard {
            #expect(reached.contains(.discard), "\(capture) missing discard")
        }
        if legal.endTurn {
            #expect(reached.contains(.endTurn), "\(capture) missing endTurn")
        }
        verifySpecialLegalReached(legal: legal, reached: reached, capture: capture)
    }

    private func verifySpecialLegalReached(
        legal: LegalMoves,
        reached: Set<Move>,
        capture: CapturedTable
    ) {
        for ref in legal.pick {
            #expect(reached.contains(.pick(ref)), "\(capture) missing pick \(ref)")
        }
        if legal.trade.count == 2 {
            for left in legal.trade[0] {
                for right in legal.trade[1] {
                    #expect(
                        reached.contains(.exchange(left, right)),
                        "\(capture) missing trade \(left)->\(right)"
                    )
                    #expect(
                        reached.contains(.exchange(right, left)),
                        "\(capture) missing trade \(right)->\(left)"
                    )
                }
            }
        }
        for pair in legal.arrange {
            #expect(
                reached.contains(.arrange(columns: pair)),
                "\(capture) missing arrange \(pair)"
            )
        }
        if legal.keepLayout {
            #expect(reached.contains(.arrange(columns: nil)), "\(capture) missing keepLayout")
        }

        let hasAnyLegal =
            !legal.flip.isEmpty || !legal.swap.isEmpty || legal.draw || legal.discard
            || legal.endTurn || legal.bonus || legal.guess || !legal.pick.isEmpty
            || !legal.arrange.isEmpty || legal.keepLayout
            || (legal.trade.count == 2 && !legal.trade[0].isEmpty && !legal.trade[1].isEmpty)
        if hasAnyLegal {
            #expect(!reached.isEmpty, "\(capture) has legal moves but none reached")
        }
    }
}
