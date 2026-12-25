/// What is going on around the player (`POST /api/presence`), asked every few seconds.
public struct Presence: Decodable, Equatable, Sendable {
    /// The name the server has for this player: an account's may be changed elsewhere.
    public let username: String?
    public let queue: QueueStatus
    public let counts: QueueCounts
    /// Who is free to be invited.
    public let players: [NearbyPlayer]
    public let invitations: [Invitation]
    /// The players this one has invited, by id.
    public let invited: [String]
    public let challenges: Challenges
    public let tournament: TournamentPresence?
    /// Tables with an open seat, and games that can be watched.
    public let openTables: Int
    public let watchableGames: Int
    public let unreadNotifications: Int
    public let raceWindow: ModeWindow?
    public let draftWindow: ModeWindow?
    public let limitedModes: [String: ModeWindow]
    /// The Puzzle Rush the player is in. It gets its type with the puzzles, in M7.
    public let race: JSONValue?

    enum CodingKeys: String, CodingKey {
        case username, queue, players, invitations, invited, challenges, tournament, race
        case openTables = "available_lobbies"
        case watchableGames = "spectatable_games"
        case unreadNotifications = "notifications_unread"
        case raceWindow = "race_window"
        case draftWindow = "draft_window"
        case limitedModes = "ltm_windows"
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        username = try values.decodeIfPresent(String.self, forKey: .username)
        queue = try values.decode(QueueStatus.self, forKey: .queue)
        counts = try QueueCounts(from: decoder)
        players = try values.decodeReadable(.players)
        invitations = try values.decodeReadable(.invitations)
        invited = try values.decode(.invited, or: [])
        challenges = try values.decode(.challenges, or: Challenges())
        tournament = try values.decodeIfPresent(TournamentPresence.self, forKey: .tournament)
        openTables = try values.decode(.openTables, or: 0)
        watchableGames = try values.decode(.watchableGames, or: 0)
        unreadNotifications = try values.decode(.unreadNotifications, or: 0)
        raceWindow = try values.decodeIfPresent(ModeWindow.self, forKey: .raceWindow)
        draftWindow = try values.decodeIfPresent(ModeWindow.self, forKey: .draftWindow)
        limitedModes = try values.decode(.limitedModes, or: [:])
        race = try values.decodeIfPresent(JSONValue.self, forKey: .race)
    }
}

extension Presence {
    /// Whether something the player is waiting for could happen at any moment, so that the
    /// server is asked more often. web: app.js:5803
    public var isPressing: Bool { queue.isActive || isAwaitingOthers }

    /// The same, the queues aside.
    public var isAwaitingOthers: Bool { tournament != nil || challenges.outgoing != nil }
}

public struct NearbyPlayer: Decodable, Equatable, Sendable, Identifiable {
    public let id: String
    public let name: String
    public let avatar: String
    public let uniqueName: String?
    /// Playing Golfbot: they can be invited, and leave that game to accept.
    public let isPlayingSolo: Bool

    enum CodingKeys: String, CodingKey {
        case id, avatar
        case name = "display_name"
        case uniqueName = "unique_name"
        case isPlayingSolo = "solo"
    }
}

/// An invitation to a table or to a tournament.
public struct Invitation: Decodable, Equatable, Sendable, Identifiable {
    public let id: String
    public let host: String
    public let table: TableInfo?
    /// It gets its type with the tournaments, in M8.
    public let tournament: JSONValue?

    enum CodingKeys: String, CodingKey {
        case id, host, tournament
        case table = "lobby"
    }
}

/// Challenges between friends (A §19).
public struct Challenges: Decodable, Equatable, Sendable {
    public let incoming: [Challenge]
    /// The one this player has sent. There is never more than one.
    public let outgoing: Challenge?
    /// Says, once, how a challenge ended.
    public let notice: String?

    enum CodingKeys: String, CodingKey { case incoming, outgoing, notice }

    init() { (incoming, outgoing, notice) = ([], nil, nil) }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        incoming = try values.decodeReadable(.incoming)
        outgoing = try values.decodeIfPresent(Challenge.self, forKey: .outgoing)
        notice = try values.decodeIfPresent(String.self, forKey: .notice)
    }
}

public struct Challenge: Decodable, Equatable, Sendable, Identifiable {
    public let id: String
    /// `ranked`, `quick`, `draft` or `race`.
    public let mode: String
    public let from: String
    public let to: String
    public let avatar: String
    /// By the server's clock, in seconds since 1970.
    public let expiresAt: Double

    enum CodingKeys: String, CodingKey {
        case id, mode, from, to, avatar
        case expiresAt = "expires_at"
    }
}

/// The tournament the player is in, and their match once it is time to play it.
public struct TournamentPresence: Decodable, Equatable, Sendable, Identifiable {
    public let id: String
    public let name: String
    public let status: String
    public let tableID: String?

    enum CodingKeys: String, CodingKey {
        case id, name, status
        case tableID = "room_id"
    }
}
