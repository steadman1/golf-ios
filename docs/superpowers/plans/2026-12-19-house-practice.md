# B · Complete House Practice implementation plan

> Apply the [roadmap verification contract](2026-12-19-ios-port.md#working-agreement-and-verification). P: unit. UI: unit + ios. Accept scoped outcomes on the current snapshot after independent review. Use TDD for development only. Live and release gates are separate.

**Goal** — A guest can finish an online House game against Golfbot, understand the score, continue the streak or deliberately leave. The same board supports both seats in a browser match.

**Architecture** — Extend the [first turn](2026-12-19-first-online-turn.md) with a pure action mapper, transient selection and preview state, and server-driven results. The server remains the only rules engine. SwiftUI sends the same intent for taps, drag and accessibility actions.

**Stack** — Swift, SwiftUI, GolfCore, XCTest and XCUITest. Read the [porting study](../specs/2026-12-19-golf-ios-port.md) and [reference key guide](2026-12-19-ios-port.md#test-material-available-now).

## Global constraints

- Input is available only while connected, synchronized and free of pending submissions. Never infer a win from six visible cards. Clear all staged input on a version, seat or room change.
- This build supports standard two-seat House 14. Use the actual rule flags from the room, including after a redeal. Validate the nine enabled keys against the captured `waiting.rules`. Different gameplay flags, versions or unknown mandatory choices should stop play with an update message and a way to leave.
- In the tasks below, Core means `Packages/GolfCore/Sources/GolfCore/`, Tests means `Packages/GolfCore/Tests/GolfCoreTests/` and Table means `Golf/Features/Table/`. Each named Swift file lives under that directory. Each P part includes its named Core and Tests files; each UI part includes named Table, app and UI test files plus test fixture and project wiring as needed.
- B1 is portable after A2. B2 is UI after A5-UI and B1. B3-P needs B1; B4-P needs B1 and B3-P for bonus previews; B5-P needs B1 for rule revalidation. B3-UI needs B2, B4-UI needs B3-UI, B5-UI needs B4-UI for the end-to-end final reveal. Each UI consumes its own P part when present. No browser, device or live gate is needed to test fixtures.

## Review focus

| Case | Expected outcome | Task |
| --- | --- | --- |
| Flip after drawing | Only slot 4 remains swappable in narrow | B1 |
| Canceled drag or VoiceOver double activation | Zero or one submission respectively | B2 |
| Two previews return out of order at the same version | Only the current selection changes the displayed forecast | B3 |
| Final reveal earns consecutive bonus decisions | Results wait for both players | B4 |
| Previous history is present on the next deal | No old victory screen or duplicate streak update | B5 |

## Task B1 · Translate decisions into exact moves

**Files** — Extend Core/GolfAPI.swift and Core/Models.swift. Create Core/TurnOptions.swift and Tests/TurnOptionsTests.swift. Consume A's RoomSnapshot, Move and versioned send method. Produce `TurnOptions.init(room: RoomSnapshot)` and `func move(for intent: TurnIntent) -> Move?`. Define TurnIntent with flip(Int), draw, swap(Int), discard and endTurn. Add matching Move cases with the current version. Use Equatable for Move.

- [ ] Write tests for this matrix and the assertion below. For `kept`, the viewer just passed the turn. All intents must return nil. Also vary index to −1 and 6, viewer to a nonmember and status to closed.

| Fixture | Allowed intent | Invalid example |
| --- | --- | --- |
| seatOne | flip any slot during opening | draw |
| choose | draw, swap from discard to any legal slot, flip 2–5 | endTurn |
| drawn | discard, swap the held card into any slot, flip 2–5 | draw again |
| revealed | endTurn, draw or swap slot 2 | swap slot 1 |
| narrow | discard or swap slot 4 | any other swap, flip or endTurn |

```swift
func testFlipAfterDrawingNarrowsTargets() throws {
    let room = try fixture("narrow", as: RoomSnapshot.self)
    let options = TurnOptions(room: room)
    XCTAssertEqual(options.move(for: .swap(4)), .swap(index: 4, version: 7))
    XCTAssertNil(options.move(for: .swap(3)))
    XCTAssertEqual(options.move(for: .discard), .discard(version: 7))
}
```

- [ ] Map the legal arrays and flags to a versioned Move. During setup only legal flips are allowed. After setup require the deciding seat. Model the held card and top discard separately. Omit source, refs and index when irrelevant. A normal swap body is exactly `{"action":"swap","version":7,"index":4}`. The server chooses the held card if one exists.
- [ ] Assert JSON object equality, ignoring key order. Test drawing after a flip and flipping after a draw with the same resulting narrowed targets.
- [ ] Test unsupported rule sets, versions and mandatory decisions produce no moves. Decode and check rule flags in B1; B2 shows the unsupported state and leave option.

## Task B2 · Make the table playable without drag

**Files** — Add Table/CardSlotView.swift, Table/MoveSelection.swift and GolfUITests/TurnInteractionTests.swift. Modify Table/TableView.swift and Golf/App/TableModel.swift. Consume B1. Produce `MoveSelection.stage(_ intent: TurnIntent, in room: RoomSnapshot) -> Move?` and `cancel()` as mutating methods. Track selected source, target, room ID and version.

- [ ] Start from drawn. Select the held card and a hidden target by two taps, then repeat by drag. Require the same staged swap with zero writes before confirmation. Tap Cancel and require the original hand and score. Repeat a drag outside the board. Require zero requests and a return to the source.
- [ ] Lay out two rows of three per seat, opposing hand above, piles in the center and viewer below. Use stable identifiers such as `seat-1-slot-4`, `draw`, `held`, `discard`, `confirm` and `end-turn`. A selected source changes what tapping a hidden slot means. With a source selected, a legal target stages a swap. With no selection, an eligible face-down card flips.
- [ ] Submit flip, draw and End Turn directly. Stage swaps and discarding a held card for confirmation. Recheck the current version, legal choices and pending flag on Confirm. Disable the button immediately. Provide a tap and VoiceOver action for each drag and announce the accepted card once. Do not use color alone to indicate targets.
- [ ] With the debug transport, activate Confirm twice and count exactly one POST. Change the version mid-drag and expect zero. Assert tap, drag and VoiceOver share the same request path; verify accessible names omit hidden ranks.

## Task B3 · Explain active scores and previews

**Files** — Extend Core/Models.swift and Core/GolfAPI.swift. Create Core/PreviewState.swift, Tests/PreviewStateTests.swift, Table/ScoreSheet.swift and GolfUITests/ScoreTests.swift. Connect Table/TableView.swift and Golf/App/TableModel.swift. Expose `GolfAPI.preview(_ move: Move, roomID: String) async throws -> ScorePreview`. ScorePreview decodes version, effect_totals and effects. The response is not a room.

- [ ] Test the narrow → preview pair. The room shows [8, 11], the staged forecast shows [4, 11], and Cancel restores [8, 11]. Assert no change in version, board or pending action. For two legal targets use drawn, not narrow; deliver the older forecast last and assert only the latest appears.
- [ ] Introduce `PreviewState.begin(for move: Move, roomID: String) -> UUID` and `accept(_ preview: ScorePreview, request: UUID) -> Bool`. Initialize PreviewState per viewer and generation. Bind each request to its selection, room, generation and version; reject mismatched versions and obsolete IDs. Invalidate on cancel, submission or newer state. POST the same move body to api/lobbies/{id}/preview only for a staged swap or discard with score_preview enabled.
- [ ] Display effect_totals while playing and scores when over. Show effects by seat as display strings. Preserve signed numbers and treat an empty list as no effects. Use server room rules and GET api/rules for names. Read the rules sheet without triggering an action. Provide a separate label for the forecast.
- [ ] Add `GolfAPI.rules() async throws -> [RuleInfo]` with string fields key, name, title and description. Test the catalog with a missing label and a temporary request failure. Preserve the returned effect text and display the rule key when help text is unavailable.
- [ ] Test previewOff at the policy layer with no preview request; for UI disable previews on a supported House copy of drawn (previewOff is points mode). For a 403 on preview, clear the forecast, retain the legal action and recheck ownership. For 409 clear the selection and resync. A missing forecast must never submit for the player.
- [ ] Verify finished shows base [33, 33] and result [31, 30]. Use finished for decoder and score presentation tests only, not as a supported lobby.

## Task B4 · Handle bonus swaps and the true end of play

**Files** — Add Core/TableReference.swift, Tests/BonusTests.swift, Table/BonusSelectionView.swift and GolfUITests/FinalRevealTests.swift. Extend Core/TurnOptions.swift, Core/Models.swift, Core/GolfAPI.swift, Table/MoveSelection.swift, Golf/App/TableModel.swift and Table/TableView.swift. Add `TableReference.slot(seat:index:)`, `.draw`, `.discard` and `TurnIntent.bonus(TableReference, TableReference)`.

- [ ] Test that slot(1,2) and draw encode as `[[1,2],["draw",null]]`. Reject identical refs, a slot outside 0…5 and an unlisted pile. A regular swap must never encode refs.
- [ ] Decode table_refs as mixed two-element arrays. Require legal.bonus, the deciding viewer, two distinct movable references and membership in table_refs. Exclude locked and burned locations; test unavailable references by removing them from the allowed set and respect explicit lock flags. Emit action swap with version and refs only. B4-P tests preview encoding; B4-UI reuses B2 confirmation and B3 preview.
- [ ] In finalBonusGuest show a bonus prompt with no result. The captured move is `{"action":"swap","version":12,"refs":[[0,0],[0,1]]}`. In a **separate seat 0 store**, finalBonusHost allows the same pair at version 13. Verify no history at either decision. A wrong-seat tap sends nothing. Only result at version 14 shows 26–37.
- [ ] Test an opponent slot exchanged with the draw pile. Preserve null identities after the move. Never derive visibility from the animation. Assert that the final-turn announcement precedes results and no hidden rank is exposed by animation or accessibility.

## Task B5 · Finish, continue and leave

**Files** — Create Core/RoundSummary.swift, Tests/RoundSummaryTests.swift, Table/ResultsView.swift and GolfUITests/PracticeResultsTests.swift. Extend Core/GolfAPI.swift, Core/Models.swift, Golf/App/TableModel.swift and Table/TableView.swift. Expose `RoundSummary.init?(room: RoomSnapshot)` using status, history, wins, points, ready, series_complete, champion and optional Practice streak. Add Move.nextRound(version:).

- [ ] Test soloWin, soloAgain, soloTie and soloLoss in separate assertions. Expect winner 0, no active result, nil winner for a completed tie and winner 1 respectively. Expect current streaks 1, 1, 1, 0 and best 1 throughout. A nil winner in completed history differs from absent history.

```swift
func testCompletedTieIsDifferentFromRedeal() throws {
    let tie = try fixture("soloTie", as: RoomSnapshot.self)
    let summary = try XCTUnwrap(RoundSummary(room: tie))
    XCTAssertNil(summary.winner)
    XCTAssertEqual(summary.scores, [31, 31])
    XCTAssertEqual(tie.streak?.current, 1)
    let again = try fixture("soloAgain", as: RoomSnapshot.self)
    XCTAssertNil(RoundSummary(room: again))
}
```
- [ ] Present results once per transition to round_over or finished with a completed history row. Keep the board visible through final decisions. Render the server's current, best and draws fields for Practice. Do not increment these on device. Clear the result on a new deal even if history remains. Revalidate the rule flags.
- [ ] Send `{"action":"next_round","version":3}` once for soloWin. SoloAgain must open setup in the same room. Verify repeated frames do not submit or animate again. Reuse the explicit leave path from A5. Warn that leaving unfinished guest Practice resets the current streak. Cancel leaves the player seated.
## Mandatory B integration exit

After A exit and B1–B5 (both parts), complete study rows 2–3. On a real phone play a full Practice game with active WSS, continue into another deal, background during a bot decision and resume. Verify advancement or a recovered authoritative explanation, no replay, and explicit handling of a lost session. Separately compare controlled win, loss, tie and final bonus deals with browser behavior. Require the same scores, results and available decisions, including non-drag alternatives. Repeated play and the final bonus path must pass before integrating [phone hosting](2026-12-19-cross-play-beta.md).

**Integration parity** — During B exit use the pinned checkout to compare move semantics with [game.py](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/game.py#L816-L854), bonus and ready transitions with [test_server.py](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/tests/test_server.py#L408-L484), and streak and exit behavior with [test_lifecycle120.py](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/tests/test_lifecycle120.py#L34-L84).
