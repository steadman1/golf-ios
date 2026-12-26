/// One destination reachable by tapping or dragging from a card on the table.
public struct Destination: Equatable, Sendable {
    public let spot: TableSpot
    public let label: String
    public let move: Move

    public init(spot: TableSpot, label: String, move: Move) {
        self.spot = spot
        self.label = label
        self.move = move
    }
}

/// A choice made in a dialog instead of on the cards.
public enum TableChoice: Equatable, Sendable {
    case guess(row: Int, column: Int)
    case arrange(pairs: [[Int]])
}

extension MoveDeriver {
    /// web: `movesFrom`, board.js:3731
    public func destinations(from spot: TableSpot) -> [Destination] {
        guard table.acceptsMoves, let game = table.game else { return [] }
        if let draft = table.draft, !draft.done {
            return []
        }

        let legal = game.legal
        if legal.bonus {
            guard case .card(let source) = spot, game.tableRefs.contains(source) else {
                return []
            }
            return game.tableRefs.compactMap { ref in
                guard ref != source else { return nil }
                let move = Move.exchange(source, ref)
                guard allows(move) else { return nil }
                return Destination(spot: .card(ref), label: "bonus swap", move: move)
            }
        }

        if legal.trade.count == 2, !legal.trade[0].isEmpty {
            guard case .card(let source) = spot else { return [] }
            let label = game.phase == .socialism ? "swap" : "trade"
            let pairs = [(legal.trade[0], legal.trade[1]), (legal.trade[1], legal.trade[0])]
            for (from, to) in pairs where from.contains(source) {
                return to.compactMap { ref in
                    let move = Move.exchange(source, ref)
                    guard allows(move) else { return nil }
                    return Destination(spot: .card(ref), label: label, move: move)
                }
            }
            return []
        }

        var result: [Destination] = []
        let viewer = table.viewer

        if case .card(.hand(let player, let index)) = spot,
            player == viewer,
            legal.swap.contains(index)
        {
            let move = Move.swap(index: index)
            if allows(move) {
                if game.held != nil {
                    result.append(
                        Destination(spot: .held, label: "swap with go-fish", move: move)
                    )
                } else {
                    result.append(
                        Destination(
                            spot: .card(.discard),
                            label: "swap with discard",
                            move: move
                        )
                    )
                }
            }
        }

        if spot == .held, game.held != nil {
            if legal.discard, allows(.discard) {
                result.append(
                    Destination(spot: .card(.discard), label: "discard", move: .discard)
                )
            }
            for index in legal.swap {
                let move = Move.swap(index: index)
                if allows(move) {
                    result.append(
                        Destination(
                            spot: .card(.hand(player: viewer, index: index)),
                            label: "swap",
                            move: move
                        )
                    )
                }
            }
        }

        if spot == .card(.discard), game.held == nil {
            for index in legal.swap {
                let move = Move.swap(index: index)
                if allows(move) {
                    result.append(
                        Destination(
                            spot: .card(.hand(player: viewer, index: index)),
                            label: "swap",
                            move: move
                        )
                    )
                }
            }
        }

        return result
    }

    /// web: `canFlip` and `flipMove`: turning a card over, or drawing.
    public func flip(at spot: TableSpot) -> Move? {
        guard table.acceptsMoves else { return nil }
        switch spot {
        case .card(.draw):
            return allows(.draw) ? .draw : nil
        case .card(.hand(let player, let index)) where player == table.viewer:
            let move = Move.flip(index: index)
            return allows(move) ? move : nil
        default:
            return nil
        }
    }

    /// web: `actionAllowed` and `barAction`, board.js:2103, 4159
    public func move(for action: TableAction, selection: [TableSpot]) -> Move? {
        guard table.acceptsMoves else { return nil }
        switch action {
        case .flip:
            guard selection.count == 1 else { return nil }
            return flip(at: selection[0])
        case .draw:
            return allows(.draw) ? .draw : nil
        case .discard:
            return allows(.discard) ? .discard : nil
        case .endTurn:
            return allows(.endTurn) ? .endTurn : nil
        case .swap:
            if selection.count == 2 {
                return destinations(from: selection[0]).first { $0.spot == selection[1] }?.move
            }
            guard selection.count == 1,
                case .card(.hand(let player, let index)) = selection[0],
                player == table.viewer
            else { return nil }
            let move = Move.swap(index: index)
            return allows(move) ? move : nil
        }
    }

    /// The dialog choice the server is waiting on, if any.
    public var choice: TableChoice? {
        guard table.acceptsMoves, let game = table.game else { return nil }
        if game.legal.guess, let target = game.guessTarget {
            return .guess(row: target / 3 + 1, column: target % 3 + 1)
        }
        if game.legal.keepLayout {
            return .arrange(pairs: game.legal.arrange)
        }
        return nil
    }

    /// web: `myTurn`, board.js:1636
    public var isMyTurn: Bool {
        guard table.acceptsMoves, let game = table.game, game.phase != .over else {
            return false
        }
        if game.phase == .setup {
            return !game.legal.flip.isEmpty
        }
        return game.decisionPlayer == table.viewer
    }

    /// The card just turned over, the only one that can still move.
    /// web: `pinnedCard`, board.js:3858
    public var pinned: TableSpot? {
        guard isMyTurn,
            let game = table.game,
            game.phase == .revealed || game.phase == .drawnRevealed,
            game.legal.swap.count == 1
        else { return nil }
        return .card(.hand(player: table.viewer, index: game.legal.swap[0]))
    }
}
