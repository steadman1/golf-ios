# Brief: carrying the iOS-port appendices forward to a new commit of the game

Read this whole file before you start. It is the shared part of your task; the message that
sent you here names your one appendix and its scope.

## What this is for

GolfBot (this repository) is an online, heavily customized six-card Golf: a Python server
(`server.py` and the modules beside it) and a no-build browser client in `web/`. The client is
being ported to a **native SwiftUI iOS app that must match the web version exactly**: every
screen, string, color, size, timing, gesture threshold and edge case. "Close enough" is a defect.

`docs/ios-port/` is the reference the implementer (an AI coding agent that has never seen this
code) will build from. Each appendix is a precise, cited extraction of what the web game does in
one area. The set was written at commit **`2b39bc0` (patch 1.4.0)**. The game is now at commit
**`4b87c8f` (patch 1.7.0)**: 128 commits later, with the client more than doubled in size. Your
job is to make **one appendix true at `4b87c8f`**, so that nothing added, changed or removed
since 1.4.0 is lost in the port.

The working tree is checked out at `4b87c8f` and is clean. `git log --oneline 2b39bc0..4b87c8f`
lists the 128 commits; their messages say what each was for.

## Hard rules

1. **Write only your one appendix file.** Do not edit source code, tests, other appendices,
   `DESIGN.md`, or anything under `tools/`. Do not commit, stash, branch or push. Do not write
   under `data/`.
2. **Never guess.** Every statement comes from code you read at `4b87c8f`. If you could not
   confirm something, write `UNVERIFIED:` followed by exactly what to check and where.
3. **Cite everything** as `file:line` or `file:first-last` at `4b87c8f` (for example
   `board.js:103-106`, `style.css:2649`, `server.py:1557`). Bare file names mean `web/<name>`
   for client files and the repository root for Python.
4. **Exact values, not descriptions.** Lengths with their unit (`rem`, `px`, `%`), durations in
   ms, easing curves with their numbers, colors as written (and the token they come from),
   thresholds, limits, z-order, font sizes and weights. **Every user-visible string verbatim in
   backticks**, with the condition under which it shows. Every state of a control (enabled,
   disabled, pressed, loading, empty, error). Every branch of a conditional that changes what a
   player sees.
5. **Describe behavior, not just markup.** For each thing: what it looks like, when it appears,
   what it does when touched, what it sends to the server, what the server answers, what changes
   on screen and how it animates.
6. **Save as you go.** Write each section to the file when it is done. If you are cut off, what
   is on disk must already be useful and internally consistent.
7. Do not prescribe Swift architecture. Where the web relies on something browser-specific (CSS
   layout tricks, DOM measurement, service workers, `localStorage`, hover), state the
   *observable result* a native app must reproduce, in a short "porting note".

## Tools

- `git diff 2b39bc0 4b87c8f -- <path>` — what changed in a file. Add `-w` to ignore re-indentation,
  `--stat` for size, `-U30` for context.
- `git show 2b39bc0:<path>` — the old version of a file (pipe through `sed -n 'A,Bp'`).
- `git log --oneline 2b39bc0..4b87c8f -- <paths>` and `git show <commit> --stat` — why a change was made.
- `python3 docs/ios-port/tools/reanchor.py map 2b39bc0 4b87c8f <file> <line[-line]>` — where old
  lines are now, and whether they changed.
- `docs/ios-port/tools/reanchor-report.md` — every citation in your appendix that went stale,
  with a hint to where the code moved.
- `python3 docs/ios-port/tools/reanchor.py check 4b87c8f docs/ios-port/<your file>` — must end
  at `0 still marked ⚠, 0 outside their file`.
- You may run read-only experiments (for example a `python3 -c` that imports a module and prints
  a value, or `node` evaluating a pure function) to confirm a fact. Never start the real server
  against the repository's `data/` directory. `tests/test_server.py` shows how to build an app
  on a temporary store with FastAPI's `TestClient`.
- The old appendix set is archived at `docs/ios-port-baseline-1.4.0.tar.gz` if you need to see
  what a file said before the citations were carried.

## If you are updating an existing appendix

The citations in your file have already been carried across mechanically:

- A citation whose lines did not change now has its **new** line numbers. Trust but spot-check.
- A citation followed by **⚠** still has its **old** numbers: the code it pointed at was edited,
  deleted or added to. These are exactly the places where your appendix may now be wrong.

Do these, in this order:

