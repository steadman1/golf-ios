/// What a single tap on a card or pile does (C2 §3.2).
public enum TapOutcome: Equatable, Sendable {
    case nothing
    case nudge
    case select([TableSpot])
    case play(Move)
    case flip(Move)
    case pick(Move)
}

/// Pure decision function for tapping a spot on the table.
public struct TapRules: Sendable {
    private let table: TableSnapshot
    private let deriver: MoveDeriver

    public init(table: TableSnapshot) {
        self.table = table
        self.deriver = MoveDeriver(table: table)
    }

    /// web: `tapSlot`, board.js:4422
    public func tap(
        _ spot: TableSpot,
        selection: [TableSpot],
        isSecond: Bool,
        isBusy: Bool
    ) -> TapOutcome {
        guard table.acceptsMoves, let game = table.game, game.phase != .over else {
            return .nothing
        }
        if let draft = table.draft, !draft.done {
            return .nothing
        }

        if isSecond, let flipMove = deriver.flip(at: spot) {
            return .flip(flipMove)
        }

        guard deriver.isMyTurn else {
            return .nudge
        }

        if !game.legal.pick.isEmpty {
            if case .card(let ref) = spot, game.legal.pick.contains(ref), !isBusy {
                return .pick(.pick(ref))
            }
            return .nudge
        }

        if let pinned = deriver.pinned {
            if spot != pinned,
                !isBusy,
                let dest = deriver.destinations(from: pinned).first(where: { $0.spot == spot })
            {
                return .play(dest.move)
            }
            return .select([pinned])
        }

        if selection.count == 1,
            selection[0] != spot,
            !isBusy,
            let dest = deriver.destinations(from: selection[0]).first(where: { $0.spot == spot })
        {
            return .play(dest.move)
        }

        return .select(selection.contains(spot) ? [] : [spot])
    }
}

/// Remembers the last tap. Two on one card within 400 ms are a double tap.
public struct TapMemory: Sendable {
    private struct Last {
        let spot: TableSpot
        let time: Duration
    }

    private var last: Last?

    public init() {}

    public mutating func isSecond(_ spot: TableSpot, at time: Duration) -> Bool {
        if let previous = last,
            previous.spot == spot,
            time >= previous.time,
            time - previous.time <= .milliseconds(400)
        {
            last = nil
            return true
        }
        last = Last(spot: spot, time: time)
        return false
    }

    public mutating func forget() {
        last = nil
    }
}
