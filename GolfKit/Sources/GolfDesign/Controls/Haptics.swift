import Foundation
import SwiftUI
import os

#if os(iOS)
    import CoreHaptics
#endif

// M0 Task 13 — the haptics seam (DESIGN §11.5; O8; §14.8). The web's haptic
// kinds live in `HAPTIC_PATTERNS` (ui.js:562-573) — on/off milliseconds — and
// on iOS the web rides them through invisible native switches whose system
// tick is the tap (ui.js:556-561). Natively the live implementation plays
// Core Haptics patterns at the web's rhythm; every sticker button plays `tap`
// (DESIGN §11.5). `Haptics` is a protocol at the module boundary where a fake
// is needed for tests (§14.8); the no-op covers macOS and the graceful silence
// when the hardware has no engine.

/// The controls' haptic surface — one method per kind M0 needs (DESIGN §11.5).
///
/// The web's full pattern table (ui.js:562-573) carries ten kinds plus the two
/// flurries; M0's controls need `tap` (every sticker button — DESIGN §11.5)
/// and the selection tick. The remaining kinds land with the features that
/// play them (the table, the puzzle's level bar, the deal).
public protocol Haptics: Sendable {
    /// The `tap` kind — the web's 8 ms tick (`HAPTIC_PATTERNS.tap: 8`,
    /// ui.js:563). Every sticker button plays it on activation.
    /// web: ui.js:563 (tap: 8)
    func tap()

    /// The selection tick — the system's switch tick the web's iOS buttons
    /// ride (ui.js:556-561), for controls that change a value under the
    /// finger.
    func selection()
}

/// The no-op implementation: macOS (no Core Haptics there), the Simulator's
/// graceful silence, and anything that simply has nothing to play. Calling it
/// anywhere is safe and silent (§14.17's print/NSLog ban is lint-enforced;
/// this type logs nothing at all).
public struct NoopHaptics: Haptics {
    /// Creates the no-op.
    public init() {}

    public func tap() {}

    public func selection() {}
}

