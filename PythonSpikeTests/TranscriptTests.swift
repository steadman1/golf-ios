import Foundation
import Testing

@testable import PythonSpike

/// The M0 spike's transcript (the plan's Task 3; DESIGN §6.7, §17-M0): the
/// load pattern of GolfBot's tests/test_offline_table.py — the web CI's
/// witness — through the spike's shim and the PEP 730 XCFramework: start a
/// Solo game, play it with scripted moves and Golfbot's own until the round
/// is over, then read the table as it stands. The same transcript runs on
/// the simulator and, when a device is paired, on a device (the plan's
/// Task 3 Step 3 — the device rows wait in PARITY.md until one is).
///
/// The deal itself is the engine's (its own random seed, as on the web);
/// the player's moves are the scripted ones in Transcript.swift, and
/// Golfbot's the engine's own. What the transcript witnesses is the shape
/// and the progression, not one particular deal: the same invariants the
/// web's test asserts (phase progression, the pile shrinking, the bot
/// answering, the version moving on). The witness is one run, read in
/// order; each `assert…` below is one aspect of it.
@Test func testOfflineTableTranscript() async throws {
    let engine = SpikeEngine()
    let transcript = try await OfflineTableTranscript.run(engine: engine)
    try assertTheDealIsASoloTable(transcript)
    try assertTheRoundPlaysToItsEnd(transcript)
    try assertTheVersionMovesOn(transcript)
    try assertTheStateAndTheTimings(transcript)
    try await assertTheFailurePolicyAndTheRunGoesOn(engine: engine, transcript)
}

/// The deal: start answers a Solo table, as the web test's start does.
private func assertTheDealIsASoloTable(_ transcript: OfflineTableTranscript.Result) throws {
    let start = try #require(transcript.steps.first?.snapshot, "start answers a snapshot")
    #expect(start.id.hasPrefix("offline-"), "the table is an offline table (offline_table.PREFIX)")
    #expect(start.status == "playing", "Play solo deals straight into a game")
    #expect(start.offline, "the snapshot says it is offline")
    #expect(start.solo, "it is a Solo table")
    #expect(start.practice, "Play solo's run is a practice run")
    #expect(start.houseRules, "dealt on House rules")
    #expect(start.names == ["Spence", "Golfbot"], "the player sits across from Golfbot")
    #expect(start.viewer == 0, "the player is the viewer")
    #expect(
        start.patch == "1.7.0",
        "the engine's patch stamp is the pin's (WEB_COMMIT; patches.py)")
    #expect(start.game.phase == "setup", "a fresh deal opens in setup")
    #expect(start.connected == [true, true], "both seats are connected")
    #expect(start.game.scores == [0, 0], "nobody has scored yet")
    #expect(start.handSizes == [6, 6], "each hand is dealt its six slots")
    #expect(start.visibleCounts == [0, 0], "the opening cards lie face down until flipped")
}

/// The round plays to its end: the game progresses, the pile shrinks, the
/// hands keep their size, and Golfbot answers every turn it is given.
private func assertTheRoundPlaysToItsEnd(_ transcript: OfflineTableTranscript.Result) throws {
    #expect(transcript.played.status == "round_over", "the round is over")
    #expect(transcript.played.game.phase == "over", "the game is over")
    #expect(transcript.playerMoves > 0, "the player made scripted moves")
    #expect(transcript.botMoves > 0, "Golfbot answered")
    #expect(
        transcript.phases.count >= 3,
        "the table went through several phases: \(transcript.phases)")
    #expect(transcript.phases.first == "setup", "the round opened in setup")
    #expect(transcript.phases.last == "over", "the round ended in over")

    // (the draw pile is consumed as the round goes on — the deck state
    //  shrinks; the hands themselves keep their six slots, as dealt)
    let firstDraw = try #require(transcript.drawCounts.first, "the opening draw count is recorded")
    let lastDraw = try #require(transcript.drawCounts.last, "the final draw count is recorded")
    #expect(
        lastDraw < firstDraw,
        "the draw pile shrinks as the round goes on (\(firstDraw) -> \(lastDraw))")
    for step in transcript.steps {
        guard let snapshot = step.snapshot else { continue }
        #expect(snapshot.handSizes == [6, 6], "each hand keeps its six slots throughout")
    }

    // -- Golfbot answers: every bot_move carries its reaction, as the engine defines it
    let botSteps = transcript.steps.filter { $0.call == .botMove }
    #expect(!botSteps.isEmpty, "Golfbot was given the move")
    for step in botSteps {
        #expect(step.snapshot != nil, "Golfbot's move answers a snapshot")
        #expect(
            step.answerJSON.contains("\"reaction\""),
            "the answer carries its reaction (bot_move's own shape)")
    }
}

