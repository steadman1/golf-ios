/// A table as the server lists it (A §4.2): what anyone may see of it, before
/// they sit down. A ``TableSnapshot`` carries the same fields.
public struct TableInfo: Decodable, Equatable, Sendable, Identifiable {
    public let id: String
    public let name: String
    /// A display name per seat.
    public let names: [String]
    public let avatars: [String]
    public let status: TableStatus
    public let gameType: GameType
    /// Occupied seats. Golfbot is not counted.
    public let players: Int
    public let capacity: Int

    /// Games in the series, or `nil` for one that goes on until somebody leaves.
    public let bestOf: Int?
    public let seriesMode: SeriesMode
    public let first: StartPolicy
    public let rules: TableRules
    public let houseRules: Bool
    public let houseVersion: String?
    public let scorePreview: Bool
    public let showOdds: Bool
    public let patch: String

    public let solo: Bool
    /// "Play solo": House rules, no end, and it counts toward the streak.
    public let practice: Bool
    public let rated: Bool
    /// A casual table from a queue. Rule Draft and the limited-time modes are quick too.
    public let quick: Bool
    public let ruleDraft: Bool
    /// The limited-time mode this table is for: Rule Bonanza or Fog of War.
    public let limitedMode: LimitedMode?
    public let tutorial: Bool
    public let tutorialOffer: Bool
    public let tutorialLesson: TutorialLesson?
    public let tutorialPaused: Int?
    public let rematchVotes: [Int]
    public let tournament: TournamentRef?
    public let aiMatch: Bool

    enum CodingKeys: String, CodingKey, CaseIterable {
        case id, name, names, avatars, status, players, capacity, first, rules, patch
        case solo, practice, rated, quick, tutorial, tournament
        case gameType = "game_type"
        case bestOf = "best_of"
        case seriesMode = "series_mode"
        case houseRules = "house_rules"
        case houseVersion = "house_version"
        case scorePreview = "score_preview"
        case showOdds = "show_odds"
        case ruleDraft = "rule_draft"
        case limitedMode = "ltm"
        case tutorialOffer = "tutorial_offer"
        case tutorialLesson = "tutorial_lesson"
        case tutorialPaused = "tutorial_paused"
        case rematchVotes = "rematch_votes"
        case aiMatch = "ai_match"
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        guard !id.isEmpty else {
            throw DecodingError.dataCorruptedError(
                forKey: .id, in: values, debugDescription: "A table must have an id")
        }
        status = try values.decode(TableStatus.self, forKey: .status)
        name = try values.decode(.name, or: "")
        names = try values.decode(.names, or: [])
        avatars = try values.decode(.avatars, or: [])
        gameType = try values.decode(.gameType, or: .oneOnOne)
        players = try values.decode(.players, or: 0)
        capacity = try values.decode(.capacity, or: 2)
        bestOf = try values.decodeIfPresent(Int.self, forKey: .bestOf)
        seriesMode = try values.decode(.seriesMode, or: .wins)
        first = try values.decode(.first, or: .random)
        rules = try values.decode(.rules, or: TableRules(enabled: []))
        houseRules = try values.decode(.houseRules, or: false)
        houseVersion = try values.decodeIfPresent(String.self, forKey: .houseVersion)
        scorePreview = try values.decode(.scorePreview, or: false)
        showOdds = try values.decode(.showOdds, or: false)
        patch = try values.decode(.patch, or: "")
        solo = try values.decode(.solo, or: false)
        practice = try values.decode(.practice, or: false)
        rated = try values.decode(.rated, or: false)
        quick = try values.decode(.quick, or: false)
        ruleDraft = try values.decode(.ruleDraft, or: false)
        limitedMode = try values.decodeIfPresent(LimitedMode.self, forKey: .limitedMode)
        tutorial = try values.decode(.tutorial, or: false)
        tutorialOffer = try values.decode(.tutorialOffer, or: false)
        tutorialLesson = try values.decodeIfPresent(TutorialLesson.self, forKey: .tutorialLesson)
        tutorialPaused = try values.decodeIfPresent(Int.self, forKey: .tutorialPaused)
        rematchVotes = try values.decode(.rematchVotes, or: [])
        tournament = try values.decodeIfPresent(TournamentRef.self, forKey: .tournament)
        aiMatch = try values.decode(.aiMatch, or: false)
    }
}

/// The table as one viewer sees it (A §4.2). The server sends the whole of it
/// each time: in answer to a move, and on the socket whenever anything changes.
public struct TableSnapshot: Decodable, Equatable, Sendable, Identifiable {
    public let info: TableInfo
    public var id: String { info.id }
    public var status: TableStatus { info.status }

    /// Goes up with every accepted change to the game. Emotes, watchers and who is
    /// connected all change without it.
    public let version: Int
    /// The seat this snapshot is for. On a passed-round device it follows the turn.
    public let viewer: Int
    public let spectator: Bool
    /// The server's one-line account of what is going on, for this viewer.
    public let message: String
    /// `nil` until the first deal.
    public let game: GameState?

