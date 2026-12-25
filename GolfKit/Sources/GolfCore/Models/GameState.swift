/// The game in play, or just finished, as one viewer sees it (A §4.4).
///
/// The server owns every deal, decision and score. Nothing here is worked out on
/// the device.
public struct GameState: Decodable, Equatable, Sendable {
    public let phase: Phase
    /// Whose turn is in progress.
    public let current: Int
    /// Who has to act now. Not always `current`: a Beggars guess is another seat's.
    public let decisionPlayer: Int
    public let firstPlayer: Int
    public let turnOrder: [Int]
    public let turns: Int
    /// This turn is that player's last.
    public let finalTurn: Bool
    /// Somebody has gone out, and everyone else has one turn left.
    public let ending: Bool
    public let nextUp: Int?
    /// Per seat: turns until its next one. `nil` for the seat playing now, and for
    /// one that will not play again.
    public let upIn: [Int?]

    public let players: [[Slot]]
    public let deckCount: Int
    public let drawCount: Int
    public let discard: Card?
    public let discardLocked: Bool
    /// Whose design the top discard wears.
    public let discardOwner: Int?
    /// The card drawn and not yet placed.
    public let held: Card?

    /// Fog of War, before the hands are turned up: the other hand is hidden, and so
    /// is everything that could give it away.
    public let fog: Bool
    /// Fog of War: the other player is holding a drawn card, which is not shown.
    public let heldHidden: Bool

    /// Per seat, without multipliers or divisions. A seat under the fog has none.
    public let scores: [Int?]
    public let baseScores: [Int?]
    /// Per seat: the number its score tag shows. A seat under the fog has none.
    public let effectTotals: [Int?]
    public let effects: [[String]]
    public let modifierCounts: [Int]
    /// Per seat: the cards each rule in play involves, by rule key.
    public let rulePreviews: [[String: RulePreview]]
    /// Rules that one card would bring into play for the viewer.
    public let nearRules: [String]

    public let legal: LegalMoves
    public let lastMove: String
    public let tableRefs: [CardRef]
    public let ability: Ability?
    public let lastBurn: Burn?
    /// Phase `guess`: the place, in `current`'s hand, of the card being guessed.
    public let guessTarget: Int?
    public let lastGuess: Guess?

    public let botMovesLeft: Int?
    public let puzzleMoves: Int?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case phase, current, turns, ending, players, discard, held, fog, scores, effects, legal
        case ability
        case decisionPlayer = "decision_player"
        case firstPlayer = "first_player"
        case turnOrder = "turn_order"
        case finalTurn = "final_turn"
        case nextUp = "next_up"
        case upIn = "up_in"
        case deckCount = "deck_count"
        case drawCount = "draw_count"
        case discardLocked = "discard_locked"
        case discardOwner = "discard_owner"
        case heldHidden = "held_hidden"
        case baseScores = "base_scores"
        case effectTotals = "effect_totals"
        case modifierCounts = "modifier_counts"
        case rulePreviews = "rule_previews"
        case nearRules = "near_rules"
        case lastMove = "last_move"
        case tableRefs = "table_refs"
        case lastBurn = "last_burn"
        case guessTarget = "guess_target"
        case lastGuess = "last_guess"
        case botMovesLeft = "bot_moves_left"
        case puzzleMoves = "puzzle_moves"
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        // The table cannot be drawn or played without these.
        phase = try values.decode(Phase.self, forKey: .phase)
        current = try values.decode(Int.self, forKey: .current)
        decisionPlayer = try values.decode(Int.self, forKey: .decisionPlayer)
        players = try values.decode([[Slot]].self, forKey: .players)
        legal = try values.decode(LegalMoves.self, forKey: .legal)

