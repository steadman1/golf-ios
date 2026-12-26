import Foundation

// The transcript is one cohesive unit — the typed snapshot model, the
// deterministic scripted policy, and the runner that plays the recorded
// game — kept together so the load pattern reads against GolfBot's
// tests/test_offline_table.py line for line. Splitting it across files
// would only hide its length, so the rule is lifted for this file alone
// (the same reasoning Theme+Instances.swift carries).
// swiftlint:disable file_length

/// The M0 spike's transcript (the plan's Task 3; DESIGN §6.7, §17-M0): a
/// recorded Solo game — start, the player's scripted moves and Golfbot's
/// own, until the round is over, then the table as it stands — run through
/// the spike's shim over the embedded interpreter, mirroring the load
/// pattern of GolfBot's tests/test_offline_table.py (the web CI's witness).
///
/// The deal is the engine's own (its random seed, as on the web — the web's
/// test does not seed the deal either); the player's moves are scripted
/// here, deterministically, with the same option list and shapes as the
/// web's test's `a_move` (its random.Random(7) becomes ScriptedRNG). What
/// the transcript witnesses is the shape and the progression, not one
/// particular deal.
///
/// Typed results: the engine's JSON answers decode into Snapshot (the
/// fields the transcript and Task 4's numbers read), and every step carries
/// its own cost beside the lazy-init cost SpikeEngine records (DESIGN §6.7:
/// launch, interpreter init, first engine call and first decode stay
/// distinguishable — the spike measures all of them).

/// The engine's refusal, as §6.7's failure policy defines it: the web's
/// table-error words, {"error", "status"}, never a crash.
struct EngineRefusal: Sendable, Decodable, Equatable {
    let error: String
    let status: Int
}

/// Decodes the engine's refusal JSON; nil when the answer was not a refusal.
func decodeEngineRefusal(_ json: String) -> EngineRefusal? {
    try? JSONDecoder().decode(EngineRefusal.self, from: Data(json.utf8))
}

/// A card reference as the engine names it (J §3.4; server.py's parse_ref):
/// a seat's layout slot — [seat, index] — or a pile — ["draw"|"discard",
/// null]. The atoms keep the mixed JSON honest without a general JSON type.
struct CardRef: Sendable, Decodable, Equatable {
    /// One piece of a reference: a number, a name, or null.
    enum Atom: Sendable, Decodable, Equatable {
        case number(Int)
        case text(String)
        case none

        init(from decoder: any Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let number = try? container.decode(Int.self) {
                self = .number(number)
                return
            }
            if let text = try? container.decode(String.self) {
                self = .text(text)
                return
            }
            if container.decodeNil() {
                self = .none
                return
            }
            throw DecodingError.dataCorruptedError(
                in: container, debugDescription: "a reference piece is a number, a name, or null"
            )
        }

        /// The piece as a JSON literal for a move's refs (the page sends
        /// them back to the engine as it received them). The pieces are
        /// type-bound — a seat number, a pile's name, a slot index, or
        /// null — so a literal needs no escaping.
        var literal: String {
            switch self {
            case .number(let number): return String(number)
            case .text(let text): return "\"\(text)\""
            case .none: return "null"
            }
        }
    }

    let owner: Atom
    let index: Atom

    init(from decoder: any Decoder) throws {
        var container = try decoder.unkeyedContainer()
        owner = try container.decode(Atom.self)
        index = try container.decode(Atom.self)
    }
}

/// A card as the table sees it (server.py's card_view: rank, label, suit,
/// points).
struct Card: Sendable, Decodable, Equatable {
    let rank: Int
    let label: String
    let suit: String
    let points: Int
}

/// One slot of a player's layout: a card, face up or down, or an empty
/// place (server.py's snapshot players layout). The transcript reads the
/// hand's size and how much of it is face up; the engine's burned/locked/
/// peeked marks ride along in the JSON and are simply not decoded (a
/// decoder ignores the keys a type does not declare).
struct Slot: Sendable, Decodable, Equatable {
    let visible: Bool
    let card: Card?
}

/// The moves the table offers the viewer right now (server.py's snapshot
/// legal), typed — the scripted policy reads them exactly as the web's test
/// reads its `legal`.
struct Legal: Sendable, Decodable, Equatable {
    let flip: [Int]
    let swap: [Int]
    let draw: Bool
    let discard: Bool
    let endTurn: Bool
    let bonus: Bool
    let guess: Bool
    /// (a Beggars trade, or Socialism's swap: one of each list)
    let trade: [[CardRef]]
    /// (a lock, a peek or a burn: the cards it can be used on)
    let pick: [CardRef]
    let arrange: [[Int]]
    let keepLayout: Bool
    let setRules: Bool