1. **Resolve every ⚠.** Read the code at `4b87c8f` (the report's hint says where it went), bring
   the text beside the citation up to date, give the citation its new numbers, delete the ⚠.
   If the feature was removed, delete its text and leave one line: `Removed in <patch>: <what>`.
2. **Walk the whole diff of your scope**, top to bottom, not just the marked places. Everything
   added or changed in your scope must be documented: in the existing section it belongs to, or
   in a new section. Code that moved to another file is still yours if the behavior is yours.
3. **Keep existing `##` section numbers exactly as they are.** Other documents refer to them
   ("C2 §6", "A §4"). Add new `##` sections with the next free numbers after the current last
   one; never renumber. Within a section you may add, reorder and renumber `###` subsections.
4. Update the header of the file to say it is verified against `4b87c8f` (patch 1.7.0), and fix
   any scope description that names old line ranges.

## If you are writing a new appendix

Follow the shape of the existing ones (skim `C2-table-interaction.md` for the standard): a
header naming scope and conventions, a numbered `##` section per screen/flow/subsystem,
tables for enumerations (states, strings, endpoints, fields, constants), then a "Porting notes"
section, then "Open items" for `UNVERIFIED` things and quirks. Document, for every feature:
entry points, every screen and state, every string, layout and styling (exact CSS values),
motion, input, the server contract it uses (request and response shapes with field types and
meaning, error statuses and messages), client state and storage, timers, and edge cases
(offline, signed out, debug server, small screens, reduced motion).

## Every appendix ends with these two sections

**Last-but-one `##`: "Changes since 1.4.0 (`2b39bc0` → `4b87c8f`)".** A list, grouped
*Added / Changed / Removed*, of every difference in your scope that a player could notice or
that changes what the client must send, receive or store. One line each, with the section
(`§n.m`) that now documents it and, where you know it, the commit that made it. For a new
appendix, list each feature as *Added* with its patch version. This list is audited
commit-by-commit afterwards, so do not leave things out because they seem small.

**Last `##`: "Open items".** `UNVERIFIED` things, behavior that looks accidental (label it
**Quirk**), dead code (label it **Dead**), and questions only the game's owner can answer.

## Units and tokens you will meet (details are Appendix B's)

- `1rem = 10 × --u`. `--u` is `min(1px, 100vw/402)` on pages and
  `min(100vw/402, 100dvh/880, 1.5px)` at the table (wide table: `min(100vw/620, 100dvh/960, 1.6px)`
  under `(min-width: 760px) and (hover: hover)`). Re-check these numbers if your scope includes them.
- Colors are CSS custom properties that change per theme (`--p1`, `--fw`, `--paper`, `--ink`, …).
  Name the token; Appendix B maps tokens to values per theme.
- Icons are SF Symbols drawn as stickers (`icon(name, size)` in `ui.js`).

## Who owns what (cite the owner instead of repeating it)

| Appendix | Owns |
|---|---|
| `A-server-contract.md` | Transport, identity, sessions, the index of every route, the WebSocket, the table snapshot schema, moves and game flow, the rules catalogue, timers and the move clock, presence, invitations, queues (Ranked, Quick Play), spectating, tournaments (server side), accounts, preferences, read-only data endpoints, push |
| `B-design-system.md` | Units, tokens and themes (Original, Poker, Night Golf, Pool, Focus), typography and fonts, the sticker primitive and its rough edge, shared components, backdrops, global motion, icons, the asset inventory, design tools |
| `C1-table-rendering.md` | The table's layout, cards and custom card faces as drawn, the view model, the motion engine, state-change animation (flips, flights, deal, burn), score tags, rule stickers, the clock as drawn, prompts and chrome, emotes on the table, results and graphs, opponent cycling |
| `C2-table-interaction.md` | Move derivation, pointer input, taps, drags, the confirm step, new rule interactions (burn, lock, peek and the like), swipes, the rules sheet, the table menu, leaving, void offers, keyboard, haptics at the table |
| `D1-screens-home-setup.md` | `app.js` shared helpers, the emote bar and its editor, presence/queue/invite banners and pills, what's-new, the Notifications page and its history, Settings, themes sheet, debug tools, match setup, the old Spectate list, Pass & Play |
| `D2-screens-lobbies-stats-tournaments.md` | Play with Friends, the live table connection, account, Match history, leaderboard and stats pages, patch notes and rules pages, `navigate()` and every global listener, routing and boot, tournaments (client: `tournament.js`) |
| `E-controller-prefs-push-tests.md` | Preferences and client storage, haptics, device detection, game controllers, web push and the service worker's push role, the privacy page, the automated tests as a parity checklist, accessibility affordances |
| `F-puzzles.md` | Daily Puzzle, Rule Puzzles and their levels, Puzzle Rush, PuzzleBot: server and client, at the table and on the home screen |
| `G-tutorial-welcome-ruledraft.md` | The Tutorial and its coach and lessons, the newcomer's welcome, limited-time-mode intro sheets, Rule Draft |
| `H-social-progression.md` | Friends, challenges, invite links, Flags (achievements), claims and drops, Your Deck (choosing card designs), profiles, Ranked splits and the split recap, records and progression changes |
| `I-home-tabs.md` | The five-tab home screen: its pager, navigation bar and tab bar, the Play tab and Start a Game, Watch, Aces |
| `J-offline.md` | Playing with no connection: what is kept, the on-device game engine and its interface, saved games, and every offline state of the UI |

If something in your scope is owned by another appendix, write one line saying so
(`See H §3`) rather than documenting it twice. If you find something nobody owns, document it
yourself and say so in your final report.

## Your final report (your last message, 400 words at most)

1. Which sections you changed, added or marked removed (one line each).
2. Numbers: ⚠ resolved, remaining `UNVERIFIED`, lines in the file now.
3. Anything the old appendix stated that the code contradicts.
4. The five things in your scope most likely to be ported wrongly, and why.
5. Anything you noticed outside your scope that its owner must not miss.

Do not paste the appendix into the report. The file is the deliverable.
