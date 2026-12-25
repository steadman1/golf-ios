import GolfCore
import Observation

/// What is going on around the player: who is here, invitations, and the queues.
///
/// The server is asked every few seconds while the app is in front. web: `pollPresence`,
/// app.js:1517, and `adoptQueue`, app.js:899
@MainActor @Observable public final class PresenceStore {
    /// web: app.js:5799-5806
    private static let step = Duration.milliseconds(500)
    private static let pace = Duration.milliseconds(5000)
    private static let pressingPace = Duration.milliseconds(1500)

    /// The last update, or `nil` before the first.
    public private(set) var presence: Presence?
    /// Where the player stands in the queues. Ahead of ``presence`` when they have just
    /// joined or left.
    public private(set) var queue = QueueStatus.off(notice: nil)
    public private(set) var counts = QueueCounts()
    /// Why the last update did not come, in words for the player. Everything else here is
    /// then as it was before.
    public private(set) var problem: String?

    private let client: any APIClient
    private let session: SessionStore
    private let clock: any Clock<Duration>
    private let notify: (String) -> Void
    private let openTable: (TableSnapshot) -> Void
    private var asking: Task<Void, Never>?
    /// The question that is waiting for its answer.
    private var polling: Task<Void, Never>?
    /// Goes up when the app leaves the front. An answer to a question from before is dropped.
    private var round = 0
    private var isEntering = false
    /// Counts the player's own comings and goings in the queues. An update asked for before
    /// the last of them does not know of it.
    private var queueChanges = 0

    /// - Parameters:
    ///   - notify: shows the player a message.
    ///   - openTable: shows the table the player was matched at. After a launch in the
    ///     middle of a match, it may be the one the app has just gone back to.
    public init(
        client: any APIClient, session: SessionStore,
        clock: any Clock<Duration> = ContinuousClock(),
        notify: @escaping (String) -> Void, openTable: @escaping (TableSnapshot) -> Void
    ) {
        self.client = client
        self.session = session
        self.clock = clock
        self.notify = notify
        self.openTable = openTable
    }

    // MARK: - Asking

    /// The app came to the front, and asks at once, or left it, and stops.
    public func setActive(_ active: Bool) {
        guard active != (asking != nil) else { return }
        guard active else {
            asking?.cancel()
            polling?.cancel()
            (asking, polling) = (nil, nil)
            round += 1
            return
        }
        startPolling()
        // Holds the store only between two steps, so it ends when nobody else does.
        asking = Task { [weak self, clock] in
            var waited = Duration.zero
            while (try? await clock.sleep(for: Self.step)) != nil {
                waited += Self.step
                guard let pace = self?.currentPace else { return }
                guard waited >= pace else { continue }
                waited = .zero
                // Not waited for: a slow answer does not hold up the next question.
                self?.startPolling()
            }
        }
    }

    private var currentPace: Duration {
        queue.isActive || presence?.isAwaitingOthers == true ? Self.pressingPace : Self.pace
    }

    /// Asks once, or waits for the answer already on its way.
    public func poll() async {
        await startPolling()?.value
    }

    /// Asks after everything up to now.
    private func pollAfresh() async {
        await polling?.value
        await poll()
    }

    @discardableResult
    private func startPolling() -> Task<Void, Never>? {
        if let polling { return polling }
        guard session.session != nil else { return nil }
        let round = round
        let task = Task { [weak self] in
            await self?.ask(in: round)
            return
        }
        polling = task
        return task
    }

    private func ask(in round: Int) async {
        defer { if round == self.round { polling = nil } }
        let (asked, player) = (queueChanges, session.player)
        do {
            let next = try await client.send(.presence(as: player, visible: true))
            guard round == self.round else { return }
            problem = nil
            presence = next
            // An account's name may have been changed on another device. This is not news of
            // it if the name was changed here meanwhile.
            if session.session?.account != nil, session.player == player,
                let name = next.username, name != player.username
            {
                session.take(name: name)
            }
            if let notice = next.challenges.notice { notify(notice) }
            guard asked == queueChanges else { return }
            (queue, counts) = (next.queue, next.counts)
            if let notice = queue.notice { notify(notice) }
            await attempt { try await enterMatch() }
        } catch {
            guard round == self.round, !(error is CancellationError) else { return }
            problem = Self.words(for: error)
        }
    }

    // MARK: - What the player does

    @discardableResult
    public func join(_ mode: QueueMode) async -> Bool {
        await attempt {
            adopt(try await client.send(.joinQueue(mode, as: session.player)))
            try await enterMatch()
        }
    }

    /// Leaves the queue: gone from it on screen at once, and then on the server.
    @discardableResult
    public func leave() async -> Bool {
        if let mode = queue.mode { counts[mode] -= 1 }
        queue = .off(notice: nil)
        queueChanges += 1
        let left = await attempt { adopt(try await client.send(.leaveQueue)) }
        // Still in it after all, perhaps: the server says how things stand.
        if !left { await pollAfresh() }
        return left
    }

    /// Accepts the match that was found, or declines it.
    @discardableResult
    public func answer(accept: Bool) async -> Bool {
        guard case .offer(let offer) = queue else {
            notify("That queue offer is no longer available.")
            return false
        }
        let answered = await attempt {
            adopt(
                try await client.send(
                    .answerOffer(offer.id, accept: accept, as: session.player)))
            try await enterMatch()
        }
        if !answered { await pollAfresh() }
        return answered
    }

    /// Runs something the player asked for, and tells them when it does not work.
    @discardableResult
    private func attempt(_ action: () async throws -> Void) async -> Bool {
        do {
            try await action()
            return true
        } catch {
            if !(error is CancellationError) { notify(Self.words(for: error)) }
            return false
        }
    }

    private func adopt(_ answer: QueueAnswer) {
        queueChanges += 1
        queue = answer.status
        if let counts = answer.counts { self.counts = counts }
    }

    private static func words(for error: any Error) -> String {
        (error as? APIError ?? .unreadable).message
    }

    /// Sits the player down at the table they were matched at. web: `enterQueueMatch`,
    /// app.js:1343
    ///
    /// Having the seat is not enough to skip this: a session refreshed when the app comes
    /// back names the new table before the player has seen it.
    private func enterMatch() async throws {
        guard case .matched(let tableID) = queue, !isEntering,
            tableID != session.openedTableID, tableID != session.leftTableID
        else { return }
        isEntering = true
        defer { isEntering = false }
        let table = try await client.send(.enterMatch)
        queue = .off(notice: nil)
        session.sit(at: table.id)
        openTable(table)
        notify(table.info.matchGreeting)
    }
}

extension TableInfo {
    /// Said on sitting down at a table from a queue. web: app.js:1352
    public var matchGreeting: String {
        switch limitedMode {
        case .ruleBonanza: "Rule Bonanza · every rule is in play."
        case .fogOfWar:
            "Fog of War · your opponent's cards stay hidden until the game ends."
        default:
            if ruleDraft {
                "Rule Draft · draft your rules before each game."
            } else if quick {
                "Quick Play · casual games, one after another. Leave whenever you like."
            } else {
                "Classic match · 5 games, lowest total score."
            }
        }
    }
}
