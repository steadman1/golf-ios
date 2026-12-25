/// The rules in force at a table.
public struct TableRules: Decodable, Equatable, Sendable {
    /// The keys of the rules switched on.
    public let enabled: Set<String>
    /// Rule Draft can hand out half of Royal pairs: then only this rank (`J` or `Q`)
    /// earns its bonus swap.
    public let royalOnly: String?

    public init(enabled: Set<String>, royalOnly: String? = nil) {
        self.enabled = enabled
        self.royalOnly = royalOnly
    }

    /// The server sends a map of switches, with `royal_only`, a word, among them.
    public init(from decoder: any Decoder) throws {
        let rules = try decoder.singleValueContainer().decode([String: JSONValue].self)
        enabled = Set(rules.filter { $0.value == .bool(true) }.keys)
        if case .string(let rank) = rules["royal_only"], !rank.isEmpty {
            royalOnly = rank
        } else {
            royalOnly = nil
        }
    }
}

/// An emote on show (A §4.9). Nothing is sent when one runs out: time it from `remainingMS`.
public struct EmoteEvent: Decodable, Equatable, Sendable {
    public enum Sender: Hashable, Sendable {
        case seat(Int)
        case spectator(Int)
    }

    /// The image's name. An unknown one is dropped by whoever draws it.
    public let id: String
    public let sender: Sender
    /// Goes up with each emote at the table, a repeat of the last one included.
    public let sequence: Int
    public let remainingMS: Int
    /// Spectators only: the seat they watch from, and their name.
    public let seat: Int?
    public let name: String?

    enum CodingKeys: String, CodingKey {
        case id, player, sequence, seat, name
        case remainingMS = "remaining_ms"
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        sequence = try values.decode(Int.self, forKey: .sequence)
        remainingMS = try values.decode(Int.self, forKey: .remainingMS)
        seat = try values.decodeIfPresent(Int.self, forKey: .seat)
        name = try values.decodeIfPresent(String.self, forKey: .name)
        if let seat = try? values.decode(Int.self, forKey: .player) {
            sender = .seat(seat)
            return
        }
        let raw = try values.decode(String.self, forKey: .player)
        guard raw.hasPrefix("spectator:"), let slot = Int(raw.dropFirst("spectator:".count)) else {
            throw DecodingError.dataCorruptedError(
                forKey: .player, in: values, debugDescription: "No such sender: \(raw)")
        }
        sender = .spectator(slot)
    }
}

/// The scores showing after a turn, for the graph.
public struct TimelinePoint: Decodable, Equatable, Sendable {
    public let turn: Int
    public let scores: [Int]
    public let final: Bool
}

/// One finished game of the series (A §4.8): what the table and its results show.
public struct GameResult: Decodable, Equatable, Sendable {
    public let round: Int
    public let scores: [Int]
    /// `nil` when the game was drawn.
    public let winner: Int?
    public let turns: Int
    /// Ranked: each seat's rating change for the game, and for the series it decided.
    public let gameRating: [RatingChange]?
    public let seriesRating: [RatingChange]?
    /// The seat that gave the series up.
    public let seriesForfeit: Int?

    enum CodingKeys: String, CodingKey {
        case round, scores, winner, turns
        case gameRating = "game_rating"
        case seriesRating = "mmr"
        case seriesForfeit = "series_forfeit"
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        round = try values.decode(Int.self, forKey: .round)
        scores = try values.decode([Int].self, forKey: .scores)
        winner = try values.decodeIfPresent(Int.self, forKey: .winner)
        turns = try values.decode(.turns, or: 0)
        gameRating = try values.decodeIfPresent([RatingChange].self, forKey: .gameRating)
        seriesRating = try values.decodeIfPresent([RatingChange].self, forKey: .seriesRating)
        seriesForfeit = try values.decodeIfPresent(Int.self, forKey: .seriesForfeit)
    }
}

public struct RatingChange: Decodable, Equatable, Sendable {
    public let id: String
    public let label: String
    public let before: Int
    public let after: Int
    public let delta: Int
}

/// Games won in a row against Golfbot. A solo table sends the number alone; Practice,
/// which is saved, sends the best run and the draws with it.
public struct SoloStreak: Decodable, Equatable, Sendable {
    public let current: Int
    public let best: Int?
    public let draws: Int?

    enum CodingKeys: String, CodingKey { case current, best, draws }

    public init(from decoder: any Decoder) throws {
        if let count = try? decoder.singleValueContainer().decode(Int.self) {
            (current, best, draws) = (count, nil, nil)
            return
        }
        let values = try decoder.container(keyedBy: CodingKeys.self)
        current = try values.decode(Int.self, forKey: .current)
        best = try values.decodeIfPresent(Int.self, forKey: .best)
        draws = try values.decodeIfPresent(Int.self, forKey: .draws)
    }
}

/// The move clock (A §15). `left` was right when the snapshot was made.
public struct MoveClock: Decodable, Equatable, Sendable {
    public let seats: [Int]
    public let left: Double
    public let paused: Bool
}

/// The last move the server made for somebody out of time. It is news only when
/// `version` is new.
public struct ForcedMove: Decodable, Equatable, Sendable {
    public let seats: [Int]
    public let version: Int
}

public struct VoidOffer: Decodable, Equatable, Sendable {
    public let by: Int
    /// By the server's clock, in seconds since 1970.
    public let expiresAt: Double

    enum CodingKeys: String, CodingKey {
        case by
        case expiresAt = "expires_at"
    }
}

/// Rule Draft's draft for the game in play (A §16.3).
public struct DraftState: Decodable, Equatable, Sendable {
    /// The two rules in front of this viewer, or `nil` when theirs are all picked.
    public let pair: [String]?
    public let step: Int
    public let steps: Int
    /// Per seat: what each has kept so far.
    public let picks: [[String]]
    /// Whether everyone has finished.
    public let done: Bool
}

/// The Tutorial's house-rule lesson in play (A §18).
public struct TutorialLesson: Decodable, Equatable, Sendable {
    public let index: Int
    public let count: Int
    public let rule: String
    public let move: Int?
    public let setup: [Int]
}

/// The tournament match a table is for.
public struct TournamentRef: Decodable, Equatable, Sendable {
    public let id: String
    public let match: String
    public let slots: [Int]
    public let name: String
    public let label: String
}

/// What a staged move would score (A §5.8). Under the fog the other seat has no numbers.
public struct ScorePreview: Decodable, Equatable, Sendable {
    public let version: Int
    public let effectTotals: [Int?]
    public let effects: [[String]]
    public let modifierCounts: [Int]
    public let faceValues: [Int?]

    enum CodingKeys: String, CodingKey {
        case version, effects
        case effectTotals = "effect_totals"
        case modifierCounts = "modifier_counts"
        case faceValues = "face_values"
    }
}
