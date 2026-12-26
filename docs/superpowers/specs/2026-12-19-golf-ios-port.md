# Golf on iPhone

**19 December 2026 · Architecture selected · Delivery details proposed**

Reviewed [alexslep04/GolfBot at 4dd1b2b](https://github.com/alexslep04/GolfBot/tree/4dd1b2b15bb8ab00a4258a640cb234998fb423c0). This study describes intended behavior, not a status report. The linked roadmap governs task inputs, checks and delivery gates.

## What should the first build prove?

A guest opens Golf, plays a complete game against Golfbot, then joins a friend playing in a browser. Both players see the same result. Locking the phone during an ordinary turn and coming back either restores the correct seat or explains why the table ended. Nobody has to create a second Golf account.

**Decision** — Build a native SwiftUI iPhone client. Reuse GolfBot’s Python service for online solo and cross-play with the existing browser client. Phase in offline play later. The first beta needs a connection even for solo play.

Follow the [three implementation plans](../plans/2026-12-19-ios-port.md). The first demo tests whether players can understand their options, act with one thumb and trust that a card landed where intended, even on a slow connection. The alternatives below record why this direction fits.

| Approach | Earliest useful demo | Main cost | Choose it when |
| --- | --- | --- | --- |
| Native, online first | Play the same server-hosted table from an iPhone and browser | Rebuild interaction, animation and navigation. A connection is required even for Practice. | Cross-play and a polished iPhone table are the priority. |
| Native, offline first | Finish a solo game in airplane mode after a cold launch | Package a compatible local engine or maintain a second implementation of the rules and bot. | Lack of connectivity would make the app unusable for its main audience. |
| Hybrid with WKWebView | Existing web screens inside an iOS shell with native sharing and navigation | Validate cookies, identity, lifecycle, browser storage and offline workers on device. Much of the interaction stays web-based. | Broad feature coverage is needed quickly and the web table already feels right on iPhone. |

The web app already has a [standalone manifest](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/web/manifest.webmanifest) and offline play. Compare every demo with the website installed on the Home Screen. A hybrid experiment should demonstrate a concrete improvement such as accessible card controls and reliable invitation handoff before investing in a shell. Review [Apple’s minimum functionality guideline](https://developer.apple.com/app-store/review/guidelines/#minimum-functionality) before selecting that route.

## What we can keep

| Existing behavior and evidence | Porting decision |
| --- | --- |
| [Game state](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/game.py), [scoring](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/scoring.py), [House presets](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/match_settings.py) and [written rules](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/RULES.md) evolve together. House version 14 selects nine rule keys. The rules document also includes draft ideas. | Use the service’s active configuration and score breakdown. Keep rule selection, card values and end-of-game logic in Python for online play. Never build the menu from every heading in the rules document. |
| [Golfbot](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/bot.py) samples hidden information. [Worker code](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/bot_workers.py) supports running its search off the request path. | Render waiting and recovery states. No bot search, seed or unrevealed deck belongs in the online app. |
| [FastAPI](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/server.py#L1515-L1675) creates a snapshot for each viewer. [The board](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/web/board.js#L3730-L3785) turns legal moves into touch targets. | Preserve that division. Swift renders only the current viewer’s snapshot and translates gestures into typed requests. |
| [The client](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/web/app.js#L3519-L3575) coordinates sockets, visibility and HTTP. [The stylesheet](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/web/style.css) uses a 402 × 874 reference frame, paper edges, seat colors and safe-area adjustments. | Recreate visual hierarchy and spatial relationships. Use native layout, sheets and accessibility actions. Inventory font and illustration rights before packaging assets. |
| [Accounts](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/accounts.py), [progression](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/progression.py), [Practice saves](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/practice_save.py), [history](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/match_history.py) and [ratings](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/glicko.py) have different persistence rules. | Keep a single online identity and record of results. A saved Practice game and a live multiplayer seat have different recovery paths. |
| [Offline bundle](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/offline_bundle.py), [worker](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/web/offline-worker.js) and [local table](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/offline_table.py) run Python via Pyodide. | Treat offline as its own engineering decision. The browser downloads a runtime and source bundle. A native client does not inherit that cache. |

### Proposed beta boundaries

**First playable build.** Guest name, one online solo table, two opening flips, all normal turn paths, bonus resolution, final turns, results and another deal. Start the engineering demo with a controlled ruleset. Promote it to Practice only after the current House preset is playable end to end.

**Cross-play beta.** Add hosting and joining standard House 1v1 tables, a shareable link, the rules and score sheets, connection recovery, leave confirmation, accessible controls and a readable failure state when offline. Start with iPhone portrait. Test small and large devices before considering landscape and an iPad-specific layout.

**Later milestones.** Restore account continuity before exposing ranked consequences. Add tutorial, puzzles, friends, history, leaderboards, custom rules, larger tables, spectating and tournaments in separate releases. Decide separately whether offline is a launch requirement. Hide unavailable entry points and explain unsupported invitations before taking a seat.

## The first five minutes

1. **Launch.** Open a session. If the server reports a current room, offer Resume before starting anything new. The server's `leave_old` guard rejects attempts to enter a different table while seated with HTTP 409. Opening a link must never cause an automatic leave.
2. **Deal.** Show the opponent’s six positions above the piles and the viewer’s six below, in two rows of three. Keep the original seat colors when the viewer is seat 1. Use an explicit “Flip two cards” prompt, then “Flip one more”. The server decides when setup ends.
3. **Take a turn.** Tap a source to highlight legal destinations with words and shapes. Tapping a target and dropping onto it produce the same intent. A drop outside a target springs back without a request. Offer tap alternatives for every drag and a labeled End Turn control when legal.
4. **Explain the score.** A tap on the score exposes the visible-card total, active effects and match progress. Distinguish a staged preview from a committed result. Remove the preview when the selection or table version changes.
5. **Finish.** Announce the last turn, let pending bonuses resolve and wait for the server’s result. Show the round score separately from the series result. Support ties and waiting for the other player. Leaving a room requires a deliberate choice.

### Turn cases to design before polishing animation

| Situation | What the player must be able to do | What to check |
| --- | --- | --- |
| Flip first | Keep and end, swap the revealed card with discard, or draw and decide | Only the newly revealed slot remains replaceable after the flip. |
| Draw first | Replace a legal slot, discard immediately, or reveal before deciding | Drawing alone keeps the turn active. A later flip narrows the targets. |
| Discard first | Exchange the discard with a permitted slot | The replacement appears face up only after acceptance. |
| Earned bonus | Select the permitted pair of references, including an opponent position where allowed | Follow the decision player and server targets even when the normal turn appears complete. |
| End triggered | Finish outstanding choices, then follow each final turn | Six exposed cards alone never trigger a local win screen. Final reveals may produce bonus decisions. |
| Unfamiliar ability | Stop submission and offer refresh or a supported web path | Never guess an action. A browser may require a separate login and cannot be assumed to own the seat. |

Use VoiceOver labels such as “Your top left card, face down, flip available”. Never speak a hidden rank. Announce turn changes once, keep focus on the affected slot after a flip and provide a reduced-motion transition. Large text can expand instructions into a sheet while keeping the board reachable. Test with sound disabled and colors indistinguishable.

## Online protocol

Resolve all routes relative to one environment-specific base URL. A deployment may serve the game at `/golf/`. An absolute path beginning with a slash can silently remove that prefix. Use HTTPS and WSS on the same deployment, with a shared cookie store. Validate this on physical hardware before assuming a socket receives the HTTP session. See [subpath tests](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/tests/test_subpath.py) and [URLSessionWebSocketTask](https://developer.apple.com/documentation/foundation/urlsessionwebsockettask).

| Step | Existing interface relative to the base | Client responsibility |
| --- | --- | --- |
| Bootstrap | [GET api/session](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/server.py#L3098-L3122) | Persist the scoped HttpOnly `golf_session` cookie. Read username, avatar, nullable account and room ID, patch, preferences and login fields. The separate `golf_account` cookie represents sign-in. |
| Discover | GET api/rules, api/avatars, api/match-options | Read server-supported settings. Record which House version the client has exercised. |
| Practice | [POST api/solo](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/server.py#L4758-L4800) | Send practice true, best_of null, username, avatar and house_rules true. An account may resume a saved game. Surface reset notices following a schema or patch change. |
| Host or join | [POST api/lobbies](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/server.py#L4297-L4318), [GET api/lobbies/{id} and POST api/lobbies/{id}/join](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/server.py#L4929-L4950) | Inspect a linked lobby before joining. Check mode and rules, confirm a seat and handle a full room. The host can receive a waiting snapshot with no game. |
| Follow | [WS ws/{id}](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/server.py#L6006-L6060) | Accept viewer-specific snapshots. Send text `visible` or `hidden` when possible and text `ping` every 20 seconds while active, as the web client does. A WebSocket protocol ping alone does not enter the server’s text handler. |
| Play | [POST api/lobbies/{id}/preview or /action](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/server.py#L4981-L5016) | Send the selected action and version. The preview may be forbidden by host settings. Only a committed response or live snapshot can change the board. |
| Recover | GET api/lobbies/{id}/state | Reconcile after interruptions. Reopen the session if the server lost it and check room membership again. |
| Depart | POST api/lobbies/{id}/leave | Explicit exit only. Suspending the app is not a request to leave. |

For example, a user choosing the fifth slot when the rendered version is 12 and index 4 is legal sends this body to the action endpoint.

```json
{"action":"flip","index":4,"version":12}
```

[Move](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/server.py#L296-L310) rejects extra fields. Encode only the fields for that action. The valid index range is 0 through 5. Validate combinations against current `game.legal`, including arrays such as `flip` and `swap`, flags such as `draw` and `end_turn`, and structured decisions such as `trade`, `pick` and `arrange`. Treat references as typed positions. Preserve server indices when visually rotating the board.

### Handling two sources of updates

Use one serialized room store for live frames and HTTP responses. Associate every request with the session, room and connection generation that started it. Never let a response from an old room update the current screen.

- Discard lower gameplay versions. A higher version replaces the board and invalidates stale selections, score previews and animation targets. If intermediate states were missed, show the current board directly.
- Equal versions can carry fresh presence, watchers or emotes. Prefer the live stream for those fields once connected. Ignore late equal-version HTTP metadata. Deduplicate animations by change in the board, not by the number of frames. [Emote tests](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/tests/test_server.py#L167-L187) demonstrate why filtering every equal version is wrong.
- Permit one pending action. A timeout has an unknown outcome. Fetch state and show what happened before accepting another intent. Do not automatically replay a draw, swap or deal. A timed-out creation request can be investigated via the session’s current room.
- A 409 during a move means refresh and clear the selection. A 409 on join can mean the seat is gone. For 422 show a validation message. For 403 distinguish a disabled preview from a lost seat or an out-of-turn attempt. For 401 refresh the session once. On socket refusal or a missing room, verify membership before retrying. Use bounded backoff and a manual Retry.
- On background, send hidden if possible, stop foreground timers and expect suspension. On foreground, establish a fresh connection if needed and reconcile the current room before enabling input. Distinguish a dropped connection from a deliberate leave. A server restart can erase a room even when the cookie survives.

**Example acceptance trace.** An iPhone sends flip at version 12. The socket delivers 13, the bot advances to 14, then the HTTP response for 13 arrives. The user sees version 14, one flip and no stale prompt. A fresh emote at 14 still appears. A delayed response after leaving the room does nothing.

**Timing discrepancy.** The [README](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/README.md#L29) describes a 30-second ranked disconnect grace. The [constant](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/server.py#L1232) and [cleanup logic](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/server.py#L5408-L5434) use 180 seconds at this revision. Verify the deployed version, distinguish queue expiry from a live match and request a server-issued deadline before displaying a countdown. Avoid promising that a suspended app will remain connected.

## Suggested implementation boundaries

Start with one app target and a testable Swift package. Keep transport and pure state transitions independently testable so the Windows contributors can review JSON and protocol changes while a Mac runs Xcode and device checks. Pick the minimum OS after surveying the test devices.

| Proposed path in golf-ios | Responsibility | Required regression coverage |
| --- | --- | --- |
| `Packages/GolfCore/Tests/GolfCoreTests/Fixtures/` | Sanitized JSON examples with upstream revision and scenario names | A fixture scan rejects cookies, tokens, private identifiers and hidden card values. |
| `Packages/GolfCore/Sources/GolfCore/Models.swift` | Decode session, optional game, seat, slot, legal choices and scores. Ignore additive fields. | Waiting room decodes with no game. A face-down slot with a null card stays unknown. A missing mandatory version fails safely. |
| `Packages/GolfCore/Sources/GolfCore/GolfAPI.swift` | Build relative requests and encode actions. Share session storage with room transport. | Root and prefixed deployments produce matching HTTP and socket paths. No extra fields in the flip example. |
| `Packages/GolfCore/Sources/GolfCore/RoomStore.swift` | Accept snapshots, reconcile pending moves and expire selections | Replay the 12 → 13 → 14 → 13 trace, then change rooms and inject an old frame. |
| `Packages/GolfCore/Sources/GolfCore/RoomConnection.swift` | Own one socket, visibility, heartbeat, cancellation and retry | Two foreground events leave one active heartbeat. Closing an obsolete socket cannot disconnect its replacement. |
| `Golf/App/GolfApp.swift` and `Golf/Features/Home/` | Session bootstrap, navigation, pending invites and recovery | Opening a link while seated does not invoke join or leave until confirmed. |
| `Golf/Features/Table/` | Translate taps, drags and accessible actions into the same intent. Render snapshots and effects. | An illegal drop sends zero moves. Tap and drag to the same legal target encode identical requests. |
| `GolfUITests/` | Script complete flows against fixtures and a controlled server | Complete a round from both seats without a gesture-only action or leaked hidden rank. |

### Privacy and account continuity

Start as a guest and keep device-specific state separate from server identity. Safari and the app can start with different sessions. Never copy a browser cookie through a link. Keep credentials out of logs, screenshots, crash attachments and test fixtures. Purge viewer-specific caches and cancel pending requests on logout. Hide private cards in the app switcher, especially for pass-and-play.

The existing [Google flow](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/server.py#L3122-L3172) uses a session nonce and CSRF token. Inspect the server’s accepted audience and token checks before selecting the iOS sign-in flow. Test an existing web account with known progress and verify it returns the same account ID, saved Practice state and history on iOS. Require proof of control before linking providers. Test cancellation, expired credentials, account switching and logout while a room is open.

Before offering social login, assess [App Review guideline 4.8](https://developer.apple.com/app-store/review/guidelines/#login-services) and applicable exceptions. Plan an equivalent privacy-preserving login option such as Sign in with Apple where needed. If the app supports account creation, include [account deletion initiation](https://developer.apple.com/support/offering-account-deletion-in-your-app/). The reviewed logout route does not provide deletion. Define what happens to history, public names and ratings with the backend owner. Review user-created names, public lobbies and emotes against [guideline 1.2](https://developer.apple.com/app-store/review/guidelines/#user-generated-content). Confirm moderation, reporting, blocking, support contact and privacy disclosures before public distribution.

## Delivery sequence and acceptance checks

These are cumulative demonstrations, not entry checks for development. Use the [roadmap verification contract](../plans/2026-12-19-ios-port.md#working-agreement-and-verification). Row 0 applies to live comparisons, not fixture work. Row 1 and A’s controlled paths belong to A exit; finish row 2’s expanded interaction coverage and row 3 at B exit, row 4 at C integration and row 5 only after authorized distribution. Use isolated test deals, never production data.

| Order | Work | Evidence to move on |
| --- | --- | --- |
| 0. Establish a reference | Select a test deployment, test devices and minimum OS. Reuse pinned projections and supplement missing scenarios with sanitized server fixtures for setup, active draw, bonus, final reveal, waiting, result and lost room. Record both seats. | Browser walkthrough and fixtures agree. Document patch, House version and upstream commit with each capture. No production player data. |
| 1. Connect | Create Xcode project, shared scheme, GolfCore package and tests. Bootstrap a guest, start a controlled solo table and attach its socket. | On a real phone using a prefixed HTTPS deployment, see the same room ID via session, state and socket. A different guest cannot read the private room state. |
| 2. Make one turn trustworthy | Add the room store, board, tap selection, basic drag and labeled alternatives. Inject duplicate, late and failed responses. | Opening choices, draw, swap, discard and End Turn work. Reconnect during a move with no duplicate action. |
| 3. Complete Practice | Add all reachable House choices, bonus swaps, scores, final turns, streak presentation, redeal and explicit leave. Compare with the browser. | Finish a win, loss and tie on controlled deals. Force a final-reveal bonus and verify results wait. Resume a live guest session and handle its loss honestly. |
| 4. Prove cross-play | Host and join in both directions, inspect invites, share links and handle full or closed rooms. Test two devices and a browser with separate sessions. | Browser hosts and phone joins, then reverse. Confirm equal scores, correct seat orientation, no leaked card data and recovery after a Wi-Fi change. |
| 5. Prepare a private beta | Test VoiceOver, larger text, Reduce Motion, app switcher, supported screen sizes, slow networks and server restart. Review assets and signing. | A fresh TestFlight install can complete both journeys without developer setup. Document failures, supported modes and access to the staging service. |

### Work after the beta

Deferred product options, not approved A–C tasks. Before scheduling any, approve its own inputs, bounded scope, parity tests and platform checks. Account-specific requirements above apply before enabling those features; guest privacy applies immediately.

| Area | Dependency and release check |
| --- | --- |
| Tutorial and puzzles | Separate tutorial prompts, rule puzzles, daily play and timed Puzzle Rush. Exercise [tutorial lessons](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/tests/test_tutorial_lessons.py) and [race expiry](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/tests/test_puzzle_race.py). A late answer must not advance an expired race. |
| Accounts, progression and stats | Verify guest-to-account behavior, patch resets, profile preferences, streaks, flags, match history and split recaps. Follow [Practice sign-in cases](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/tests/test_practice_signin.py). Compare server data across devices. |
| Friends, invitations and notifications | Map lobby, player and tournament links separately. Require confirmation before joining. Existing [web push](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/tests/test_push.py) needs a native delivery design for APNs, device registration, opt-out and logout. Opening an expired invite must be harmless. |
| Quick Play, Ranked and Rule Draft | Cover queue presence, offers, switching from Practice, void decisions, disconnects, forfeits and separate game and series ratings. Use [Quick Play](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/tests/test_quick_play.py) and [draft tests](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/tests/test_rule_draft.py). Prove no duplicate rating event after reconnect. |
| Custom rules, large tables and spectators | Implement every extra legal decision before advertising its rules. Test 3 and 30 seats, opponent browsing, pinned selections, read-only spectator actions, odds and viewer changes. Clear private state on role changes. |
| Tournaments | Resolve bracket → assigned table → bracket transitions, byes, rematches and eliminated players. Test [tournament behavior](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/tests/test_tournament.py) and explain a vanished in-memory event after restart. |
| Offline modes | Run the experiment below before promising offline parity. Keep results local. |

### Later phase — offline play

After online solo and browser cross-play work, evaluate local execution. The offline demo should cover a cold launch in airplane mode, a full solo deal, force quit, resume and a completed game. Compare two time-bounded prototypes against the same fixtures.

1. **Reuse Python locally.** Inspect the import graph that [offline_table.py](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/offline_table.py) already isolates. Try a bundled interpreter and bundled game code in a development build. Measure startup, installed size, memory, bot response time, energy use and save compatibility on the oldest intended device. Check packaging and [Apple’s software requirements](https://developer.apple.com/app-store/review/guidelines/#software-requirements) before relying on a runtime. Browser CDN behavior is not a deployment plan.
2. **Implement a Swift engine.** Start with deterministic deck order, turn transitions and scoring. Export legal choices and expected outcomes from Python for the same deals. Compare after every move, including negative rounding, pair cancellation, final bonuses and rule interactions. Validate the bot separately using fixed deals and search budgets. Matching rules alone does not establish bot quality.

Select a route only after checking correctness and maintenance effort for a House patch. Preserve the web contract for local play. Solo and pass-and-play saves can resume locally, one-move puzzles are disposable, and offline results earn no XP, ranked credit, server streak or match history. Keep the local table and online room separate when connectivity returns. See [offline tests](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/tests/test_offline_table.py).

## Verification record and next decisions

On the pinned upstream checkout, the following commands passed using an in-memory history database for Python. The browser run initially failed on a newline-sensitive CSS assertion under Windows. Converting top-level web text files to LF in the temporary review copy produced the passing result. No upstream files were changed on GitHub.

| Reference command | Observed |
| --- | --- |
| `python -m unittest discover -s tests -p "test_subpath.py"` | 6 passed |
| `python -m unittest discover -s tests -p "test_server.py"` | 43 passed |
| `python -m unittest discover -s tests -p "test_lifecycle120.py"` | 14 passed |
| `node --test web/frontend.test.cjs` | 141 passed with LF |

This is a targeted upstream baseline. The full Python suite, production service, native app and physical-device behavior were not tested. For release verification and backend changes run the [upstream CI suite](https://github.com/alexslep04/GolfBot/blob/4dd1b2b15bb8ab00a4258a640cb234998fb423c0/.github/workflows/tests.yml) alongside Swift package tests and Xcode UI tests on macOS. Add a compatibility run against both the pinned reference and the candidate backend before each release. Older installed clients can remain in use after a web deployment, so provide a clear update path for incompatible phases.

**Owner decisions (not entry requirements for package work)**

1. Confirm the first demo’s acceptance checks in the linked implementation plan.
2. Choose the first audience and devices. A private iPhone beta can validate the table before committing to iPad layouts and public distribution.
3. Confirm which modes and existing-account features must be present at launch. Decide whether web users must be able to resume a saved game on day one.
4. Name a staging deployment and the person who can coordinate API changes, signing, links and asset permissions.

Keep later features conditional on the actual device and cross-play results.