    enum CodingKeys: String, CodingKey {
        case flip, swap, draw, discard, bonus, guess, trade, pick, arrange
        case endTurn = "end_turn"
        case keepLayout = "keep_layout"
        case setRules = "set_rules"
    }
}

/// The game in play, as the viewer sees it (server.py's snapshot game).
struct Game: Sendable, Decodable, Equatable {
    let phase: String
    let current: Int
    let decisionPlayer: Int
    let deckCount: Int
    let drawCount: Int
    let turns: Int
    let scores: [Int]
    let players: [[Slot]]
    let legal: Legal
    let tableRefs: [CardRef]

    enum CodingKeys: String, CodingKey {
        case phase, current, turns, scores, players, legal
        case decisionPlayer = "decision_player"
        case deckCount = "deck_count"
        case drawCount = "draw_count"
        case tableRefs = "table_refs"
    }
}

/// One table snapshot, typed: the fields the transcript witnesses and
/// Task 4's numbers read (DESIGN §6.7 — "returning typed results"; the
/// web's snapshot shape, server.py's snapshot()). Keys are the engine's
/// snake_case, decoded with .convertFromSnakeCase.
struct Snapshot: Sendable, Decodable, Equatable {
    let id: String
    let version: Int
    let status: String
    let offline: Bool
    let solo: Bool
    let practice: Bool
    let houseRules: Bool
    let names: [String]
    let viewer: Int
    let patch: String
    let round: Int
    let connected: [Bool]
    let wins: [Int]
    /// (bot_move's answer only: the emote Golfbot answers an upset with, if
    /// any — "reaction", nil on every other answer)
    let reaction: String?
    let game: Game

    enum CodingKeys: String, CodingKey {
        case id, version, status, offline, solo, practice, names, viewer, patch, round, connected,
            wins
        case reaction, game
        case houseRules = "house_rules"
    }

    /// Each seat's hand: its layout's slots, face up or down — six, as the
    /// game deals them (the hands keep their size; it is the draw pile that
    /// shrinks as the round goes on).
    var handSizes: [Int] {
        game.players.map(\.count)
    }

    /// How many of each seat's cards are face up (the opening flips, then
    /// the flips of the turns).
    var visibleCounts: [Int] {
        game.players.map { hand in hand.filter(\.visible).count }
    }

    /// Whether the round is over — the web test's `until` set, read off the
    /// snapshot.
    var isRoundOver: Bool {
        status == "round_over" || status == "finished"
    }

    /// Whether it is Golfbot's move — offline_table.bot_wait()'s own
    /// conditions, read off the snapshot (a solo table, playing, out of
    /// setup, the decision the bot's). The scripted policy reads its turns
    /// with this, exactly as the web's loop reads bot_wait().
    var isGolfbotTurn: Bool {
        status == "playing" && game.phase != "setup" && game.decisionPlayer == 1
    }
}

/// Decodes the engine's snapshot JSON into a typed Snapshot; throws when
/// the answer was not a snapshot (a refusal, or something else). The wire
/// names live in each type's CodingKeys (the engine's snake_case, as
/// server.py's snapshot() writes them) — no key strategy, which would
/// conflict with those raw values.
func decodeSnapshot(_ json: String) throws -> Snapshot {
    try JSONDecoder().decode(Snapshot.self, from: Data(json.utf8))
}

/// The scripted policy's RNG: deterministic, seeded like the web test's
/// random.Random(7) — the transcript replays the same way run to run.
/// (splitmix64: small and well understood; enough to pick among legal
/// moves the way the web's test picks among its options.)
struct ScriptedRNG: Sendable {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var mixed = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
        return mixed ^ (mixed >> 31)
    }

    /// An integer in 0..<count (the web's rng.randrange).
    mutating func below(_ count: Int) -> Int {
        precondition(count > 0, "nowhere to pick from")
        return Int(next() % UInt64(count))
    }

    /// An integer in low...high, both included (the web's rng.randint).
    mutating func intBetween(_ low: Int, _ high: Int) -> Int {
        low + below(high - low + 1)
    }

    /// One of the items, uniformly (the web's rng.choice).
    mutating func choice<T>(_ items: [T]) -> T {
        items[below(items.count)]
    }

    /// count of the items, without repetition (the web's rng.sample).
    mutating func sample<T>(_ items: [T], _ count: Int) -> [T] {
        var pool = items
        var picked: [T] = []
        for position in 0..<count {
            let pick = position + below(pool.count - position)
            pool.swapAt(position, pick)
            picked.append(pool[position])
        }
        return picked
    }
}

