import Foundation

/// Permissive JSON payload for structured fields whose concrete shape the app
/// does not consume yet (e.g. `legal.trade`, `game.table_refs`). Decoding never
/// fails on these values; later tasks add typed views on top.
public enum JSONValue: Decodable, Equatable, Sendable {
    case null
    case bool(Bool)
    case int(Int)
    case double(Double)
    case string(String)
    case array([JSONValue])
    case object([String: JSONValue])

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if try container.decodeNil() {
            self = .null
            return
        }
        if let value = try? container.decode(Bool.self) {
            self = .bool(value)
            return
        }
        if let value = try? container.decode(Int.self) {
            self = .int(value)
            return
        }
        if let value = try? container.decode(Double.self) {
            self = .double(value)
            return
        }
        if let value = try? container.decode(String.self) {
            self = .string(value)
            return
        }
        if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
            return
        }
        if let value = try? container.decode([String: JSONValue].self) {
            self = .object(value)
            return
        }
        throw DecodingError.dataCorruptedError(
            in: container,
            debugDescription: "Unsupported JSON value"
        )
    }
}

/// A card as presented to the viewer. `label` is the server-provided display
/// form; hidden slots carry no card at all and the app must never infer one.
public struct Card: Decodable, Equatable, Sendable {
    public let rank: Int
    public let label: String
    public let suit: String
    public let points: Int

    public init(rank: Int, label: String, suit: String, points: Int) {
        self.rank = rank
        self.label = label
        self.suit = suit
        self.points = points
    }
}

/// One card position. A hidden slot has `card == nil`.
public struct Slot: Decodable, Equatable, Sendable {
    public let visible: Bool
    public let card: Card?

    public init(visible: Bool, card: Card?) {
        self.visible = visible
        self.card = card
    }
}

/// Server-provided legal moves for the viewer. Only these targets may be
/// offered; the client never computes legality locally.
public struct LegalMoves: Decodable, Equatable, Sendable {
    public let flip: [Int]
    public let swap: [Int]
    public let draw: Bool
    public let discard: Bool
    public let endTurn: Bool
    public let bonus: Bool
    public let guess: Bool
    public let trade: [[JSONValue]]
    public let pick: [JSONValue]
    public let arrange: [JSONValue]
    public let keepLayout: Bool
    public let setRules: Bool

    enum CodingKeys: String, CodingKey {
        case flip, swap, draw, discard, bonus, guess, trade, pick, arrange
        case endTurn = "end_turn"
        case keepLayout = "keep_layout"
        case setRules = "set_rules"
    }
}

/// One game state as returned to the viewer. GolfBot owns every deal,
/// decision and score; this struct only mirrors the payload.
public struct Game: Decodable, Equatable, Sendable {
    public let phase: String
    public let current: Int?
    public let decisionPlayer: Int?
    public let firstPlayer: Int?
    public let ending: Bool?
    public let finalTurn: Bool?
    public let players: [[Slot]]
    public let drawCount: Int?
    public let held: Card?
    public let discard: Card?
    public let discardLocked: Bool?
    public let effectTotals: [Int]?
    public let effects: [[JSONValue]]?
    public let scores: [Int]?
    public let baseScores: [Int]?
    public let tableRefs: [JSONValue]?
    public let legal: LegalMoves

    enum CodingKeys: String, CodingKey {
        case phase, current, players, held, discard, effects, scores, legal, ending
        case decisionPlayer = "decision_player"
        case firstPlayer = "first_player"
        case finalTurn = "final_turn"
        case drawCount = "draw_count"
        case discardLocked = "discard_locked"
        case effectTotals = "effect_totals"
        case baseScores = "base_scores"
        case tableRefs = "table_refs"
    }
}

/// A room snapshot as returned to one viewer. Requires room identity and
/// version; additive server fields are ignored.
public struct RoomSnapshot: Decodable, Equatable, Sendable {
    public let id: String
    public let version: Int
    public let name: String?
    public let status: String?
    public let viewer: Int?
    /// The room's player count. Distinct from `Game.players`, which holds the
    /// two hands being played.
    public let players: Int?
    public let capacity: Int?
    public let game: Game?
    /// The house rules version this room runs. This build supports House 14.
    public let houseVersion: Int?
    /// The room's rule flags. ``TurnOptions`` checks the nine keys this build
    /// enables before it offers any move.
    public let rules: [String: Bool]?
    /// Live connection status by seat, when supplied by the server.
    public private(set) var connected: [Bool]?

