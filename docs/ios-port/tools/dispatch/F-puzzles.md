# Dispatch — Appendix F: puzzles (WRITE — new appendix)

Repo: /Users/spencersteadman/Desktop/Code/GolfBot — branch `ssteadman/home-screen-redesign`, HEAD `4b87c8f` (patch 1.7.0). The appendix set was written at `2b39bc0` (patch 1.4.0); puzzles mostly did not exist then. Tree is clean except untracked `docs/ios-port/` and `data/`.

Read `docs/ios-port/tools/AUDIT-BRIEF.md` in full first — it is the contract, including the "If you are writing a new appendix" rules. Skim `docs/ios-port/C2-table-interaction.md` for the standard shape: header with scope and conventions, numbered `##` sections, tables for enumerations, verbatim strings, exact values. You write exactly one file: `docs/ios-port/F-puzzles.md`.

## Your scope (from the brief's ownership table)

Daily Puzzle, Rule Puzzles and their levels, Puzzle Rush, PuzzleBot: server and client, at the table and on the home screen.

## Hints (verify before trusting)

- Server side: `rule_puzzles.py`, `puzzle.py`, `puzzle_race.py`, `practice_save.py`, `rule_help.py`, and the puzzle routes in `server.py` (find them with `grep -n 'puzzle' server.py`). How daily puzzles are chosen, how levels progress, what Puzzle Rush is and how a run is scored and kept.
- Client side: the puzzle code in `web/app.js` and wherever puzzles are entered from (home tabs — I owns the tab shell; document your entry points and cite I for the shell).
- Offline: puzzles are playable with no connection (`offline_table.py` puzzle mode). J owns the offline engine and its interface — document what a puzzle needs from it and cite J; do not re-document the engine.
- PuzzleBot: who it is, what it does, every string it says, when.
- Which patch introduced each feature: `patches.py` (the PATCHES list) plus `git log --oneline --grep=<feature>`.

## Task

Write the appendix from scratch at `4b87c8f`. For every feature: entry points, every screen and state, every string verbatim, layout and styling (exact CSS values, cite style.css), motion, input, the server contract it uses (request/response shapes with field types, error statuses and messages), client state and storage, timers, and edge cases (offline, signed out, debug server, small screens, reduced motion). Porting notes wherever the web relies on something browser-specific.

## Required final sections (per the brief)

- "Changes since 1.4.0 (2b39bc0 → 4b87c8f)": list each feature as *Added* with the patch version that introduced it. This list is audited commit-by-commit afterwards — do not leave things out because they seem small.
- "Open items": UNVERIFIED things, Quirks, Dead code, owner questions.

## Done when

- Every citation in the file is a real `file:line` at `4b87c8f`: `python3 docs/ios-port/tools/reanchor.py check 4b87c8f docs/ios-port/F-puzzles.md` prints `F-puzzles.md: 0 still marked ⚠, 0 outside their file` and exits 0.
- Your final report per the brief (≤400 words).