/// The fields a scripted move carries beside its action name (J §3.4: the
/// page sends {action, version, ...}; each action takes its own fields).
enum MoveFields: Sendable, Equatable {
    case none
    case index(Int)
    case refs([CardRef])
    /// guess: a rank, or null (a guess passed)
    case rank(Int?)
    /// arrange: the columns, or null (keep the layout)
    case columns([Int]?)
}

/// One scripted player move (the plan's "scripted act moves").
struct ScriptedMove: Sendable, Equatable {
    let action: String
    let fields: MoveFields
}

/// The M0 spike's recorded transcript: one run of start -> scripted act
/// moves and Golfbot's bot_move -> state, with every step's answer, its
/// decoding, and its cost. The runner never asserts (the test does); it
/// throws only on a contract violation — a call that should have answered
/// a snapshot refusing, a table with no legal move on the player's turn, a
/// round that never ends.
enum OfflineTableTranscript {
    /// The player the web's tests seat (tests/test_offline_table.py's WHO).
    static let who = #"{"username": "Spence", "avatar": "", "deck": {"5D": "ripped-5d"}}"#

    /// The web test's move budget (its play() runs at most 600 moves).
    static let moveBudget = 600

    /// What one engine call in the transcript cost and answered.
    struct Step: Sendable {
        /// Which of the plan's four entry points this step made (§6.7).
        let call: SpikeEngine.Call
        /// The JSON argument the step sent (nil for the engine's
        /// argument-free calls, which the shim accepts and ignores).
        let arguments: String?
        /// The engine's raw answer — a snapshot, or its {"error", "status"}.
        let answerJSON: String
        /// The decoded snapshot, when the answer was one.
        let snapshot: Snapshot?
        /// The engine's refusal, when the answer was one (§6.7's failure
        /// policy — never a crash).
        let refusal: EngineRefusal?
        /// The call's own cost in milliseconds (interpreter init excluded).
        let milliseconds: Double
        /// The lazy-init cost in milliseconds, when this step was the
        /// process's first engine call and paid for it (§6.7).
        let initMilliseconds: Double?
    }

    /// What the transcript witnessed: every step in order, the two views
    /// that end it (the round's last move and the state that confirms it),
    /// and the summaries the parity assertions and Task 4's table read.
    struct Result: Sendable {
        let steps: [Step]
        /// The last played view: the round over, as the last move left it.
        let played: Snapshot
        /// The state() answer: the table as it stands (agrees with played).
        let final: Snapshot
        let botMoves: Int
        let playerMoves: Int
        /// Moves the rules turned away (422), absorbed and retried as the
        /// web's loop does.
        let refusals: Int
        /// The distinct phases, in order of first sight.
        let phases: [String]
        /// draw_count after every view, in order (the pile the round
        /// consumes).
        let drawCounts: [Int]
        /// The lazy-init cost, when the transcript was the process's first
        /// engine call (nil when the interpreter was already up).
        let initMilliseconds: Double?
        /// start to state, wall clock, milliseconds.
        let totalMilliseconds: Double
    }

    /// A contract the transcript could not honour (the test fails on it
    /// with the table beside it).
    enum TranscriptError: Error {
        case missingSnapshot(Step)
        case botRefused(Step)
        case refused(EngineRefusal)
        case stuck(view: Snapshot)
        case noEnd(view: Snapshot)
    }

