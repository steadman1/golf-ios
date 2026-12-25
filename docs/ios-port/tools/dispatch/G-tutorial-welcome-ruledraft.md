# Dispatch — Appendix G: tutorial, welcome, rule draft (WRITE — new appendix)

Repo: /Users/spencersteadman/Desktop/Code/GolfBot — branch `ssteadman/home-screen-redesign`, HEAD `4b87c8f` (patch 1.7.0). The appendix set was written at `2b39bc0` (patch 1.4.0); these features mostly did not exist then. Tree is clean except untracked `docs/ios-port/` and `data/`.

Read `docs/ios-port/tools/AUDIT-BRIEF.md` in full first — it is the contract, including the "If you are writing a new appendix" rules. Skim `docs/ios-port/C2-table-interaction.md` for the standard shape. You write exactly one file: `docs/ios-port/G-tutorial-welcome-ruledraft.md`.

## Your scope (from the brief's ownership table)

The Tutorial and its coach and lessons, the newcomer's welcome, limited-time-mode intro sheets, Rule Draft.

## Hints (verify before trusting)

- Find the tutorial code: `grep -rni 'tutorial' server.py web/*.js` — where lessons live, how the coach steps a player through, every lesson and every string it shows, how completion is recorded (server and client storage).
- `rule_draft.py` — what Rule Draft is, how a draft is set up, played and scored, its screens and contract.
- The newcomer's welcome and any limited-time-mode intro sheets: who sees them, when, once or always, how they are dismissed, every string.
- Boundary: D1 owns what's-new; if the welcome and what's-new touch, document yours and write `See D1 §n` (or vice versa — check the ownership table and say which you did).
- Which patch introduced each feature: `patches.py` plus `git log --oneline --grep=<feature>`.

## Task

Write the appendix from scratch at `4b87c8f`. For every feature: entry points, every screen and state, every string verbatim, layout and styling (exact CSS values), motion, input, the server contract it uses (request/response shapes with field types, error statuses and messages), client state and storage, timers, and edge cases (offline, signed out, returning player, small screens, reduced motion). Porting notes wherever the web relies on something browser-specific.

## Required final sections (per the brief)

- "Changes since 1.4.0 (2b39bc0 → 4b87c8f)": list each feature as *Added* with the patch version that introduced it. Audited commit-by-commit afterwards — do not omit anything small.
- "Open items": UNVERIFIED things, Quirks, Dead code, owner questions.

## Done when

- `python3 docs/ios-port/tools/reanchor.py check 4b87c8f docs/ios-port/G-tutorial-welcome-ruledraft.md` prints `G-tutorial-welcome-ruledraft.md: 0 still marked ⚠, 0 outside their file` and exits 0.
- Your final report per the brief (≤400 words).
