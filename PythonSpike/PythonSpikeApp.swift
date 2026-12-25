import SwiftUI

/// The M0 CPython spike's screen (the spike plan's Task 2; DESIGN §17-M0):
/// one button per engine call the spike needs — Start, Act, Bot Move, State —
/// plus a deliberately malformed Act (the §6.7 failure policy's witness: the
/// engine's error JSON, never a crash), and the last answer on screen with
/// the lazy-init timing beside it (launch-vs-first-call, measured separately).
///
/// Not shipped: a throwaway target kept for regression (the plan's framing).
@main
struct PythonSpikeApp: App {
    /// The spike's engine: one instance, created with the app — `init()`
    /// starts no interpreter (lazy, §6.7); the first button pays for it.
    private let engine = SpikeEngine()

    var body: some Scene {
        WindowGroup {
            SpikeRootView(engine: engine)
        }
    }
}

/// The spike's controls and readout.
struct SpikeRootView: View {
    let engine: SpikeEngine

    @State private var answer: SpikeEngine.Answer?
    @State private var busy = false
    @State private var arguments =
        #"{"username": "Spence", "avatar": "", "deck": {"5D": "ripped-5d"}}"#

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                TextField("call arguments (JSON)", text: $arguments, axis: .vertical)
                    .font(.system(.caption, design: .monospaced))
                    .lineLimit(2...4)
                    .textFieldStyle(.roundedBorder)

                VStack(spacing: 8) {
                    button("Start", systemImage: "square.and.arrow.down") {
                        run(.start, arguments: arguments)
                    }
                    button("Act", systemImage: "hand.tap") {
                        run(.act, arguments: arguments)
                    }
                    button("Bot Move", systemImage: "cpu") {
                        run(.botMove)
                    }
                    button("State", systemImage: "doc.text.magnifyingglass") {
                        run(.state)
                    }
                    button("Malformed Act", systemImage: "exclamationmark.triangle", tint: .red) {
                        run(.act, arguments: "{not json")
                    }
                }

                if let answer {
                    timingLine(for: answer)
                    ScrollView {
                        Text(answer.json)
                            .font(.system(.caption, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                    .background(.quaternary.opacity(0.3), in: RoundedRectangle(cornerRadius: 8))
                } else {
                    Spacer()
                    Text("No call yet — the first button initializes the interpreter (§6.7).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
            }
            .padding()
            .navigationTitle("Python Spike")
            .navigationBarTitleDisplayMode(.inline)
            // The plan's Task 2 UI: "Malformed Act (or auto-smoke arg)" —
            // `-smoke` on the launch arguments runs Start once on appear, so
            // a simulator screenshot of that run is the witness that the
            // interpreter came up and the engine answered (§17-M0).
            .onAppear {
                if ProcessInfo.processInfo.arguments.contains("-smoke") {
                    run(.start, arguments: arguments)
                }
                // The Task 4 measurement mode: `-measure` records the
                // cold-start and memory numbers to a file (SpikeMeasurement).
                SpikeMeasurement.maybeRun(engine: engine)
            }
        }
    }

    private func button(
        _ title: String,
        systemImage: String,
        tint: Color? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .tint(tint)
        .disabled(busy)
    }

    private func run(_ call: SpikeEngine.Call, arguments: String = "") {
        busy = true
        Task {
            let result = await engine.call(call, arguments: arguments)
            answer = result
            busy = false
        }
    }

    @ViewBuilder
    private func timingLine(for answer: SpikeEngine.Answer) -> some View {
        if let milliseconds = answer.initMilliseconds {
            Text(
                String(format: "lazy interpreter init: %.0f ms (this first call)", milliseconds)
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        } else {
            Text("interpreter already initialized")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

#Preview {
    SpikeRootView(engine: SpikeEngine())
}
