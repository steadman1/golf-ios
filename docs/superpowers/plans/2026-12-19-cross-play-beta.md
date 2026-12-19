# C · Browser cross-play and private iPhone beta implementation plan

> For agentic workers, use Superpowers’ subagent-driven-development or executing-plans skill to implement each reviewed task. Keep device checks and distribution decisions visible to the project owners.

**Goal** — A guest on iPhone and a guest on the web can exchange an invitation, finish a House best-of-three series and recover from a short interruption in either hosting direction.

**Architecture** — Route invitations through a read-only lobby lookup and deliberate join. Both seats then use the connection and board built in [A](2026-12-19-first-online-turn.md) and [B](2026-12-19-house-practice.md). Use the existing HTTPS lobby URL for sharing so a recipient with only a browser can play.

**Stack** — SwiftUI, Foundation, XCTest, XCUITest, an independent browser session and an iPhone. Read the [design](../specs/2026-12-19-golf-ios-port.md) and [roadmap](2026-12-19-ios-port.md) first.

## Global constraints

- Scope is guest, standard House 14, two seats, best of three wins, unranked. A host may allow or disable score previews. Keep the existing web URL scheme. The first beta uses Share and Paste Link. Automatic launch through Universal Links can follow once domain association is available.
- Never transmit account tokens, session cookies or a viewer's private state in an invite. Never call join or leave just because a link arrived. Never promise a player can resume the phone's seat by opening Safari.
- Core and Tests mean `Packages/GolfCore/Sources/GolfCore/` and `Packages/GolfCore/Tests/GolfCoreTests/`. Home and Table mean `Golf/Features/Home/` and `Golf/Features/Table/`. Run [the roadmap checks](2026-12-19-ios-port.md#working-agreement-and-verification) before each commit. Run swift test filters inside the package.

## Review focus

| Failure | Expected result | Task |
| --- | --- | --- |
| Host request times out after the server creates a room | Find the room through session and avoid a second creation | C1 |
| Two guests tap Join together | Exactly one takes the seat, the other sees unavailable | C2 |
| One player's ready request changes the version before the other's arrives | Both can continue through the server's ready logic | C3 |
| Guest or host disappears while a move is in flight | No duplicate submission, silent departure or stale board | C4 |
| Clean install lacks a developer's settings or test transport | Release build connects to the intended service and has no debug controls | C5 |

## Task C1 · Host a table from the phone

**Files** — Extend Core/GolfAPI.swift, Tests/GolfAPITests.swift, Home/HomeView.swift and Golf/App/TableModel.swift. Add Home/HostView.swift, Home/WaitingView.swift and GolfUITests/HostTests.swift.

- [ ] Record the expected body below in testHostCreatesOneTable. Assert that the waiting response is viewer 0 with a nil game. Verify a double tap and a delayed reply cause one POST. Simulate HTTP 503 and require a recoverable message with no automatic loop.
- [ ] Run `swift test --filter GolfAPITests/testHostCreatesOneTable`. Expect the missing host operation.
- [ ] Add `GolfAPI.host(username: String, name: String, previews: Bool) async throws -> RoomSnapshot`. POST api/lobbies. Trim input and require 1–32 characters for username and 1–48 for table name. Let the server report any further validation. After a timeout, reload api/session and inspect any existing room before another attempt.

```json
{
  "username": "Alex",
  "name": "Test table",
  "game_type": "1v1",
  "best_of": 3,
  "series_mode": "wins",
  "house_rules": true,
  "score_preview": true
}
```

- [ ] Open the A5 room connection while waiting. Show the table name, House settings, Share and Cancel. Convert the waiting view to the playing board on the guest's arrival. No manual start request. An explicit host cancellation uses the leave path.
- [ ] In HostTests feed waiting then seatZero. Assert one room connection, six opening choices and no nil-game crash. Run package and app tests. Commit hosting.

## Task C2 · Share, inspect and accept invitations safely

**Files** — Create Core/LobbyLink.swift and Tests/LobbyLinkTests.swift. Modify Core/Models.swift, Home/JoinView.swift, Home/WaitingView.swift and GolfUITests/CrossPlayTests.swift. Consume A6's LobbySummary, lookup and join.

- [ ] Write round-trip tests for `https://golf.test/golf/lobby/duel-demo` and the root deployment. Reject another hostname, port, prefix, credentials, encoded delimiters, missing IDs, extra path components and non-HTTPS input. Refuse query strings and fragments for this first link format. No request on invalid input.

```swift
func testInviteUsesDeploymentPrefix() throws {
    let links = LobbyLink(baseURL: try XCTUnwrap(URL(string: "https://golf.test/golf/")))
    let invite = try links.url(roomID: "duel-demo")
    XCTAssertEqual(invite.absoluteString, "https://golf.test/golf/lobby/duel-demo")
    XCTAssertEqual(try links.roomID(from: invite), "duel-demo")
    let wrong = try XCTUnwrap(URL(string: "https://golf.test/lobby/duel-demo"))
    XCTAssertThrowsError(try links.roomID(from: wrong))
}
```
- [ ] Run `swift test --filter LobbyLinkTests`. Confirm failure before adding the parser.
- [ ] Implement `LobbyLink.init(baseURL: URL)`, `url(roomID: String) throws -> URL` and `roomID(from url: URL) throws -> String`. Accept one nonempty ASCII ID consisting of letters, digits, underscore or hyphen under the configured lobby path. Build API requests only from the configured base. Use SwiftUI ShareLink to send the public URL.
- [ ] Use invitation, which lacks private game data, to show the host, series, rules, capacity and preview setting. Require waiting status, players below capacity, a supported House configuration, no special mode and explicit confirmation. A link for the active room offers Resume. For a different active room, retain the pending link until the user deliberately leaves and the lobby is checked again.
- [ ] Have two clean guest sessions inspect the same room, then attempt to join. Verify one plays, the other sees 409 and refreshes availability. A missing room returns to the invitation screen. Reject unsupported modes without taking a seat. Run both suites and commit.

## Task C3 · Keep round, series and departure separate

**Files** — Extend Core/RoundSummary.swift, Core/GolfAPI.swift, Tests/RoundSummaryTests.swift, Table/ResultsView.swift and GolfUITests/CrossPlayTests.swift.

- [ ] Use the captured result → readyHost sequence for seat 0. Expect round_over in both, ready [true, false] only in the latter. In the separate guest view verify redeal has status playing, round 2 and one history row. The newer ready state must not be mistaken for a new game.
- [ ] Run `swift test --filter RoundSummaryTests` with new tests for ready, a tied game, a completed series and a closed room. Confirm the new cases fail.
- [ ] Expose `RoundSummary.canContinue(viewer: Int) -> Bool` for round_over and an unready seat. Send next_round once. The server accepts an earlier results version for this specific action while the other player readies. Normal stale moves still require reconciliation. Keep the button disabled while waiting. Do not implement a general stale-write retry.
- [ ] Read wins, series_complete and champion independently of the last row's winner. Use a synthetic best-of-three fixture with wins [2, 1], champion 0 and finished status. Check a draw does not increment either win count. The captured finished example exercises the decoder for a points series only. It must not permit joining that mode.
- [ ] Offer Leave at series completion. No automatic rematch. Treat closed as terminal even with a non-null game, disable input and acknowledge departure through the leave path if still seated. Show previous completed results without scoring an unfinished round. Test duplicate terminal frames and commit after both suites pass.

## Task C4 · Put recovery and one-handed play under stress

**Files** — Extend Tests/RoomConnectionTests.swift, GolfUITests/CrossPlayTests.swift, Golf/App/GolfApp.swift, Golf/App/TableModel.swift and Table/TableView.swift. Create `docs/testing/cross-play.md` as an evidence log.

- [ ] Add a transport test in which the socket accepts a swap, the HTTP reply times out, the app becomes inactive and foreground fires twice. Assert one submission, one replacement stream, one heartbeat, no leave and no input before a current snapshot. Inject an old frame after reconnection and verify no visual rollback.
- [ ] Run `swift test --filter RoomConnectionTests` and the simulator suite filtered to CrossPlayTests. Confirm the missing interruption and accessibility behavior.
- [ ] Bind scene activity to A4's transport, cancel previews and selection during interruption, conceal the board in the switcher and restore the correct seat. Announce reconnection once. If the server restarted and lost the room, remove stale actions and explain the loss. Never create a replacement match automatically.
- [ ] Run the matrix below, recording build, device/OS, server patch, direction, expected versus observed outcome and an issue reference for each failure. Do not record invite URLs or player credentials. Use a separate browser profile for each player.
- [ ] Repeat failed rows after repairs. Run both suites and commit evidence, including any untested rows clearly marked pending.

| Scenario | Required observation |
| --- | --- |
| Browser hosts, iPhone joins | Viewer 1 sees their own cards below. Complete the series including ready between games. Compare each completed history row on both clients. |
| iPhone hosts, browser joins | Browser opens the shared link directly. Play with previews off. Exercise both a discarded draw and a swap. Compare round totals and series winner. |
| Interruption during a decision | Lock and unlock, then change Wi-Fi to cellular. Resume the same seat or show an explicit unavailable state. Never resend the last action. |
| Seat lost or server restarted | Simulate in an isolated test environment only. Both clients can exit the stale table. An outsider never sees a private snapshot. |
| Small and large iPhone layouts | No card, score or End Turn target overlaps a safe area. At larger text sizes, instructions and controls remain reachable. |
| VoiceOver and Reduce Motion | Complete a turn without dragging. Face-down cards disclose no rank. Focus remains stable after flipping and the reduced transition conveys the accepted outcome. |

## Task C5 · Decide whether the build is ready for private distribution

**Files** — Add `GolfUITests/LaunchTests.swift` and `docs/testing/beta-readiness.md`. Update `Golf.xcodeproj/project.pbxproj` and `Golf/App/GolfApp.swift` for the selected configuration. Consume evidence from A5, B5 and C4.

- [ ] Start with a clean installation. Add a test for first launch without preferences, airplane mode showing an online requirement, a working Retry and a guest home screen once the server returns. Verify no forced login and no permanently spinning loader.
- [ ] Run the simulator suite with `-only-testing:GolfUITests/LaunchTests`. Confirm the offline recovery test fails before adding the launch states.
- [ ] Configure Release with the verified service URL, no local override or fixture transport, an agreed deployment target and the owners' signing identity. Keep signing secrets outside Git. Validate first-launch state transitions. Run both suites and build the Release scheme on the selected simulator.
- [ ] Inspect a local archive on the signing Mac. Verify no reference JSON, debug switch or development endpoint ships accidentally. Confirm approved assets, privacy disclosures, support contact and the handling of public player and table names with the owners. Record any missing item as a blocker for distribution.
- [ ] Commit the tested configuration and readiness report. Once the owners authorize distribution, verify a fresh internal TestFlight installation and an upgrade with an existing guest session. Repeat both hosting directions on the distributed build. Track installation evidence separately from simulator results.

**Exit** — A private beta candidate is ready for owner review when A–C pass, a full solo game and both cross-play directions have device evidence, and no known issue can leak a hidden card, duplicate a move, strand a player or misreport a result. Distribution and public release are separate actions.

**Server references** — [Automatic 1v1 start](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/server.py#L4933-L4971), [version and ready handling](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/server.py#L1947-L1997) and [browser invitation paths](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/web/app.js#L3478-L3494).
