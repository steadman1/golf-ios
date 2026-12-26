import Foundation
import GolfAPI
import GolfTestSupport

#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

/// Answers from a script, in order, and keeps every request. Out of answers, it fails as
/// a lost connection does.
actor FakeTransport: HTTPTransport {
    enum Answer: Sendable {
        case status(Int, Data = Data("{}".utf8))
        case failure(URLError.Code)
    }

    private var answers: [Answer]
    /// Standing answers by path, for tests where the order of the requests is not the point.
    private var routes: [String: Answer] = [:]
    private var heldPath: String?
    private var held: CheckedContinuation<Void, Never>?
    private(set) var requests: [URLRequest] = []

    init(_ answers: [Answer] = []) { self.answers = answers }

    func script(_ answers: Answer...) { self.answers = answers }

    func route(_ path: String, _ answer: Answer) { routes[path] = answer }

    /// Keeps the next request for this path waiting until ``release()``. Its answer is
    /// the one that stood when it was asked.
    func hold(_ path: String) { heldPath = path }
    var isHolding: Bool { held != nil }
    func release() {
        held?.resume()
        held = nil
    }

    /// The method and path of each request so far, base path left out.
    var log: [String] {
        requests.map { request in
            let path = request.url?.path.replacingOccurrences(of: "/golf/", with: "") ?? ""
            return "\(request.httpMethod ?? "") \(path)"
        }
    }

    var bodies: [Data] { requests.compactMap(\.httpBody) }

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        requests.append(request)
        let path = request.url?.path.replacingOccurrences(of: "/golf/", with: "") ?? ""
        let routed = routes[path]
        if path == heldPath {
            heldPath = nil
            await withCheckedContinuation { held = $0 }
        }
        switch routed
            ?? (answers.isEmpty ? .failure(.networkConnectionLost) : answers.removeFirst())
        {
        case .failure(let code):
            throw URLError(code)
        case .status(let status, let body):
            guard let url = request.url,
                let response = HTTPURLResponse(
                    url: url, statusCode: status, httpVersion: nil, headerFields: nil)
            else { throw URLError(.badURL) }
            return (body, response)
        }
    }
}

/// A socket the test speaks for.
final class FakeSocket: TableSocket {
    private let frames: AsyncStream<Data>
    private let input: AsyncStream<Data>.Continuation
    let sent: AsyncStream<String>
    private let output: AsyncStream<String>.Continuation

    init() {
        (frames, input) = AsyncStream.makeStream()
        (sent, output) = AsyncStream.makeStream()
    }

    func deliver(_ frame: Data) { input.yield(frame) }

    func send(_ text: String) async throws { output.yield(text) }

    func receive() async throws -> Data {
        for await frame in frames { return frame }
        throw URLError(.networkConnectionLost)
    }

    func close() {
        input.finish()
        output.finish()
    }
}

/// Hands out a new ``FakeSocket`` each time, and says so on `opened`.
final class FakeSockets: TableSocketFactory {
    let opened: AsyncStream<FakeSocket>
    private let output: AsyncStream<FakeSocket>.Continuation

    init() { (opened, output) = AsyncStream.makeStream() }

    func open(_ url: URL) -> any TableSocket {
        let socket = FakeSocket()
        output.yield(socket)
        return socket
    }
}

/// A clock that stands still until the test moves it.
final class ManualClock: Clock {
    struct Instant: InstantProtocol {
        var offset: Duration = .zero
        func advanced(by duration: Duration) -> Instant { Instant(offset: offset + duration) }
        func duration(to other: Instant) -> Duration { other.offset - offset }
        static func < (one: Instant, other: Instant) -> Bool { one.offset < other.offset }
    }

    private struct State {
        var now = Instant()
        var sleepers: [UUID: (deadline: Instant, wake: CheckedContinuation<Void, any Error>)] = [:]
    }

    private let state = Locked(State())
    let minimumResolution = Duration.zero
    var now: Instant { state.withLock { $0.now } }

    /// How long each sleeper has left, shortest first.
    var waits: [Duration] {
        state.withLock { state in
            state.sleepers.values.map { state.now.duration(to: $0.deadline) }.sorted()
        }
    }

    func sleep(until deadline: Instant, tolerance: Duration?) async throws {
        let id = UUID()
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { wake in
                let isOver = state.withLock { state in
                    if Task.isCancelled || deadline <= state.now { return true }
                    state.sleepers[id] = (deadline, wake)
                    return false
                }
                guard isOver else { return }
                wake.resume(with: Result { try Task.checkCancellation() })
            }
        } onCancel: {
            state.withLock { $0.sleepers.removeValue(forKey: id) }?.wake
                .resume(throwing: CancellationError())
        }
    }

    func advance(by duration: Duration) {
        let due = state.withLock { state in
            state.now = state.now.advanced(by: duration)
            let due = state.sleepers.filter { $0.value.deadline <= state.now }
            for id in due.keys { state.sleepers[id] = nil }
            return due.values.map(\.wake)
        }
        for wake in due { wake.resume() }
    }
}

final class Locked<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Value

    init(_ value: Value) { self.value = value }

    func withLock<Result>(_ body: (inout Value) throws -> Result) rethrows -> Result {
        lock.lock()
        defer { lock.unlock() }
        return try body(&value)
    }
}

let golfTest = "https://golf.test/golf/"

func environment(_ address: String = golfTest) throws -> APIEnvironment {
    guard let url = URL(string: address) else { throw APIError.invalidAddress }
    return try APIEnvironment(baseURL: url)
}

/// Waits for something another task does. It has no signal of its own to wait on.
func eventually(
    isolation: isolated (any Actor)? = #isolation, _ condition: () async -> Bool
) async -> Bool {
    for _ in 0..<600 {
        if await condition() { return true }
        try? await Task.sleep(for: .milliseconds(5))
    }
    return false
}