#if os(iOS)
    /// The live player (DESIGN §11.5; O8): Core Haptics patterns at the web's
    /// rhythm. When the hardware has no haptic engine — the Simulator, an
    /// iPhone without a Taptic Engine — every call degrades to silence: safe,
    /// graceful, never a crash
    /// (CHHapticEngine.capabilitiesForHardware().supportsHaptics).
    ///
    /// The web's Vibration API patterns are on/off milliseconds with no
    /// intensity, so the intensity/sharpness below are this port's native
    /// tuning of a light tick (ui.js:556-561). The `UIImpactFeedbackGenerator`
    /// fallback DESIGN §11.5 names is deliberately not used: the UIKit
    /// feedback generators are `@MainActor`-isolated under Swift 6's strict
    /// concurrency — calling them from this nonisolated `Sendable` seam would
    /// force `@MainActor` isolation (or a main-actor hop) onto the whole
    /// protocol — and they ride the very same Taptic Engine, so where
    /// `supportsHaptics` is false they are equally silent: the fallback would
    /// add Swift 6 friction without adding a single haptic. The ledger records
    /// the ruling; O8's intent — the distinct patterns at the web's rhythm —
    /// is what Core Haptics delivers here.
    ///
    /// `@unchecked Sendable` — DESIGN §14.3's proof obligation: the only state
    /// is `engine`, immutable after `init` (built once, gated by the hardware
    /// capability); `CHHapticEngine` is shared only to play patterns, which it
    /// serialises internally.
    public final class CoreHapticsFeedback: Haptics, @unchecked Sendable {
        /// The haptics logger — one category for the seam (§14.17).
        private static let logger = Logger(subsystem: "dev.sleptsov.golf", category: "Haptics")

        /// The live engine, built and started once — nil when the hardware has
        /// no haptic engine (the Simulator, an iPhone without a Taptic Engine)
        /// or the engine refuses to start; every play then degrades to silence.
        private let engine: CHHapticEngine?

        /// The web's `tap` rhythm: 8 ms on (ui.js:563). Core Haptics events
        /// carry no duration of their own for a tick, so the rhythm is a
        /// continuous event of the web's length; the intensity/sharpness are
        /// the native tuning of a light tick.
        private static let tapDurationSeconds: Double = 0.008
        private static let tapIntensity: Float = 0.6
        private static let tapSharpness: Float = 0.5

        /// The selection tick's native tuning — a sharper, shorter transient
        /// than the tap (the system's switch tick, ui.js:556-561).
        private static let selectionIntensity: Float = 0.5
        private static let selectionSharpness: Float = 0.9

        /// Creates the player. The hardware capability is checked once — it
        /// cannot change while the process lives.
        public init() {
            guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else {
                engine = nil
                return
            }
            do {
                let engine = try CHHapticEngine()
                try engine.start()
                self.engine = engine
            } catch {
                Self.logger.debug(
                    "haptic engine unavailable: \(error.localizedDescription, privacy: .private)")
                engine = nil
            }
        }

        public func tap() {
            // The web's 8 ms tick as one continuous event at the web's length
            // (ui.js:563), tuned to a light native tick.
            play(
                CHHapticEvent(
                    eventType: .hapticContinuous,
                    parameters: [
                        CHHapticEventParameter(
                            parameterID: .hapticIntensity, value: Self.tapIntensity),
                        CHHapticEventParameter(
                            parameterID: .hapticSharpness, value: Self.tapSharpness),
                    ],
                    relativeTime: 0,
                    duration: Self.tapDurationSeconds))
        }

        public func selection() {
            // The selection tick — a sharp transient, the native rendering of
            // the system's switch tick the web's iOS buttons produce through
            // their invisible native switches (ui.js:556-561).
            play(
                CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        CHHapticEventParameter(
                            parameterID: .hapticIntensity, value: Self.selectionIntensity),
                        CHHapticEventParameter(
                            parameterID: .hapticSharpness, value: Self.selectionSharpness),
                    ],
                    relativeTime: 0))
        }

        /// Plays one event on a live engine; on any failure — no engine, or the
        /// engine stopped under us — logs at debug level (a failed haptic is
        /// not a player-facing error, §14.16-17) and stays silent.
        private func play(_ event: CHHapticEvent) {
            guard let engine else { return }
            do {
                let pattern = try CHHapticPattern(events: [event], parameters: [])
                let player = try engine.makePlayer(with: pattern)
                try player.start(atTime: CHHapticTimeImmediate)
            } catch {
                Self.logger.debug(
                    "haptic pattern failed: \(error.localizedDescription, privacy: .private)")
            }
        }
    }
#endif

// MARK: - The environment seam

/// The environment key carrying the active `Haptics` (DESIGN §11.5; §14.8).
public struct HapticsKey: EnvironmentKey {
    #if os(iOS)
        /// iOS: the Core Haptics player — graceful silence where the hardware
        /// has no engine (the Simulator).
        public static let defaultValue: any Haptics = CoreHapticsFeedback()
    #else
        /// Every other platform: nothing to play (DESIGN §11.5's `#if os(iOS)`
        /// seam; the package compiles for macOS so `swift test` runs anywhere).
        public static let defaultValue: any Haptics = NoopHaptics()
    #endif
}

extension EnvironmentValues {
    /// The active haptics — the controls' tap/selection surface (DESIGN §11.5).
    public var haptics: any Haptics {
        get { self[HapticsKey.self] }
        set { self[HapticsKey.self] = newValue }
    }
}

extension View {
    /// Sets the active haptics for this subtree — tests inject a fake (§14.8).
    ///
    /// - Parameter haptics: the haptics to wear.
    /// - Returns: a view wearing `haptics`.
    public func golfHaptics(_ haptics: any Haptics) -> some View {
        environment(\.haptics, haptics)
    }
}
