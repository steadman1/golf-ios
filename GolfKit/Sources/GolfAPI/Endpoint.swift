import Foundation
import GolfCore

/// One request the server answers with a `Response`. Every route has its factory in
/// this file, and no path is written anywhere else (DESIGN §6.2).
public struct Endpoint<Response: Decodable & Sendable>: Sendable {
    let method: String
    let path: [String]
    let body: (any Encodable & Sendable)?

    static func fetch(_ path: String...) -> Endpoint {
        Endpoint(method: "GET", path: path, body: nil)
    }

    static func submit(_ path: String..., body: (any Encodable & Sendable)? = nil) -> Endpoint {
        Endpoint(method: "POST", path: path, body: body)
    }
}

/// A player's display name and avatar. The server renames a player who leaves the name
/// out to `Player`, so requests that take one always carry it.
public struct Identity: Hashable, Sendable, Encodable {
    public let username: String
    public let avatar: String

    public init(username: String, avatar: String) {
        self.username = username
        self.avatar = avatar
    }
}

// MARK: - The session

extension Endpoint where Response == Session {
    /// Starts or resumes this device's session. The only request that creates one.
    public static var session: Self { fetch("api", "session") }

    /// Changes an account's display name, on every device it is signed in on.
    public static func rename(to player: Identity) -> Self {
        submit("api", "name", body: player)
    }
}

extension Endpoint where Response == AvatarCatalog {
    public static var avatars: Self { fetch("api", "avatars") }
}

extension Endpoint where Response == Presence {
    /// Tells the server the player is here, and asks what is going on. `visible` says the app
    /// is in front, so that the server need not send a notification.
    public static func presence(as player: Identity, visible: Bool) -> Self {
        submit("api", "presence", body: PresenceBody(player: player, visible: visible))
    }
}

private struct PresenceBody: Encodable, Sendable {
    let player: Identity
    let visible: Bool

    enum CodingKeys: String, CodingKey { case visible }

    func encode(to encoder: any Encoder) throws {
        try player.encode(to: encoder)
        var body = encoder.container(keyedBy: CodingKeys.self)
        try body.encode(visible, forKey: .visible)
    }
}

// MARK: - Finding and opening tables

extension Endpoint where Response == [TableInfo] {
    public static var tables: Self { fetch("api", "lobbies") }
}

extension Endpoint where Response == TableInfo {
    public static func table(_ id: String) -> Self { fetch("api", "lobbies", id) }
}

/// How a hosted table is played (A §5.2).
public struct TableSettings: Hashable, Sendable {
    public var name = "Friendly Golf"
    /// An odd number of games, or `nil` to play on until somebody leaves.
    public var bestOf: Int? = 3
    public var seriesMode = SeriesMode.wins
    public var gameType = GameType.oneOnOne
    public var first = StartPolicy.alternate
    /// The rules switched on, or `nil` for the House rules.
    public var rules: Set<String>?
    public var scorePreview = true
    public var showOdds = true

    public init() {}
}

extension Endpoint where Response == TableSnapshot {
    public static func host(_ settings: TableSettings, as player: Identity) -> Self {
        submit("api", "lobbies", body: HostBody(settings: settings, player: player))
    }

    public static func join(_ id: String, as player: Identity) -> Self {
        submit("api", "lobbies", id, "join", body: player)
    }

    /// "Play solo": House rules against Golfbot, with no end. Golfbot plays only while
    /// the table's socket is open (A §5.12).
    public static func practice(as player: Identity) -> Self {
        var settings = TableSettings()
        settings.bestOf = nil
        return submit(
            "api", "solo", body: HostBody(settings: settings, player: player, practice: true))
    }

    public static func passAndPlay(_ players: [Identity], rules: Set<String>?) -> Self {
        submit("api", "pass-play", body: PassAndPlayBody(players: players, rules: rules))
    }

    /// The table two matched players were given.
    public static var enterMatch: Self { submit("api", "queue", "enter") }
}

private struct HostBody: Encodable, Sendable {
    let settings: TableSettings
    let player: Identity
    var practice = false

    enum CodingKeys: String, CodingKey {
        case username, avatar, name, first, rules, practice
        case bestOf = "best_of"
        case seriesMode = "series_mode"
        case gameType = "game_type"
        case houseRules = "house_rules"
        case scorePreview = "score_preview"
        case showOdds = "show_odds"
    }

