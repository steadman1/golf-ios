import Darwin
import Foundation

/// The Task 4 measurement mode (the spike plan's Task 4; DESIGN §17-M0, §18):
/// launched with `-measure`, the app records the cold-start and memory numbers
/// the M0 spike exists for, to a JSON file in its Documents directory, which
/// the harness reads back with `xcrun simctl get_app_container`. Nothing here
/// ships: the spike app is a throwaway measurement target (the plan's framing),
/// and the mode changes only what happens under `-measure`.
///
/// Methods, recorded beside every number in PARITY.md:
/// - launch → first frame: the harness's wall clock around `simctl launch`
///   (the dyld-inclusive number, including the 12.1 MB Python.framework the
///   app binary links directly). The app records `firstFrameEpoch` at its
///   first onAppear and `appStartEpoch` from a C constructor — the earliest
///   app code, after dyld has loaded the frameworks — so the app-code share
///   is `firstFrameEpoch - appStartEpoch`, and the dyld share is the rest.
/// - spike_init / first start / first decode / warm calls: timed in the app
///   with CFAbsoluteTimeGetCurrent around each step. spike_init is called
///   directly first, so its cost stands apart from the first engine call's
///   (the lazy path pays this same cost on the first call).
/// - memory: phys_footprint via task_vm_info — what iOS charges against the
///   app's memory limit — sampled at each stage. Steady = after the transcript;
///   peak = the largest sample (the workload's memory grows with the game, so
///   steady sits near the peak; a continuous peak via Instruments' Allocations
///   is the device-run refinement).
@MainActor
enum SpikeMeasurement {
    private static var hasRun = false

    /// Runs the measurement once, if launched with `-measure`. Called from the
    /// spike's first onAppear — the first frame, the interpreter still lazy
    /// (§6.7: launch is untouched; the first engine call pays for init).
    static func maybeRun(engine: SpikeEngine) {
        guard ProcessInfo.processInfo.arguments.contains("-measure"), !hasRun else { return }
        hasRun = true
        Task { await run(engine: engine) }
    }

    private static func run(engine: SpikeEngine) async {
        var results: [String: Any] = [:]
        let firstFrame = Date().timeIntervalSince1970
        results["firstFrameEpoch"] = firstFrame
        let appStart = spike_measure_app_start_epoch()
        if appStart > 0 {
            results["appStartEpoch"] = appStart
            results["appCodeToFirstFrameMilliseconds"] = (firstFrame - appStart) * 1000
        }

        var footprint = physFootprintBytes()
        results["physFootprintLaunchBytes"] = Double(footprint)

        // (spike_init — Py_InitializeFromConfig + bundle extract + import
        //  offline_table — timed apart from the first engine call)
        let initStart = CFAbsoluteTimeGetCurrent()
        _ = spike_init()
        results["spikeInitMilliseconds"] = (CFAbsoluteTimeGetCurrent() - initStart) * 1000
        footprint = physFootprintBytes()
        results["physFootprintAfterInitBytes"] = Double(footprint)
        var peak = footprint

        // (the first start engine call, and the first snapshot decode)
        let startMoment = CFAbsoluteTimeGetCurrent()
        let startAnswer = await engine.call(.start, arguments: OfflineTableTranscript.who)
        results["firstStartMilliseconds"] = (CFAbsoluteTimeGetCurrent() - startMoment) * 1000
        let decodeMoment = CFAbsoluteTimeGetCurrent()
        _ = try? decodeSnapshot(startAnswer.json)
        results["firstDecodeMilliseconds"] = (CFAbsoluteTimeGetCurrent() - decodeMoment) * 1000
        footprint = physFootprintBytes()
        results["physFootprintAfterStartBytes"] = Double(footprint)
        peak = max(peak, footprint)

        // (the Task 3 transcript: start → scripted act / bot_move → state —
        //  the workload whose steady footprint Task 4 records)
        let transcriptMoment = CFAbsoluteTimeGetCurrent()
        if let transcript = try? await OfflineTableTranscript.run(engine: engine) {
            results["transcriptTotalMilliseconds"] =
                (CFAbsoluteTimeGetCurrent() - transcriptMoment) * 1000
            results["transcriptBotMoves"] = transcript.botMoves
            results["transcriptPlayerMoves"] = transcript.playerMoves
            results["warmBotMoveMilliseconds"] =
                transcript.steps.filter { $0.call == .botMove }.map(\.milliseconds)
            results["warmActMilliseconds"] =
                transcript.steps.filter { $0.call == .act }.map(\.milliseconds)
        }
        footprint = physFootprintBytes()
        results["physFootprintSteadyBytes"] = Double(footprint)
        peak = max(peak, footprint)
        results["physFootprintPeakBytes"] = Double(peak)

        results["device"] = "iOS Simulator (iPhone 18 Pro)"
        results["configuration"] = "Release"
        write(results)
    }

    private static func write(_ results: [String: Any]) {
        guard let folder = documentsFolder() else { return }
        guard
            let data = try? JSONSerialization.data(
                withJSONObject: results, options: .prettyPrinted)
        else { return }
        try? data.write(to: folder.appendingPathComponent("spike-measurements.json"))
    }

    private static func documentsFolder() -> URL? {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
    }
}

/// The process's physical footprint — what iOS charges against the app's
/// memory limit (task_vm_info's phys_footprint), in bytes.
private func physFootprintBytes() -> UInt64 {
    var info = task_vm_info()
    var count = mach_msg_type_number_t(
        MemoryLayout<task_vm_info>.size / MemoryLayout<integer_t>.size)
    let result = withUnsafeMutablePointer(to: &info) { pointer -> kern_return_t in
        pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
            task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), rebound, &count)
        }
    }
    return result == KERN_SUCCESS ? info.phys_footprint : 0
}