    public let ready: [Bool]
    /// Per seat: whether it has the table open.
    public let connected: [Bool]
    public let playerIDs: [String?]
    /// Per seat: the custom designs chosen in Your Deck, by card code (`QS`).
    public let skins: [[String: String]]
    public let emotes: [EmoteEvent]
    public let watchers: Int
    public let watchersBySeat: [Int]
    /// Spectators only: each seat's chance of winning, in percent.
    public let odds: [Double]?

    /// The number of the game in play, from 1.
    public let round: Int
    public let wins: [Int]
    public let points: [Int]
    /// Wins needed to take the series, when it is played that way.
    public let target: Int?
    public let history: [GameResult]
    public let champion: Int?
    public let seriesComplete: Bool
    public let timeline: [TimelinePoint]
    public let streak: SoloStreak?
    /// Ranked: each seat's MMR, and what leaving now would cost the viewer.
    public let ratings: [Int]?
    public let forfeitLoss: Int?

    /// Pass & Play: every seat is on this device.
    public let local: Bool
    public let debugTable: Bool
    public let moveSeconds: Int?
    public let clock: MoveClock?
    public let forced: ForcedMove?
    public let voidOffer: VoidOffer?
    public let voidOffered: [Bool]
    public let resumeNotice: String?
    public let draft: DraftState?
    /// A puzzle table's own block (A §17.1). It gets its type with the puzzles, in M7.
    public let puzzle: JSONValue?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case version, viewer, spectator, message, game, ready, connected, skins, emotes
        case watchers, odds, round, wins, points, target, history, champion, timeline, streak
        case ratings, local, clock, forced, draft, puzzle
        case playerIDs = "player_ids"
        case watchersBySeat = "watchers_by_seat"
        case seriesComplete = "series_complete"
        case forfeitLoss = "forfeit_mmr_loss"
        case debugTable = "debug_table"
        case moveSeconds = "move_seconds"
        case voidOffer = "void_offer"
        case voidOffered = "void_offered"
        case resumeNotice = "resume_notice"
    }

    public init(from decoder: any Decoder) throws {
        info = try TableInfo(from: decoder)
        let values = try decoder.container(keyedBy: CodingKeys.self)
        version = try values.decode(Int.self, forKey: .version)
        viewer = try values.decode(Int.self, forKey: .viewer)
        game = try values.decodeIfPresent(GameState.self, forKey: .game)
        spectator = try values.decode(.spectator, or: false)
        message = try values.decode(.message, or: "")
        ready = try values.decode(.ready, or: [])
        connected = try values.decode(.connected, or: [])
        playerIDs = try values.decode(.playerIDs, or: [])
        skins = try values.decode(.skins, or: [])
        emotes = try values.decode(.emotes, or: [])
        watchers = try values.decode(.watchers, or: 0)
        watchersBySeat = try values.decode(.watchersBySeat, or: [])
        odds = try values.decodeIfPresent([Double].self, forKey: .odds)
        round = try values.decode(.round, or: 1)
        wins = try values.decode(.wins, or: [])
        points = try values.decode(.points, or: [])
        target = try values.decodeIfPresent(Int.self, forKey: .target)
        history = try values.decode(.history, or: [])
        champion = try values.decodeIfPresent(Int.self, forKey: .champion)
        seriesComplete = try values.decode(.seriesComplete, or: false)
        timeline = try values.decode(.timeline, or: [])
        streak = try values.decodeIfPresent(SoloStreak.self, forKey: .streak)
        ratings = try values.decodeIfPresent([Int].self, forKey: .ratings)
        forfeitLoss = try values.decodeIfPresent(Int.self, forKey: .forfeitLoss)
        local = try values.decode(.local, or: false)
        debugTable = try values.decode(.debugTable, or: false)
        moveSeconds = try values.decodeIfPresent(Int.self, forKey: .moveSeconds)
        clock = try values.decodeIfPresent(MoveClock.self, forKey: .clock)
        forced = try values.decodeIfPresent(ForcedMove.self, forKey: .forced)
        voidOffer = try values.decodeIfPresent(VoidOffer.self, forKey: .voidOffer)
        voidOffered = try values.decode(.voidOffered, or: [])
        resumeNotice = try values.decodeIfPresent(String.self, forKey: .resumeNotice)
        draft = try values.decodeIfPresent(DraftState.self, forKey: .draft)
        puzzle = try values.decodeIfPresent(JSONValue.self, forKey: .puzzle)
    }
}

extension TableSnapshot {
    /// Places in a hand.
    public static let handSize = 6

    /// Whether this build can show the game as it stands. Before a deal there is
    /// nothing to get wrong. After it there must be a phase this build knows, a full
    /// hand for every seat, and a seat for the viewer.
    public var isPlayable: Bool {
        guard let game else { return true }
        return game.phase.unknownName == nil
            && game.players.count >= 2
            && game.players.allSatisfy { $0.count == Self.handSize }
            && game.players.indices.contains(viewer)
    }

    /// Whether the viewer may play a card now, if the game's `legal` has one for them.
    public var acceptsMoves: Bool {
        isPlayable && game != nil && status == .playing && !spectator && voidOffer == nil
    }
}