/// Every successful call moves the table on (the web test's version witness).
private func assertTheVersionMovesOn(_ transcript: OfflineTableTranscript.Result) throws {
    // state() reads the table without moving it, so it repeats the last
    // move's version (checked in the next witness); a 422 refusal answers no
    // snapshot and is skipped here, as the web's loop absorbs it.
    let moveVersions = transcript.steps
        .filter { $0.call != .state }
        .compactMap { $0.snapshot?.version }
    #expect(moveVersions.count >= 2, "the transcript made several moves")
    for (previous, next) in zip(moveVersions, moveVersions.dropFirst()) {
        #expect(next > previous, "the version moves on with every move (\(previous) -> \(next))")
    }
}

/// The table as it stands agrees with the last move, and the spike's
/// timings were recorded.
private func assertTheStateAndTheTimings(_ transcript: OfflineTableTranscript.Result) throws {
    let state = try #require(
        transcript.steps.last?.snapshot, "state answers the table as it stands")
    #expect(transcript.steps.last?.call == .state, "the transcript ends at state")
    #expect(state.id == transcript.steps.first?.snapshot?.id, "the same table throughout")
    #expect(state.version == transcript.played.version, "state and the last move agree")
    #expect(
        state.game.scores == transcript.played.game.scores,
        "the scores stand as the round left them")
    #expect(state.round == 1, "the first game of the run")

    // The lazy init's cost is recorded on the transcript's first engine
    // call; in a shared test process the interpreter may already be up (an
    // earlier test paid for it), so this is that no-op's cost — the real
    // cold-start cost is Task 4's fresh-process measurement, not this suite's.
    #expect(transcript.totalMilliseconds > 0, "the transcript was timed")
    for step in transcript.steps {
        #expect(step.milliseconds >= 0, "every step carries its own cost")
    }
    #expect(
        transcript.initMilliseconds != nil,
        "the first call records the init cost (or its no-op)")
}

/// The §6.7 failure policy and the run's continuation: a malformed act and
/// a stale version are the engine's error JSON (never a crash), and
/// next_round deals the next game at the same table.
private func assertTheFailurePolicyAndTheRunGoesOn(
    engine: SpikeEngine, _ transcript: OfflineTableTranscript.Result
) async throws {
    // (a malformed act is the engine's error JSON, never a crash — the web's
    //  table-error words)
    let malformed = await engine.call(.act, arguments: "{not json")
    let malformedRefusal = try #require(
        decodeEngineRefusal(malformed.json), "the engine answers the engine's own error shape")
    #expect(malformedRefusal.status == 422, "refused as the server would (422)")
    #expect(!malformedRefusal.error.isEmpty, "with the engine's error words")

    // (a stale version is refused the same way — the web test's stale check)
    let staleVersion = transcript.final.version + 5
    let stale = await engine.call(
        .act, arguments: #"{"action": "flip", "index": 0, "version": \#(staleVersion)}"#
    )
    let staleRefusal = try #require(decodeEngineRefusal(stale.json), "the refusal decodes")
    #expect(staleRefusal.status == 409, "a stale version is refused with a 409")
    #expect(
        staleRefusal.error == "The table changed. Please try your action again.",
        "with the server's own words (server.py's stale-version answer)")

    // (the run goes on: next_round deals the next game at the same table —
    //  Play solo's open-ended run, as the web test's again does)
    let next = await engine.call(
        .act, arguments: #"{"action": "next_round", "version": \#(transcript.final.version)}"#
    )
    let nextSnapshot = try decodeSnapshot(next.json)  // (throws if next_round did not deal again)
    #expect(nextSnapshot.status == "playing", "the run goes on")
    #expect(nextSnapshot.round == 2, "the second game of the run")
    #expect(nextSnapshot.game.phase == "setup", "dealt fresh")
    #expect(nextSnapshot.game.scores == [0, 0], "the new game starts level")
}