    /// Runs the transcript: start, the round to its end (the player's
    /// scripted moves, Golfbot's own), state. Mirrors the web test's
    /// play(): a 422 refusal is absorbed and the table tried again, and
    /// Golfbot's turn is read off the snapshot exactly as bot_wait() reads
    /// it (a solo table, playing, out of setup, the decision the bot's).
    static func run(engine: SpikeEngine) async throws -> Result {
        var steps: [Step] = []
        var rng = ScriptedRNG(seed: 7)  // (the web test's seed)
        var initMilliseconds: Double?
        let started = CFAbsoluteTimeGetCurrent()

        // (1. the deal — offline_table.start, Play solo's open-ended run)
        let startStep = try await call(
            engine, .start, who, steps: &steps, initMilliseconds: &initMilliseconds
        )
        guard let start = startStep.snapshot else {
            throw TranscriptError.missingSnapshot(startStep)
        }

        // (2. the round to its end — the player's scripted moves and
        //    Golfbot's own, until the round is over)
        let round = try await playRound(
            engine: engine, start: start, rng: &rng, steps: &steps,
            initMilliseconds: &initMilliseconds
        )

        // (3. the table as it stands — offline_table.state)
        let stateStep = try await call(
            engine, .state, nil, steps: &steps, initMilliseconds: &initMilliseconds
        )
        guard let final = stateStep.snapshot else {
            throw TranscriptError.missingSnapshot(stateStep)
        }

        return Result(
            steps: steps,
            played: round.view,
            final: final,
            botMoves: round.botMoves,
            playerMoves: round.playerMoves,
            refusals: round.refusals,
            phases: round.phases,
            drawCounts: round.drawCounts,
            initMilliseconds: initMilliseconds,
            totalMilliseconds: (CFAbsoluteTimeGetCurrent() - started) * 1000
        )
    }

    /// What the round's play witnessed: the view it ended on, the moves
    /// each side made, and the progressions the parity assertions read.
    private struct Round {
        var view: Snapshot
        var botMoves = 0
        var playerMoves = 0
        var refusals = 0
        var phases: [String]
        var drawCounts: [Int]
    }

    /// What a player's turn did: moved the table on, or was turned away
    /// (a 422 the web's loop absorbs and retries).
    private enum TurnOutcome {
        case moved(Snapshot)
        case refused
    }

    /// Plays the round to its end (the web test's play()): the player's
    /// scripted moves and Golfbot's own, until the round is over; a 422
    /// refusal is absorbed and the table tried again. Golfbot's turn is
    /// read off the snapshot exactly as bot_wait() reads it.
    private static func playRound(
        engine: SpikeEngine,
        start: Snapshot,
        rng: inout ScriptedRNG,
        steps: inout [Step],
        initMilliseconds: inout Double?
    ) async throws -> Round {
        var round = Round(
            view: start, phases: [start.game.phase], drawCounts: [start.game.drawCount]
        )
        for _ in 0..<moveBudget {
            if round.view.isRoundOver {
                break
            }
            if round.view.isGolfbotTurn {
                round.view = try await botTurn(
                    engine: engine, steps: &steps, initMilliseconds: &initMilliseconds
                )
                round.botMoves += 1
            } else {
                switch try await playerTurn(
                    engine: engine, view: round.view, rng: &rng,
                    steps: &steps, initMilliseconds: &initMilliseconds
                ) {
                case .refused:
                    round.refusals += 1
                    continue  // (a move the rules turn away: tried again, as the web's loop does)
                case .moved(let after):
                    round.view = after
                    round.playerMoves += 1
                }
            }
            if !round.phases.contains(round.view.game.phase) {
                round.phases.append(round.view.game.phase)
            }
            round.drawCounts.append(round.view.game.drawCount)
        }
        guard round.view.isRoundOver else {
            throw TranscriptError.noEnd(view: round.view)
        }
        return round
    }

    /// Golfbot's turn: bot_move, and the table after it.
    private static func botTurn(
        engine: SpikeEngine,
        steps: inout [Step],
        initMilliseconds: inout Double?
    ) async throws -> Snapshot {
        let botStep = try await call(
            engine, .botMove, nil, steps: &steps, initMilliseconds: &initMilliseconds
        )
        guard let after = botStep.snapshot else {
            throw TranscriptError.botRefused(botStep)
        }
        return after
    }

    /// The player's turn: the scripted move, made; or the refusal, passed
    /// back for the loop to absorb.
    private static func playerTurn(
        engine: SpikeEngine,
        view: Snapshot,
        rng: inout ScriptedRNG,
        steps: inout [Step],
        initMilliseconds: inout Double?
    ) async throws -> TurnOutcome {
        guard let move = scriptedMove(from: view, rng: &rng) else {
            throw TranscriptError.stuck(view: view)
        }
        let actStep = try await call(
            engine, .act, encode(move, version: view.version),
            steps: &steps, initMilliseconds: &initMilliseconds
        )
        if let refusal = actStep.refusal {
            guard refusal.status == 422 else {
                throw TranscriptError.refused(refusal)
            }
            return .refused
        }
        guard let after = actStep.snapshot else {
            throw TranscriptError.missingSnapshot(actStep)
        }
        return .moved(after)
    }

