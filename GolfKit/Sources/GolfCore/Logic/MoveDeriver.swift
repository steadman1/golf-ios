/// Says which moves the server will take from this viewer, and stamps them with
/// the version they were decided on.
///
/// The rules of golf are the server's alone. Every answer here is read off the
/// snapshot's `legal`, or, for what is done between games, off the table's status.
/// So a rule or a mode added on the server needs nothing new here.
public struct MoveDeriver: Equatable, Sendable {
    public let table: TableSnapshot

    public init(table: TableSnapshot) {
        self.table = table
    }

    /// The move, ready to send, or `nil` when it cannot be made now.
    public func versioned(_ move: Move) -> VersionedMove? {
        allows(move) ? VersionedMove(move, version: table.version) : nil
    }

    public func allows(_ move: Move) -> Bool {
        guard !table.spectator, table.voidOffer == nil else { return false }
        switch move {
        case .ready, .start, .nextRound, .rematch, .retry:
            return allowsBetweenGames(move)
        default:
            guard table.acceptsMoves, let game = table.game else { return false }
            return allows(move, in: game)
        }
    }

    private func allows(_ move: Move, in game: GameState) -> Bool {
        let legal = game.legal
        if let draft = table.draft, !draft.done {
            // `legal.flip` already lists every card, but the draft comes first (A §16.3).
            guard case .draftPick(let rule) = move else { return false }
            return draft.pair?.contains(rule) ?? false
        }
        switch move {
        case .flip(let index): return legal.flip.contains(index)
        case .swap(let index): return legal.swap.contains(index)
        case .draw: return legal.draw
        case .discard: return legal.discard
        case .endTurn: return legal.endTurn
        case .guess(let rank, _): return legal.guess && (1...13).contains(rank)
        case .pick(let ref): return legal.pick.contains(ref)
        case .arrange(let columns?): return legal.arrange.contains(columns.sorted())
        case .arrange(nil): return legal.keepLayout
        case .exchange(let one, let other): return allowsExchange(one, other, in: game)
        case .setRule, .setRules: return legal.setRules
        case .draftPick, .ready, .start, .nextRound, .rematch, .retry: return false
        }
    }

    private func allowsExchange(_ one: CardRef, _ other: CardRef, in game: GameState) -> Bool {
        if game.legal.bonus {
            // The list of refs has the locked and burned places in it too (A §4.4).
            return one != other
                && [one, other].allSatisfy {
                    game.tableRefs.contains($0) && isMovable($0, in: game)
                }
        }
        guard game.legal.trade.count == 2 else { return false }
        let (mine, theirs) = (game.legal.trade[0], game.legal.trade[1])
        return mine.contains(one) && theirs.contains(other)
            || mine.contains(other) && theirs.contains(one)
    }

    /// A place under the fog never says it is locked or empty, so it stays selectable
    /// and the server has the last word.
    private func isMovable(_ ref: CardRef, in game: GameState) -> Bool {
        if ref == .discard { return !game.discardLocked }
        guard let slot = game.slot(at: ref) else { return ref == .draw }
        return !slot.locked && !slot.burned
    }

    /// The moves that belong to the table and not to a game (A §5.6).
    private func allowsBetweenGames(_ move: Move) -> Bool {
        let info = table.info
        let isHost = table.viewer == 0
        switch move {
        case .ready:
            return table.status == .waiting && table.viewer == 1
        case .start:
            guard table.status == .waiting, isHost else { return false }
            return info.gameType == .many
                ? info.players >= 3 : info.players == 2 && table.ready.allSatisfy { $0 }
        case .nextRound:
            return table.status == .roundOver
        case .rematch:
            if info.quick || info.tournament != nil || info.tutorial || table.puzzle != nil {
                return false
            }
            return table.status == .finished
                || table.status == .roundOver && isHost && !info.rated
        case .retry:
            // Only a Rule Puzzle's block says what kind it is (A §17.1).
            guard case .object(let puzzle) = table.puzzle else { return false }
            return puzzle["kind"] == nil
        default:
            return false
        }
    }
}

extension Move {
    /// Whether to send the move again when the server says the table has changed.
    /// Turning a card over is nobody else's business, so when several players do it at
    /// once only the version is out of date. Any other choice may look different now,
    /// and goes back to the player. web: `sendFlip`, board.js:3890-3895
    public var survivesTableChange: Bool {
        switch self {
        case .flip, .draw: true
        default: false
        }
    }
}
