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
    private var isPolling = false
    private var isEntering = false
    /// Counts the player's own comings and goings in the queues. An update asked for before
    /// the last of them does not know of it.
    private var queueChanges = 0

    /// - Parameters:
    ///   - notify: shows the player a message.
    ///   - openTable: shows the table the player was matched at.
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
        asking?.cancel()
        asking = active ? Task { [weak self, clock] in await Self.ask(for: self, by: clock) } : nil
    }

    private static func ask(for store: PresenceStore?, by clock: any Clock<Duration>) async {
        weak let kept = store
        Task { await kept?.poll() }
        var waited = Duration.zero
        while (try? await clock.sleep(for: step)) != nil {
            waited += step
            guard let store = kept else { return }
            guard waited >= (store.isPressing ? pressingPace : pace) else { continue }
            waited = .zero
            // Not waited for: a slow answer does not hold up the next question.
            Task { await store.poll() }
        }
    }

    private var isPressing: Bool { queue.isActive || presence?.isAwaitingOthers == true }

    /// Asks once. Does nothing while an answer is still on its way.
    public func poll() async {
        guard !isPolling, session.session != nil else { return }
        isPolling = true
        defer { isPolling = false }
        let asked = queueChanges
        do {
            let next = try await client.send(.presence(as: session.player, visible: true))
            problem = nil
            presence = next
            // An account's name may have been changed on another device.
            if session.session?.account != nil, let name = next.username,
                name != session.player.username
            {
                session.rename(name)
            }
            if let notice = next.challenges.notice { notify(notice) }
            guard asked == queueChanges else { return }
            (queue, counts) = (next.queue, next.counts)
            if let notice = queue.notice { notify(notice) }
            try await enterMatch()
        } catch is CancellationError {
        } catch {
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
        if !left { await poll() }
        return left
    }

    /// Accepts the match that was found, or declines it.
    @discardableResult
    public func answer(accept: Bool) async -> Bool {
        guard case .offer(let offer) = queue else { return false }
        return await attempt {
            adopt(
                try await client.send(
                    .answerOffer(offer.id, accept: accept, as: session.player)))
            try await enterMatch()
        }
    }

    /// Runs something the player asked for, and tells them when it does not work.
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
    private func enterMatch() async throws {
        guard case .matched(let tableID) = queue, tableID != session.tableID, !isEntering else {
            return
        }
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
