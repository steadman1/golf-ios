/// One table action (A §5.6): what `POST /api/lobbies/{id}/action` takes, less
/// the table version it was decided on.
///
/// The server refuses unknown fields, so only an action's own are encoded.
public enum Move: Hashable, Sendable {
    case flip(index: Int)
    case draw
    /// Take the held card, or the top discard, into a place of your own.
    case swap(index: Int)
    /// Exchange two cards: a bonus swap, a Beggars trade or Socialism's swap.
    case exchange(CardRef, CardRef)
    case discard
    case endTurn
    /// Name the hidden card's rank. `save` keeps the guess for the rest of the game.
    case guess(rank: Int, save: Bool)
    /// Move four of a kind into two columns, or keep the layout with `nil`.
    case arrange(columns: [Int]?)
    /// Use an ability (a peek, a lock or a burn) on a card.
    case pick(CardRef)
    /// Rule Draft: keep one of the two rules offered.
    case draftPick(rule: String)
    case setRule(String, enabled: Bool)
    case setRules([String: Bool])
    case ready
    case start
    case nextRound
    case rematch
    /// Play today's Daily Puzzle again.
    case retry
}

/// A ``Move`` with the version of the snapshot it was decided on. The server
/// answers 409, and does nothing, when the table has moved on since.
public struct VersionedMove: Hashable, Sendable, Encodable {
    public let move: Move
    public let version: Int

    public init(_ move: Move, version: Int) {
        self.move = move
        self.version = version
    }

    enum CodingKeys: String, CodingKey {
        case action, version, index, refs, rank, save, columns, rule, enabled, rules
    }

    public func encode(to encoder: any Encoder) throws {
        var body = encoder.container(keyedBy: CodingKeys.self)
        try body.encode(move.action, forKey: .action)
        try body.encode(version, forKey: .version)
        switch move {
        case .flip(let index), .swap(let index):
            try body.encode(index, forKey: .index)
        case .exchange(let one, let other):
            try body.encode([one, other], forKey: .refs)
        case .pick(let ref):
            try body.encode([ref], forKey: .refs)
        case .guess(let rank, let save):
            try body.encode(rank, forKey: .rank)
            if save { try body.encode(true, forKey: .save) }
        case .arrange(let columns):
            try body.encodeIfPresent(columns, forKey: .columns)
        case .draftPick(let rule):
            try body.encode(rule, forKey: .rule)
        case .setRule(let rule, let enabled):
            try body.encode(rule, forKey: .rule)
            try body.encode(enabled, forKey: .enabled)
        case .setRules(let rules):
            try body.encode(rules, forKey: .rules)
        case .draw, .discard, .endTurn, .ready, .start, .nextRound, .rematch, .retry:
            break
        }
    }
}

extension Move {
    /// The action's name on the wire.
    public var action: String {
        switch self {
        case .flip: "flip"
        case .draw: "draw"
        case .swap, .exchange: "swap"
        case .discard: "discard"
        case .endTurn: "end_turn"
        case .guess: "guess"
        case .arrange: "arrange"
        case .pick: "pick"
        case .draftPick: "draft_pick"
        case .setRule: "set_rule"
        case .setRules: "set_rules"
        case .ready: "ready"
        case .start: "start"
        case .nextRound: "next_round"
        case .rematch: "rematch"
        case .retry: "retry"
        }
    }
}
