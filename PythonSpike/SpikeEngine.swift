import Foundation

/// The queue state a SerialThread's dedicated thread runs against: blocks in,
/// blocks out, one at a time; `stop` ends the loop. @unchecked Sendable, with
/// proof: every mutable member is guarded by `lock` (and the semaphore hands
/// blocks over one at a time), and the only code that ever runs a block is
/// the dedicated thread itself (§14.3).
private final class Mailbox: @unchecked Sendable {
    private let lock = NSLock()
    private var pending: [@Sendable () -> Void] = []
    private var stopped = false
    private let wake = DispatchSemaphore(value: 0)

    func append(_ block: @escaping @Sendable () -> Void) {
        lock.lock()
        pending.append(block)
        lock.unlock()
        wake.signal()
    }

    func stop() {
        lock.lock()
        stopped = true
        lock.unlock()
        wake.signal()
    }

    func nextTask() -> (@Sendable () -> Void)? {
        wake.wait()
        lock.lock()
        defer { lock.unlock() }
        guard !stopped else { return nil }
        return pending.isEmpty ? nil : pending.removeFirst()
    }
}

/// A serial executor pinned to one dedicated thread (§6.7): blocks run FIFO,
/// one at a time, on `thread` — never the main thread, never two at once.
/// The thread sleeps on a semaphore between blocks and exits when the engine
/// is released (deinit stops the mailbox; a block already running finishes
/// first — deinit cannot run while a block holds a reference to the executor).
///
/// @unchecked Sendable, with proof: `mailbox` is queue state guarded by its
/// own lock (§14.3's proof above), and `thread` is created, named and started
/// in init and never referenced again — holding it is all that keeps the
/// thread alive; nothing reads or mutates it from outside init.
final class SerialThread: @unchecked Sendable {
    private let thread: Thread
    private let mailbox: Mailbox

    init(name: String, qualityOfService: QualityOfService) {
        // The mailbox is a local first: the thread closure captures it weakly
        // and never touches `self`, which Swift forbids mid-init anyway.
        let mailbox = Mailbox()
        let thread = Thread { [weak mailbox] in
            while let task = mailbox?.nextTask() {
                task()
            }
        }
        thread.name = name
        thread.qualityOfService = qualityOfService
        self.mailbox = mailbox
        self.thread = thread
        thread.start()
    }

    /// Enqueue a block; it runs on the dedicated thread, in order.
    func async(_ block: @escaping @Sendable () -> Void) {
        mailbox.append(block)
    }

    deinit {
        mailbox.stop()
    }
}

/// The spike's engine: the CPython shim (SpikeShim.h) behind a Swift face,
/// pinned to a dedicated thread (§6.7 — CPython lives off the main thread;
/// the GIL belongs to the interpreter). Lazy by design (DESIGN §6.7):
/// `init()` starts no interpreter — the first call pays for `spike_init()`,
/// and `Answer.initMilliseconds` records what that cost, so launch time and
/// first-call time stay distinguishable (the spike measures both, §17-M0).
///
/// Calls run on `worker`, in order. The shim takes the GIL for each call's
/// duration, so it is safe from any thread (SpikeShim.h) — the dedicated
/// thread is the spike's own discipline: one interpreter, one thread that
/// owns it, never the main thread.
final class SpikeEngine: Sendable {
    /// The plan's four entry points (§6.7's thirteen; the spike's four).
    enum Call: Sendable {
        case start
        case act
        case botMove
        case state
    }

    /// What one call answered: the engine's JSON string — a snapshot, or the
    /// engine's own {"error", "status"} refusal (§6.7's failure policy; the
    /// shim never crashes and never returns NULL) — plus the lazy-init cost
    /// in milliseconds when this call was the first, nil afterwards.
    struct Answer: Sendable {
        let json: String
        let initMilliseconds: Double?
    }

    private let worker = SerialThread(
        name: "dev.sleptsov.golf.spike.python",
        qualityOfService: .userInitiated
    )

    /// The lazy-init state. @unchecked Sendable, with proof: only blocks
    /// handed to `worker` ever touch it, and SerialThread runs them one at a
    /// time on its dedicated thread — the guarantee a lock would give, for
    /// state that never leaves the worker (§14.3).
    private final class State: @unchecked Sendable {
        var initialized = false
        var initMilliseconds: Double?
    }

    private let state = State()

    /// Runs one engine call, lazily initializing the interpreter on the
    /// first. Never throws: the shim's contract is a JSON string out, errors
    /// included (SpikeShim.h) — the fallback below stands in for a contract
    /// violation that cannot happen, and a Python error inside the engine
    /// arrives as the engine's own error JSON, not as a Swift error.
    func call(_ call: Call, arguments: String = "") async -> Answer {
        await withCheckedContinuation { continuation in
            worker.async { [state] in
                var initMilliseconds: Double?
                if !state.initialized {
                    let started = CFAbsoluteTimeGetCurrent()
                    _ = spike_init()
                    initMilliseconds = (CFAbsoluteTimeGetCurrent() - started) * 1000
                    state.initialized = true
                    state.initMilliseconds = initMilliseconds
                }
                let raw = arguments.withCString { pointer -> UnsafePointer<CChar>? in
                    switch call {
                    case .start: return spike_start(pointer)
                    case .act: return spike_act(pointer)
                    case .botMove: return spike_bot_move(pointer)
                    case .state: return spike_state(pointer)
                    }
                }
                let json: String
                if let raw {
                    json = String(cString: raw)
                    spike_free_string(raw)
                } else {
                    json = #"{"error": "The shim returned no answer.", "status": 500}"#
                }
                continuation.resume(
                    returning: Answer(json: json, initMilliseconds: initMilliseconds)
                )
            }
        }
    }
}
