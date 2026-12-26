import Foundation
import GolfCore
import Observation

/// Owns the session, the open table, and which page is up.
@MainActor @Observable public final class AppModel {
    public enum Launch: Equatable, Sendable {
        case connecting
        case failed(String)
        case ready
    }

    public private(set) var launch: Launch = .connecting
    public private(set) var table: TableStore?
    /// A table is being opened. Home's buttons wait.
    public private(set) var isOpening = false
    /// A leave request is in flight.
    public private(set) var isLeaving = false
    public let router = Router()
    public let session: SessionStore

    private let environment: APIEnvironment
    private let client: any APIClient
    private let sockets: any TableSocketFactory
    private let clock: any Clock<Duration>
    private let notify: (String) -> Void
    private var isActive = true
    private var isStarting = false

    public init(
        environment: APIEnvironment,
        client: any APIClient,
        sockets: any TableSocketFactory,
        storage: any DeviceStorage,
        clock: any Clock<Duration> = ContinuousClock(),
        notify: @escaping (String) -> Void
    ) {
        self.environment = environment
        self.client = client
        self.sockets = sockets
        self.clock = clock
        self.notify = notify
        self.session = SessionStore(client: client, storage: storage)
    }

    /// Opens the session the first time, and retries from a failed launch.
    public func start() async {
        guard !isStarting else { return }
        isStarting = true
        launch = .connecting
        defer { isStarting = false }
        do {
            try await session.open()
            launch = .ready
        } catch {
            if !(error is CancellationError) {
                launch = .failed((error as? APIError ?? .unreadable).message)
            }
        }
    }

    /// The app came to the front, or left it.
    public func setActive(_ active: Bool) async {
        isActive = active
        if active, !isStarting {
            switch launch {
            case .failed, .connecting:
                await start()
            case .ready:
                break
            }
        }
        await table?.setActive(active)
    }

    /// Opens a Play Solo table against Golfbot.
    public func playSolo() async {
        guard !isOpening else { return }
        isOpening = true
        defer { isOpening = false }
        do {
            let snapshot = try await client.send(.practice(as: session.player))
            try await sitDown(at: snapshot)
        } catch {
            report(error)
        }
    }

    /// Re-opens the table the session remembers the player is seated at.
    public func resumeTable() async {
        guard !isOpening, let tableID = session.tableID else { return }
        isOpening = true
        defer { isOpening = false }
        do {
            let snapshot = try await client.send(.state(tableID))
            try await sitDown(at: snapshot)
        } catch {
            if case APIError.http(let status, _) = error, status == 403 || status == 404 {
                session.stand(from: tableID)
                router.show(.home)
            }
            report(error)
        }
    }

    /// Gives up the seat and goes home. Stays when the server cannot be told.
    public func leaveTable() async {
        guard !isLeaving else { return }
        guard let current = table else {
            router.show(.home)
            return
        }
        isLeaving = true
        defer { isLeaving = false }
        if await current.leave() {
            if table === current {
                table = nil
            }
            router.show(.home)
        }
    }

    private func sitDown(at snapshot: TableSnapshot) async throws {
        if let previous = table {
            await previous.close()
        }
        let connection = try TableConnection(
            tableID: snapshot.id,
            environment: environment,
            client: client,
            sockets: sockets,
            clock: clock
        )
        let store = TableStore(
            table: snapshot,
            connection: connection,
            client: client,
            session: session,
            notify: notify,
            onSeatLost: { [weak self] in
                self?.handleSeatLost(id: snapshot.id)
            }
        )
        table = store
        router.show(.table)
        await store.setActive(isActive)
    }

    private func handleSeatLost(id: String) {
        guard let current = table, current.table.id == id else { return }
        table = nil
        router.show(.home)
        notify("This table is no longer open.")
        Task { await current.close() }
    }

    private func report(_ error: any Error) {
        guard !(error is CancellationError) else { return }
        notify((error as? APIError ?? .unreadable).message)
    }
}
