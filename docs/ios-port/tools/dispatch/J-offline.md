# Dispatch — Appendix J: offline play (WRITE — new appendix)

Repo: /Users/spencersteadman/Desktop/Code/GolfBot — branch `ssteadman/home-screen-redesign`, HEAD `4b87c8f` (patch 1.7.0). The appendix set was written at `2b39bc0` (patch 1.4.0); offline play came later. Tree is clean except untracked `docs/ios-port/` and `data/`.

Read `docs/ios-port/tools/AUDIT-BRIEF.md` in full first — it is the contract, including the "If you are writing a new appendix" rules. Skim `docs/ios-port/C2-table-interaction.md` for the standard shape. You write exactly one file: `docs/ios-port/J-offline.md`.

## Your scope (from the brief's ownership table)

Playing with no connection: what is kept, the on-device game engine and its interface, saved games, and every offline state of the UI.

## Hints — verified facts at 4b87c8f (re-verify, then cite)

- `offline_table.py` is the entry: SCHEMA = 1, TOKEN = "offline", PREFIX = "offline-", BOT_PAUSE = 0.45, GUESS_PAUSE = 0.1. Three table kinds: Play Solo's run against Golfbot (`start`), Pass & Play (`pass_play`), rule puzzles (`puzzle`). Saved games: `saved`/`resume`; a puzzle is one move long and is not saved. One table at a time. Nothing an offline game does is saved to the server.
- `offline_bundle.py`: Pyodide pinned at `https://cdn.jsdelivr.net/pyodide/v314.0.8/full/`; the repo's own Python (30 modules, ~14,955 lines — the full import closure of offline_table) bundled as one JSON; RULES.md kept as a data file; the bundle version is a sha256 of the files.
- `web/offline-worker.js`: loads Pyodide, writes the bundle into the worker FS, imports offline_table; answers the page as the server would — `{id, call, args}` in, `{id, result}` out, result = the table as the page draws it; Golfbot's moves are made on-device too, pushed as `{push}`, REACTION_DELAY = 900 ms; every result carries `kept` (= `table.saved()`).
- `web/offline.js` (275 lines): fetches and keeps the page's own files plus the bundle once the page is up; `web/sw.js` hands them back when the site cannot be reached (ENGINE_HOST cdn.jsdelivr.net, ENGINE_PATH /pyodide/).
- `tests/test_offline_table.py` loads the engine the way the browser does — read it.
- UI offline states: grep `offline` across `web/app.js`, `web/board.js`, `web/sw.js` — what the UI shows when there is no connection, which modes are still playable, what is hidden or disabled.

## Task

Write the appendix from scratch at `4b87c8f`: what is kept and how (service worker, bundle, versions); the engine's full interface (every call the page can make, its args, its result shape, its errors); the three table kinds and what each needs; saved games (schema, when written, when resumed, what happens on a patch change); Golfbot's on-device behaviour (pauses, emote reactions); every offline state of every screen; and the edge cases (first visit offline, bundle stale vs page, resume after patch, reduced data). F owns puzzle rules and J owns only what offline needs of them — cite F. C1/C2 own the table visuals — cite them.

## Required final sections (per the brief)

- "Changes since 1.4.0 (2b39bc0 → 4b87c8f)": list each feature as *Added* with the patch version that introduced it. Audited commit-by-commit afterwards — do not omit anything small.
- "Open items": UNVERIFIED things, Quirks, Dead code, owner questions.

## Done when

- `python3 docs/ios-port/tools/reanchor.py check 4b87c8f docs/ios-port/J-offline.md` prints `J-offline.md: 0 still marked ⚠, 0 outside their file` and exits 0.
- Your final report per the brief (≤400 words).
