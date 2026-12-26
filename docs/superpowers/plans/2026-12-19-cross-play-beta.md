# C · Browser cross-play and private iPhone beta implementation plan

> Apply the [roadmap verification contract](2026-12-19-ios-port.md#working-agreement-and-verification). P: unit. UI: unit + ios. Accept scoped outcomes on the current snapshot after independent review. Use TDD for development only. Live and release gates are separate.

**Goal** — A guest on iPhone and a guest on the web can exchange an invitation, finish a House best-of-three series and recover from a short interruption in either hosting direction.

**Architecture** — Route invitations through a read-only lobby lookup and deliberate join. Both seats then use the connection and board built in [A](2026-12-19-first-online-turn.md) and [B](2026-12-19-house-practice.md). Use the existing HTTPS lobby URL for sharing so a recipient with only a browser can play.

**Stack** — SwiftUI, Foundation, XCTest, XCUITest, an independent browser session and an iPhone. Read the [design](../specs/2026-12-19-golf-ios-port.md) and [roadmap](2026-12-19-ios-port.md) first.

## Global constraints

- Scope is guest, standard House 14, two seats, best of three wins, unranked. A host may allow or disable score previews. Keep the existing web URL scheme. The first beta uses Share and Paste Link. Automatic launch through Universal Links can follow once domain association is available.
- Never transmit account tokens, session cookies or a viewer's private state in an invite. Never call join or leave just because a link arrived. Never promise a player can resume the phone's seat by opening Safari.
- Core and Tests mean `Packages/GolfCore/Sources/GolfCore/` and `Packages/GolfCore/Tests/GolfCoreTests/`. Home and Table mean `Golf/Features/Home/` and `Golf/Features/Table/`. P parts own listed Core and Tests files, UI parts own listed Home, Table, app and UI tests with project and fixture wiring as needed. Each UI consumes its corresponding P part.
- C1-P needs A2; C1-UI needs B exit (including A6-UI). C2-P needs A6-P, C2-UI needs A6-UI and C1-UI. C3-P needs B5-P; C3-UI needs B5-UI and A6-UI. C4-P needs A4 and B1; C4-UI needs B3-UI and A6-UI. C5 launch UI needs A5-UI. Integration, signing and distribution gates below are not prerequisites for portable or launch tests.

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
- [ ] In HostTests feed waiting then seatZero. Assert one room connection, six opening choices and no nil-game crash. Assert cancellation requires confirmation, and a recovered creation opens the existing table.

## Task C2 · Share, inspect and accept invitations safely

**Files** — Extend A6’s Core/LobbyLink.swift and Tests/LobbyLinkTests.swift. Modify Core/Models.swift, Tests/GolfAPITests.swift, Home/JoinView.swift, Home/WaitingView.swift, Golf/App/TableModel.swift and GolfUITests/CrossPlayTests.swift. Consume A6's LobbySummary, lookup and join.

- [ ] Retain A6 parser and round-trip tests. Test invitation eligibility against invitation and mutated full, closed, unsupported and missing-room responses. Verify the generated share URL contains only the validated public path under the configured base; no credentials, query, fragment or private data. Use SwiftUI ShareLink.
- [ ] Use invitation, which lacks private game data, to show the host, series, rules, capacity and preview setting. Require waiting status, players below capacity, a supported House configuration, no special mode and explicit confirmation. A link for the active room offers Resume. For a different active room, retain the pending link until the user deliberately leaves and the lobby is checked again.
- [ ] Simulate a join race: 409 refreshes availability without replay. A missing room returns to the invitation screen. Reject unsupported modes without taking a seat.

## Task C3 · Keep round, series and departure separate

**Files** — Extend Core/RoundSummary.swift, Core/GolfAPI.swift, Tests/RoundSummaryTests.swift, Golf/App/TableModel.swift, Table/ResultsView.swift and GolfUITests/CrossPlayTests.swift.

- [ ] Use the captured result → readyHost sequence for seat 0. Expect round_over in both, ready [true, false] only in the latter. In the separate guest view verify redeal has status playing, round 2 and one history row. The newer ready state must not be mistaken for a new game.
- [ ] Cover ready, a tie, series completion and a closed room in RoundSummaryTests.
- [ ] Expose `RoundSummary.canContinue(viewer: Int) -> Bool` for round_over and an unready seat. Send next_round once. The server accepts an earlier results version for this specific action while the other player readies. Normal stale moves still require reconciliation. Keep the button disabled while waiting. Do not implement a general stale-write retry.
- [ ] Read wins, series_complete and champion independently of the last row's winner. Use a synthetic best-of-three fixture with wins [2, 1], champion 0 and finished status. Check a draw does not increment either win count. The captured finished example exercises the decoder for a points series only. It must not permit joining that mode.
- [ ] Offer Leave at series completion. No automatic rematch. Treat closed as terminal even with a non-null game, disable input and acknowledge departure through the leave path if still seated. Show previous completed results without scoring an unfinished round. Test duplicate terminal frames produce no repeated result, submission or animation.

## Task C4 · Put recovery and one-handed play under stress

**Files** — Extend Tests/RoomConnectionTests.swift, GolfUITests/CrossPlayTests.swift, Golf/App/GolfApp.swift, Golf/App/TableModel.swift and Table/TableView.swift. Include Core/RoomConnection.swift if needed for interruption handling.

- [ ] Add a transport test in which the server accepts a swap and the socket reports the new state, the HTTP reply times out, the app becomes inactive and foreground fires twice. Assert one submission, one replacement stream, one heartbeat, no leave and no input before a current snapshot. Inject an old frame after reconnection and verify no visual rollback.
- [ ] Bind scene activity to A4's transport, cancel previews and selection during interruption, conceal the board in the switcher and restore the correct seat. Announce reconnection once. If the server restarted and lost the room, remove stale actions and explain the loss. Never create a replacement match automatically.
- [ ] In CrossPlayTests simulate repeated activations, seat loss and stale frames. Assert the inactive privacy cover, accessible labels and actions, a single reconnect announcement event, and no stale input or automatic match creation. Verify actual switcher snapshots, focus and speech on device.

### Mandatory C integration exit (not C4 worker scope)

After B exit and C1–C4, complete study row 4 and the matrix below with two phones and independent browser profiles. Include slow networks, sound off and indistinguishable colors. Verify no board in switcher snapshots and one spoken announcement after reconnection. Have two clean guests inspect and join the same waiting room concurrently: one takes the seat, the other gets 409 and refreshed availability. Follow roadmap recording rules; include direction and an issue reference for each failure. Retest failed rows; untested rows remain pending.

| Scenario | Required observation |
| --- | --- |
| Browser hosts, iPhone joins | Viewer 1 sees their own cards below. Complete the series including ready between games. Compare each completed history row on both clients. |
| iPhone hosts, browser joins | Browser opens the shared link directly. Play with previews off. Exercise both a discarded draw and a swap. Compare round totals and series winner. |
| Interruption during a decision | Lock and unlock, then change Wi-Fi to cellular. Resume the same seat or show an explicit unavailable state. Never resend the last action. |
| Seat lost or server restarted | Simulate in an isolated test environment only. Both clients can exit the stale table. An outsider never sees a private snapshot. |
| Small and large iPhone layouts | No card, score or End Turn target overlaps a safe area. At larger text sizes, instructions and controls remain reachable. |
| VoiceOver and Reduce Motion | Complete a turn without dragging. Face-down cards disclose no rank. Focus remains stable after flipping and the reduced transition conveys the accepted outcome. |

## Task C5 · Decide whether the build is ready for private distribution

**Files** — Add `GolfUITests/LaunchTests.swift`. Update `Golf.xcodeproj/project.pbxproj` and `Golf/App/GolfApp.swift` for launch states and test wiring.

- [ ] Use cleared test preferences and injected network responses. Test first launch without preferences, offline mode showing an online requirement, a working Retry and a guest home screen once the server returns. Verify no forced login and no permanently spinning loader.
### Mandatory release gates

1. **Candidate configuration** after C integration and launch tests. With owner-approved service URL, OS floor and signing identity, scope Release settings to Golf.xcodeproj/project.pbxproj and Golf/App/GolfApp.swift. No local override or fixture transport; signing secrets stay outside Git. Require unit, ios, independent review and a Release simulator build on the configured Mac:
   ```sh
   xcodebuild build -project Golf.xcodeproj -scheme Golf -configuration Release -destination "platform=iOS Simulator,id=$SIMULATOR_UDID"
   ```
2. **Pre-distribution review.** Archive Golf in Xcode on the signing Mac (Release, physical iOS destination). Inspect the archive for absent reference JSON, debug switches and development endpoints. Verify a clean device install, airplane mode and Retry. Require upstream CI and compatibility against pinned and candidate servers, all A/B/C integration evidence, approved assets, privacy disclosures, support contact and owner review of public names. Block on any missing item or known risk of hidden-card leakage, duplicate moves, stranded players or incorrect results.
3. **Only after explicit owner authorization**, distribute internally. Verify fresh TestFlight install and upgrade preserving a guest session, full solo play and both hosting directions without developer settings. Complete study row 5 and repeat the matrix on the distributed build. Record installation results separately, including supported modes, staging access instructions without secrets and unresolved failures. No private beta sign-off until these pass. Public release requires separate approval and the study’s moderation and privacy gates.

**Server references for integration parity** — [Automatic 1v1 start](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/server.py#L4933-L4971), [version and ready handling](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/server.py#L1947-L1997) and [browser invitation paths](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/web/app.js#L3478-L3494).