    enum CodingKeys: String, CodingKey {
        case id, version, name, status, viewer, players, capacity, game
        case houseVersion = "house_version"
        case rules, connected
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let id = try container.decode(String.self, forKey: .id)
        guard !id.isEmpty else {
            throw DecodingError.dataCorrupted(
                DecodingError.Context(
                    codingPath: container.codingPath + [CodingKeys.id],
                    debugDescription: "Room identity must not be empty"
                )
            )
        }
        self.id = id
        self.version = try container.decode(Int.self, forKey: .version)
        self.name = try container.decodeIfPresent(String.self, forKey: .name)
        self.status = try container.decodeIfPresent(String.self, forKey: .status)
        self.viewer = try container.decodeIfPresent(Int.self, forKey: .viewer)
        self.players = try container.decodeIfPresent(Int.self, forKey: .players)
        self.capacity = try container.decodeIfPresent(Int.self, forKey: .capacity)
        self.game = try container.decodeIfPresent(Game.self, forKey: .game)
        self.houseVersion = Self.decodeHouseVersion(container)
        self.rules = try container.decodeIfPresent([String: Bool].self, forKey: .rules)
        // Malformed presence does not invalidate an otherwise usable board.
        self.connected = try? container.decodeIfPresent([Bool].self, forKey: .connected)
    }

    /// `house_version` arrives as the string "14" in the captured rooms; a live
    /// payload may use a number. Normalize both to an `Int` so the version check
    /// is a single comparison. Anything else decodes to `nil` (unsupported).
    private static func decodeHouseVersion(
        _ container: KeyedDecodingContainer<CodingKeys>
    ) -> Int? {
        if let value = try? container.decode(Int.self, forKey: .houseVersion) {
            return value
        }
        if let text = try? container.decode(String.self, forKey: .houseVersion), let value = Int(text) {
            return value
        }
        return nil
    }

    public init(
        id: String,
        version: Int,
        name: String? = nil,
        status: String? = nil,
        viewer: Int? = nil,
        players: Int? = nil,
        capacity: Int? = nil,
        game: Game? = nil,
        houseVersion: Int? = nil,
        rules: [String: Bool]? = nil,
        connected: [Bool]? = nil
    ) {
        self.id = id
        self.version = version
        self.name = name
        self.status = status
        self.viewer = viewer
        self.players = players
        self.capacity = capacity
        self.game = game
        self.houseVersion = houseVersion
        self.rules = rules
        self.connected = connected
    }

    mutating func mergePresence(from live: RoomSnapshot) {
        guard let seats = live.connected, seats.count == Self.supportedSeatCount else { return }
        connected = seats
    }
}

/// Model-level input suppression and refresh indication. A5 displays these;
/// they keep a malformed or unexpected snapshot from ever accepting a move.
public extension RoomSnapshot {
    /// Phases this client knows how to present. Anything else requires refresh.
    static let knownPhases: Set<String> = [
        "setup", "choose", "drawn", "drawn_revealed", "revealed", "bonus", "over",
    ]

    /// The seat count this milestone supports.
    static let supportedSeatCount = 2

    /// Cards per hand in the supported mode.
    static let handSize = 6

    /// True when the snapshot can be rendered without risking a wrong board
    /// state. A waiting room (no game) is safe and needs no hands; a game must
    /// carry a known phase, two hands of six and a valid viewer.
    var isStateSafe: Bool {
        guard let game else { return true }
        guard Self.knownPhases.contains(game.phase) else { return false }
        guard game.players.count == Self.supportedSeatCount else { return false }
        guard game.players.allSatisfy({ $0.count == Self.handSize }) else { return false }
        guard let viewer, (0..<Self.supportedSeatCount).contains(viewer) else { return false }
        if let capacity, capacity != Self.supportedSeatCount { return false }
        return true
    }

    /// True when the app should offer a refresh instead of acting on this
    /// snapshot: an unsafe state in a room that still expects play.
    var needsRefresh: Bool {
        !isStateSafe
    }

    /// Input is allowed only while connected to a safe, actively playing room.
    var canAcceptInput: Bool {
        isStateSafe && game != nil && status == "playing"
    }
}

/// The guest session bootstrap payload: username, avatar, nullable account and
/// room ID, plus the reported patch.
public struct Session: Decodable, Equatable, Sendable {
    public let username: String
    public let avatar: String
    public let roomID: String?
    public let account: JSONValue?
    public let patch: String?

    enum CodingKeys: String, CodingKey {
        case username, avatar, account, patch
        case roomID = "room_id"
    }

    public init(
        username: String,
        avatar: String,
        roomID: String? = nil,
        account: JSONValue? = nil,
        patch: String? = nil
    ) {
        self.username = username
        self.avatar = avatar
        self.roomID = roomID
        self.account = account
        self.patch = patch
    }
}