    /// The scripted move policy: tests/test_offline_table.py's a_move(),
    /// with its random.Random(7) replaced by the deterministic RNG — the
    /// same option list in the same order, the same shapes, choices drawn
    /// deterministically, so the transcript replays the same way run to
    /// run. (House rules enable no bonus, Beggars or ability rules, so the
    /// guess/bonus/arrange branches below are the engine's future-proofing,
    /// not this round's path.)
    static func scriptedMove(from view: Snapshot, rng: inout ScriptedRNG) -> ScriptedMove? {
        if view.status == "round_over" {
            return ScriptedMove(action: "next_round", fields: .none)
        }
        let game = view.game
        let legal = game.legal
        if game.phase == "bonus" {
            let refs = rng.sample(game.tableRefs, 2)
            return ScriptedMove(action: "swap", fields: .refs(refs))
        }
        if game.phase == "guess_trade" {
            let own = legal.trade.first ?? []
            let other = legal.trade.count > 1 ? legal.trade[1] : []
            guard !own.isEmpty, !other.isEmpty else { return nil }
            let refs = [rng.choice(own), rng.choice(other)]
            return ScriptedMove(action: "swap", fields: .refs(refs))
        }
        var options: [ScriptedMove] = []
        options += legal.flip.map { ScriptedMove(action: "flip", fields: .index($0)) }
        options += legal.swap.map { ScriptedMove(action: "swap", fields: .index($0)) }
        if legal.draw {
            options.append(ScriptedMove(action: "draw", fields: .none))
        }
        if legal.discard {
            options.append(ScriptedMove(action: "discard", fields: .none))
        }
        if legal.endTurn {
            options.append(ScriptedMove(action: "end_turn", fields: .none))
        }
        if legal.guess {
            options.append(ScriptedMove(action: "guess", fields: .rank(rng.intBetween(1, 13))))
            options.append(ScriptedMove(action: "guess", fields: .rank(nil)))
        }
        if legal.keepLayout {
            options.append(ScriptedMove(action: "arrange", fields: .columns(nil)))
            options += legal.arrange.map { ScriptedMove(action: "arrange", fields: .columns($0)) }
        }
        return options.isEmpty ? nil : rng.choice(options)
    }

    /// One engine call, timed, decoded, and recorded as a step.
    private static func call(
        _ engine: SpikeEngine,
        _ call: SpikeEngine.Call,
        _ arguments: String?,
        steps: inout [Step],
        initMilliseconds: inout Double?
    ) async throws -> Step {
        let started = CFAbsoluteTimeGetCurrent()
        let answer = await engine.call(call, arguments: arguments ?? "")
        let milliseconds = (CFAbsoluteTimeGetCurrent() - started) * 1000
        if let paid = answer.initMilliseconds {
            initMilliseconds = paid
        }
        let snapshot = try? decodeSnapshot(answer.json)
        let refusal = snapshot == nil ? decodeEngineRefusal(answer.json) : nil
        let step = Step(
            call: call,
            arguments: arguments,
            answerJSON: answer.json,
            snapshot: snapshot,
            refusal: refusal,
            milliseconds: milliseconds,
            initMilliseconds: answer.initMilliseconds
        )
        steps.append(step)
        return step
    }

    /// Encodes a scripted move as the page sends the server (J §3.4):
    /// {"action", "version", ...the action's own fields}. The values are
    /// type-bound — an action name is one of the engine's own fixed words,
    /// a ref's pieces a seat number, a pile's name, a slot index, or null —
    /// so the JSON is assembled directly, with nothing to escape.
    private static func encode(_ move: ScriptedMove, version: Int) -> String {
        var fields = ["\"action\": \"\(move.action)\"", "\"version\": \(version)"]
        switch move.fields {
        case .none:
            break
        case .index(let index):
            fields.append("\"index\": \(index)")
        case .refs(let refs):
            let list = refs.map { "[\($0.owner.literal), \($0.index.literal)]" }
                .joined(separator: ", ")
            fields.append("\"refs\": [\(list)]")
        case .rank(let rank):
            fields.append("\"rank\": \(rank.map { String($0) } ?? "null")")
        case .columns(let columns):
            if let columns {
                let list = columns.map { String($0) }.joined(separator: ", ")
                fields.append("\"columns\": [\(list)]")
            } else {
                fields.append("\"columns\": null")
            }
        }
        return "{\(fields.joined(separator: ", "))}"
    }
}