    func encode(to encoder: any Encoder) throws {
        var body = encoder.container(keyedBy: CodingKeys.self)
        try body.encode(player.username, forKey: .username)
        try body.encode(player.avatar, forKey: .avatar)
        try body.encode(settings.name, forKey: .name)
        // An explicit null: left out, the server puts its own number in.
        try body.encode(settings.bestOf, forKey: .bestOf)
        try body.encode(settings.seriesMode, forKey: .seriesMode)
        try body.encode(settings.gameType, forKey: .gameType)
        try body.encode(settings.first, forKey: .first)
        try body.encode(settings.rules == nil, forKey: .houseRules)
        try body.encode(ruleSwitches(settings.rules), forKey: .rules)
        try body.encode(settings.scorePreview, forKey: .scorePreview)
        try body.encode(settings.showOdds, forKey: .showOdds)
        // Only the solo route takes this one. The others refuse it.
        if practice { try body.encode(true, forKey: .practice) }
    }
}

private struct PassAndPlayBody: Encodable, Sendable {
    let names: [String]
    let avatars: [String]
    let houseRules: Bool
    let rules: [String: Bool]

    enum CodingKeys: String, CodingKey {
        case names, avatars, rules
        case houseRules = "house_rules"
    }

    init(players: [Identity], rules: Set<String>?) {
        names = players.map(\.username)
        avatars = players.map(\.avatar)
        houseRules = rules == nil
        self.rules = ruleSwitches(rules)
    }
}

private func ruleSwitches(_ rules: Set<String>?) -> [String: Bool] {
    Dictionary(uniqueKeysWithValues: (rules ?? []).map { ($0, true) })
}

// MARK: - At a table

extension Endpoint where Response == TableSnapshot {
    public static func state(_ id: String) -> Self { fetch("api", "lobbies", id, "state") }

    public static func action(_ move: VersionedMove, at id: String) -> Self {
        submit("api", "lobbies", id, "action", body: move)
    }

    public static func emote(_ name: String, at id: String) -> Self {
        submit("api", "lobbies", id, "emote", body: ["emote": name])
    }

    /// Ranked: offer to call the game off, or answer the other player's offer.
    public static func offerVoid(at id: String) -> Self {
        submit("api", "lobbies", id, "void-offer")
    }

    public static func answerVoid(accept: Bool, at id: String) -> Self {
        submit("api", "lobbies", id, "void-reply", body: ["accept": accept])
    }
}

extension Endpoint where Response == ScorePreview {
    /// What a staged swap or discard would score. Nothing is played.
    public static func preview(_ move: VersionedMove, at id: String) -> Self {
        submit("api", "lobbies", id, "preview", body: move)
    }
}

/// An answer with nothing in it that the app needs.
public struct Acknowledgement: Decodable, Hashable, Sendable {
    public init(from decoder: any Decoder) throws {}
}

extension Endpoint where Response == Acknowledgement {
    public static func leave(_ id: String) -> Self { submit("api", "lobbies", id, "leave") }
}

// MARK: - The queues

extension Endpoint where Response == QueueAnswer {
    public static func joinQueue(_ mode: QueueMode, as player: Identity) -> Self {
        submit("api", "queue", "join", body: JoinQueueBody(player: player, mode: mode))
    }

    public static var leaveQueue: Self { submit("api", "queue", "leave") }

    public static func answerOffer(_ id: String, accept: Bool, as player: Identity) -> Self {
        submit(
            "api", "queue", "offers", id, "respond",
            body: OfferAnswerBody(player: player, accept: accept))
    }
}

private struct JoinQueueBody: Encodable, Sendable {
    let player: Identity
    let mode: QueueMode

    enum CodingKeys: String, CodingKey { case mode }

    func encode(to encoder: any Encoder) throws {
        try player.encode(to: encoder)
        var body = encoder.container(keyedBy: CodingKeys.self)
        try body.encode(mode, forKey: .mode)
    }
}

private struct OfferAnswerBody: Encodable, Sendable {
    let player: Identity
    let accept: Bool

    enum CodingKeys: String, CodingKey { case accept }

    func encode(to encoder: any Encoder) throws {
        try player.encode(to: encoder)
        var body = encoder.container(keyedBy: CodingKeys.self)
        try body.encode(accept, forKey: .accept)
    }
}
