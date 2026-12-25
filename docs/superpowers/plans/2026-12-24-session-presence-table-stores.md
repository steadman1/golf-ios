# Session, Presence and Table Stores Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Give the coming screens one object each for who the player is, what is going on around them, and the table they are at, behaving as the web client does.

**Architecture:** Three `@MainActor @Observable` classes in `GolfKit/Sources/GolfAPI/Stores/`, built on the existing `APIClient`, `MoveSender` and `TableConnection`. They import no Apple UI framework, so they build and test on Windows. Anything to tell the player goes out through one `notify: (String) -> Void`, which the app connects to `ToastCenter`.

**Tech Stack:** Swift 6, Observation, Swift Testing.

**Spec:** [`ROADMAP.md`](../../ios-port/ROADMAP.md) M1 item 5; [`DESIGN.md`](../../ios-port/DESIGN.md) §5.3, §6.2, §9.3. The web source at GolfBot `5b0f48f` decides behaviour.

## Global Constraints

- The app behaves as the web does (Alex, 24 December 2026).
- No silent failures: every failed action the player took produces a message.
- iOS 18, macOS 15, Swift 6 strict concurrency. No force unwraps, no `Bool?`, no `print`. Lines of 100 or fewer.
- `GolfCore` and `GolfAPI` build on Windows and Linux.

DESIGN puts `TableStore` in `GolfTable`. It goes in `GolfAPI` here because `GolfTable` needs SwiftUI and could not be tested on Windows. It draws nothing.

## Review Focus

- A session refresh that was asked for before the player sat down answers after it: the player stays at the table.
- A presence answer asked for before the player joined or left a queue arrives after it: the newer choice stands.
- A session refresh fails: the player keeps their name and table.
- A move's answer arrives after the player left the table: nothing changes.
- A flip is tapped while another move is on its way: it is kept and sent, not lost.

---

### Task 1: Words for every failure, and the web's rule for equal versions

**Files:** Modify `GolfAPI/APIError.swift`, `GolfAPI/TableConnection.swift`, `GolfCore/Logic/RoomStore.swift`. Test `APIClientTests.swift`, `RoomStoreTests.swift`, `TableConnectionTests.swift`, `LiveServerTests.swift`.

**Interfaces:** Produces `APIError.message: String`; `RoomStore.accept(_:) -> Bool`; `TableConnection.Event.snapshot(TableSnapshot)`. Removes `SnapshotSource` and `RoomStore`'s pending request: the web is busy until the answer comes, whatever the socket says, so `TableStore` holds that.

- [x] Test `everyFailureHasWordsForThePlayer`: a refusal gives its `detail`; `.notConnectedToInternet` gives `You're offline.`; any other unreachable gives `Can't reach Golf. Check your connection.` (offline.js:36-40); the rest give `The server could not complete the request.`
- [x] Test `onlyAnOlderTableIsRefused`: a snapshot of the same version is taken (app.js:3578).
- [x] See them fail, implement, see `GolfCoreTests` and `GolfAPITests` pass, commit.

### Task 2: What the server says about the player and those around them

**Files:** Create `GolfCore/Models/Presence.swift`, `Fixtures/answers/*.json`. Modify `Session.swift`, `Queue.swift`, `Endpoint.swift`, `tools/ios/capture_snapshots.py`. Test `GolfCoreTests/PresenceTests.swift`.

**Interfaces:** Produces `Account(displayName, uniqueName)`, `Session.account: Account?`, `Session.raceWindow`, `Session.draftWindow`; `Avatar(id, name, isSelectable)`; `QueueCounts`; `QueueAnswer(status, counts)`; `Presence`; endpoints `.avatars`, `.presence(as:visible:)`. The three queue endpoints answer `QueueAnswer`.

- [x] Capture a session, the avatars, and presence while idle, invited, waiting, offered and matched. Leave the tokens and nonce out.
- [x] Test that each decodes to the right queue status, invitation and counts, and that the scanner finds no secrets.
- [x] See them fail, implement, see them pass, commit.