        firstPlayer = try values.decode(.firstPlayer, or: 0)
        turnOrder = try values.decode(.turnOrder, or: Array(players.indices))
        turns = try values.decode(.turns, or: 0)
        finalTurn = try values.decode(.finalTurn, or: false)
        ending = try values.decode(.ending, or: false)
        nextUp = try values.decodeIfPresent(Int.self, forKey: .nextUp)
        upIn = try values.decode(.upIn, or: [])
        deckCount = try values.decode(.deckCount, or: 1)
        drawCount = try values.decode(.drawCount, or: 0)
        discard = try values.decodeIfPresent(Card.self, forKey: .discard)
        discardLocked = try values.decode(.discardLocked, or: false)
        discardOwner = try values.decodeIfPresent(Int.self, forKey: .discardOwner)
        held = try values.decodeIfPresent(Card.self, forKey: .held)
        fog = try values.decode(.fog, or: false)
        heldHidden = try values.decode(.heldHidden, or: false)
        scores = try values.decode(.scores, or: [])
        baseScores = try values.decode(.baseScores, or: [])
        effectTotals = try values.decode(.effectTotals, or: [])
        effects = try values.decode(.effects, or: [])
        modifierCounts = try values.decode(.modifierCounts, or: [])
        rulePreviews = try values.decode(.rulePreviews, or: [])
        nearRules = try values.decode(.nearRules, or: [])
        lastMove = try values.decode(.lastMove, or: "")
        tableRefs = try values.decode(.tableRefs, or: [])
        ability = try values.decodeIfPresent(Ability.self, forKey: .ability)
        lastBurn = try values.decodeIfPresent(Burn.self, forKey: .lastBurn)
        guessTarget = try values.decodeIfPresent(Int.self, forKey: .guessTarget)
        lastGuess = try values.decodeIfPresent(Guess.self, forKey: .lastGuess)
        botMovesLeft = try values.decodeIfPresent(Int.self, forKey: .botMovesLeft)
        puzzleMoves = try values.decodeIfPresent(Int.self, forKey: .puzzleMoves)
    }
}

extension GameState {
    /// The place a reference names, or `nil` for a pile or a place that is not there.
    public func slot(at ref: CardRef) -> Slot? {
        guard case .hand(let player, let index) = ref,
            players.indices.contains(player), players[player].indices.contains(index)
        else { return nil }
        return players[player][index]
    }
}

/// What the viewer may do now (A §4.5): the only source of what the app offers.
public struct LegalMoves: Decodable, Equatable, Sendable {
    public let flip: [Int]
    public let swap: [Int]
    public let draw: Bool
    public let discard: Bool
    public let endTurn: Bool
    public let bonus: Bool
    public let guess: Bool
    /// One card is taken from each list: a Beggars trade, or Socialism's swap.
    public let trade: [[CardRef]]
    /// The cards an ability may be used on.
    public let pick: [CardRef]
    /// The pairs of columns that can hold four of a kind.
    public let arrange: [[Int]]
    public let keepLayout: Bool
    public let setRules: Bool

    enum CodingKeys: String, CodingKey {
        case flip, swap, draw, discard, bonus, guess, trade, pick, arrange
        case endTurn = "end_turn"
        case keepLayout = "keep_layout"
        case setRules = "set_rules"
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        flip = try values.decode(.flip, or: [])
        swap = try values.decode(.swap, or: [])
        draw = try values.decode(.draw, or: false)
        discard = try values.decode(.discard, or: false)
        endTurn = try values.decode(.endTurn, or: false)
        bonus = try values.decode(.bonus, or: false)
        guess = try values.decode(.guess, or: false)
        trade = try values.decode(.trade, or: [])
        pick = try values.decode(.pick, or: [])
        arrange = try values.decode(.arrange, or: [])
        keepLayout = try values.decode(.keepLayout, or: false)
        setRules = try values.decode(.setRules, or: false)
    }
}

/// The cards of one hand that a rule in play involves (A §4.7).
public struct RulePreview: Decodable, Equatable, Sendable {
    public let indices: [Int]
    public let note: String?
}

/// An ability in use: Socialism's swap, a peek, a lock or a burn.
public struct Ability: Decodable, Equatable, Sendable {
    /// The phase it is played in, which is also its name.
    public let kind: Phase
    public let player: Int
    /// How many cards are still to be picked.
    public let left: Int
    /// Socialism: the seat swapped with.
    public let target: Int?
}

/// The latest burn. `count` goes up with each, so a new one can be told from an old.
public struct Burn: Decodable, Equatable, Sendable {
    public let ref: CardRef
    public let count: Int
}

/// The latest Beggars guess. `count` goes up with each.
public struct Guess: Decodable, Equatable, Sendable {
    public let player: Int
    public let owner: Int
    public let target: Int
    /// The rank guessed. `nil` for a pass, in Practice games saved before 1.7.0.
    public let rank: Int?
    public let card: Int
    public let correct: Bool
    public let count: Int
}
