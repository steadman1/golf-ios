/// The queues a player can wait in, one at a time (A §7.3).
public enum QueueMode: WireEnum {
    case ranked, quickPlay, ruleDraft, ruleBonanza, fogOfWar
    case unknown(String)

    public static let byName: [String: QueueMode] = [
        "ranked": .ranked, "quick": .quickPlay, "draft": .ruleDraft,
        "bonanza": .ruleBonanza, "fog": .fogOfWar,
    ]
    public var unknownName: String? { if case .unknown(let name) = self { name } else { nil } }
}

/// Where the player stands in the queues (A §7.4).
public enum QueueStatus: Decodable, Equatable, Sendable {
    /// `notice` says, once, why they are no longer waiting.
    case off(notice: String?)
    case waiting(QueueMode, notice: String?)
    case offer(QueueOffer)
    case matched(tableID: String)

    enum CodingKeys: String, CodingKey {
        case status, notice, mode
        case tableID = "room_id"
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let notice = try values.decodeIfPresent(String.self, forKey: .notice)
        switch try values.decode(String.self, forKey: .status) {
        case "off": self = .off(notice: notice)
        case "waiting":
            self = .waiting(try values.decode(QueueMode.self, forKey: .mode), notice: notice)
        case "offer": self = .offer(try QueueOffer(from: decoder))
        case "matched": self = .matched(tableID: try values.decode(String.self, forKey: .tableID))
        case let status:
            throw DecodingError.dataCorruptedError(
                forKey: .status, in: values, debugDescription: "No such queue status: \(status)")
        }
    }
}

extension QueueStatus {
    /// The queue the player is waiting in or has a match offered from.
    public var mode: QueueMode? {
        switch self {
        case .off, .matched: nil
        case .waiting(let mode, _): mode
        case .offer(let offer): offer.mode
        }
    }

    public var isActive: Bool { mode != nil }

    /// Said once, on the way out of a queue or back into it.
    public var notice: String? {
        switch self {
        case .off(let notice), .waiting(_, let notice): notice
        case .offer, .matched: nil
        }
    }
}

/// An opponent found. Both players have a minute to accept.
public struct QueueOffer: Decodable, Equatable, Sendable, Identifiable {
    public let id: String
    public let opponent: String
    public let mode: QueueMode
    /// Whether this player has accepted.
    public let accepted: Bool
    /// By the server's clock, in seconds since 1970.
    public let expiresAt: Double

    enum CodingKeys: String, CodingKey {
        case id, opponent, mode, accepted
        case expiresAt = "expires_at"
    }
}

/// The answer to joining, leaving or being matched: where the player stands now, and how
/// many are waiting, so that the counts move at once.
public struct QueueAnswer: Decodable, Equatable, Sendable {
    public let status: QueueStatus
    public let counts: QueueCounts?

    enum CodingKeys: String, CodingKey { case counts }

    public init(from decoder: any Decoder) throws {
        status = try QueueStatus(from: decoder)
        counts = try decoder.container(keyedBy: CodingKeys.self)
            .decodeIfPresent(QueueCounts.self, forKey: .counts)
    }
}

/// How many are waiting in each queue, and for a Puzzle Rush.
public struct QueueCounts: Decodable, Equatable, Sendable {
    public var race: Int
    private var waiting: [QueueMode: Int]

    enum CodingKeys: String, CodingKey {
        case ranked = "queue_size"
        case quickPlay = "quick_queue_size"
        case ruleDraft = "draft_queue_size"
        case limitedModes = "ltm_queue_sizes"
        case race = "race_waiting"
    }

    /// Nobody waiting anywhere.
    public init() { (race, waiting) = (0, [:]) }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        race = try values.decode(.race, or: 0)
        let limited: [String: Int] = try values.decode(.limitedModes, or: [:])
        waiting = Dictionary(uniqueKeysWithValues: limited.map { (QueueMode(wireName: $0), $1) })
        waiting[.ranked] = try values.decode(.ranked, or: 0)
        waiting[.quickPlay] = try values.decode(.quickPlay, or: 0)
        waiting[.ruleDraft] = try values.decode(.ruleDraft, or: 0)
    }

    public subscript(mode: QueueMode) -> Int {
        get { waiting[mode] ?? 0 }
        set { waiting[mode] = max(0, newValue) }
    }

    /// Everyone waiting to play.
    public var total: Int { waiting.values.reduce(race, +) }
}