### Task 3: `SessionStore`

**Files:** Create `GolfAPI/Stores/SessionStore.swift`. Test `GolfAPITests/SessionStoreTests.swift`.

**Interfaces:** Produces `SessionStore(client:storage:)` with `session`, `player: Identity`, `avatars`, `tableID`; `open() async throws`; `rename(_:)`; `chooseAvatar(_:)`; `sit(at:)`; `stand(from:)`; protocol `DeviceStorage`.

- [x] Test the name rule (app.js:5770-5778): the account's, else this device's (`golf-name`), else the server's.
- [x] Test the avatar rule: this device's (`golf-avatar`) if it is still selectable, else the server's.
- [x] Test the two session lines of Review Focus, and that standing up from another table changes nothing.
- [x] See them fail, implement, see them pass, commit.

### Task 4: `PresenceStore`

**Files:** Create `GolfAPI/Stores/PresenceStore.swift`. Test `GolfAPITests/PresenceStoreTests.swift`.

**Interfaces:** Consumes `SessionStore`. Produces `PresenceStore(client:session:clock:notify:openTable:)` with `presence`, `queue`, `counts`, `problem: String?`; `setActive(_:)`; `poll()`; `join(_:)`, `leave()`, `answer(accept:)`, each returning whether it worked.

- [x] Test the pace (app.js:5799-5806): every 5000 ms; every 1500 ms while queued, offered, in a tournament or waiting on a challenge; nothing while inactive; at once on return.
- [x] Test joining, leaving (gone at once, count one fewer), and a failed leave (asks again, then says why).
- [x] Test the stale-answer line of Review Focus, notices, and a match opening its table once with the web's greeting (app.js:1352).
- [x] Test that a failed poll sets `problem` and a good one clears it.
- [x] See them fail, implement, see them pass, commit.

### Task 5: `TableStore`

**Files:** Create `GolfAPI/Stores/TableStore.swift`. Test `GolfAPITests/TableStoreTests.swift`.

**Interfaces:** Consumes `SessionStore`, `TableConnection`, `MoveSender`. Produces `TableStore(table:connection:client:session:notify:)` with `table`, `connection`, `isSending`, `selection: [CardRef]`; `follow()`; `setActive(_:)`; `send(_:) -> Bool`; `emote(_:)`; `offerVoid()`; `answerVoid(accept:)`; `leave() -> Bool`; `close()`.

- [x] Test sending (app.js:3866-3903): one move at a time; failure says why and is not repeated; the selection clears, and after a flip the one card that can move is selected.
- [x] Test the kept flip (board.js:3879-3884, 3926-3932): only the latest waits, and it goes only if still legal.
- [x] Test `Reconnecting to the table…` once, only after the table was live and in front.
- [x] Test the after-leaving line of Review Focus, and that a failed leave says why and stays.
- [x] See them fail, implement, see them pass, commit.

### Task 6: Against a real server

**Files:** Modify `LiveServerTests.swift`, `ROADMAP.md`, `PARITY.md`.

- [x] Play the existing live games through the three stores.
- [x] Run all suites and the linter, then one fresh review of the whole change. Commit.

## Left for later milestones

These need preferences, screens or later features: automatic accepting of matches, "someone joined" messages, hiding an offer at a live table (M6); confirmation before leaving, the results buttons' wait, the sender's own emote showing at once (M4–M5); offline tables and following a Puzzle Rush (M7); following a tournament match (M8). After a server restart, `SessionStore` learns that its table is gone at the next refresh, where the web learns at once (M6).

## Changed after review

- `TableStore` reads the connection itself, from the first `setActive(true)`. There is no `follow()` for a view to cancel by accident.
- A failure is told even after the page has gone. A late snapshot still changes nothing.
- `SessionStore.rename(_:)` is `async throws`: an account's name is changed on the server.
- A match opens unless its table was already opened. Having the seat is not enough, because a refreshed session names the table before the player has seen it.
