# Dispatch — Appendix C2: table interaction (UPDATE)

Repo: /Users/spencersteadman/Desktop/Code/GolfBot — branch `ssteadman/home-screen-redesign`, HEAD `4b87c8f` (patch 1.7.0), 128 commits past `2b39bc0` (patch 1.4.0). Tree is clean except untracked `docs/ios-port/` and `data/`.

Read `docs/ios-port/tools/AUDIT-BRIEF.md` in full first — it is the contract. You write exactly one file: `docs/ios-port/C2-table-interaction.md`.

## Your scope (from the brief's ownership table)

Move derivation, pointer input, taps, drags, the confirm step, new rule interactions (burn, lock, peek and the like), swipes, the rules sheet, the table menu, leaving, void offers, keyboard, haptics at the table.

## Hints (verify before trusting)

- Your old scope was `web/board.js` 1922–2869 plus its helpers and the handlers in `web/app.js`; board.js is now 5,405 lines — re-derive the ranges (C1 owns the rendering half).
- Nine new rules since 1.4.0 (see `git log --oneline 2b39bc0..4b87c8f` and match_settings.py): each one's interaction at the table is yours — what a tap does, what the confirm step looks like, what is sent, what comes back, how the board reacts (cite C1 for the visuals).
- The move clock changes what "your move" means for input — document it here if it gates interaction, and in A §timers for the server side.
- gamepad.js is E's; cite it for controller input at the table, document the table's responses.

## Task

1. Resolve every ⚠ — your list is the `## C2-table-interaction.md` section of `docs/ios-port/tools/reanchor-report.md`. For each: read the code at `4b87c8f`, update the text, re-cite, delete the ⚠.
2. Walk the whole scope diff: `git diff 2b39bc0 4b87c8f -- web/board.js web/app.js web/ui.js` plus the table's interactive CSS. Every gesture, threshold, timing and edge case since 1.4.0 is documented exactly (thresholds in px/rem/ms, strings verbatim).
3. Header: verified against `4b87c8f` (patch 1.7.0); fix stale line ranges.
4. Keep existing `##` numbers; new sections at the end (before the two required final sections).
5. "Changes since 1.4.0" section per the brief.

## Done when

- `python3 docs/ios-port/tools/reanchor.py check 4b87c8f docs/ios-port/C2-table-interaction.md` prints `C2-table-interaction.md: 0 still marked ⚠, 0 outside their file` and exits 0.
- Both required final sections present.
- Your final report per the brief (≤400 words).
