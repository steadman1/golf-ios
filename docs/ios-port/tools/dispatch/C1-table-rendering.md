# Dispatch — Appendix C1: table rendering (UPDATE)

Repo: /Users/spencersteadman/Desktop/Code/GolfBot — branch `ssteadman/home-screen-redesign`, HEAD `4b87c8f` (patch 1.7.0), 128 commits past `2b39bc0` (patch 1.4.0). Tree is clean except untracked `docs/ios-port/` and `data/`.

Read `docs/ios-port/tools/AUDIT-BRIEF.md` in full first — it is the contract. You write exactly one file: `docs/ios-port/C1-table-rendering.md`.

## Your scope (from the brief's ownership table)

The table's layout, cards and custom card faces as drawn, the view model, the motion engine, state-change animation (flips, flights, deal, burn), score tags, rule stickers, the clock as drawn, prompts and chrome, emotes on the table, results and graphs, opponent cycling.

## Hints (verify before trusting)

- `web/board.js` is now 5,405 lines (your scope was `board.js:1-1921` at 1.4.0 — the file grew; re-derive your range, C2 owns the interaction half). `web/motion.js` is 327 lines. Table CSS lives in `web/style.css` (12,144 lines now).
- New since 1.4.0 that is yours: the move clock as drawn, new rule stickers (burn, lock, peek and the like — C2 owns their interaction), puzzle table variants (F owns the puzzle flow — you own how a puzzle table looks), the Pool theme at the table, custom card faces.
- The view model section must match what C2 and the offline worker feed it — cite their sections where the feed comes from them.

## Task

1. Resolve every ⚠ — your list is the `## C1-table-rendering.md` section of `docs/ios-port/tools/reanchor-report.md`. For each: read the code at `4b87c8f`, update the text, re-cite, delete the ⚠.
2. Walk the whole scope diff: `git diff 2b39bc0 4b87c8f -- web/board.js web/motion.js` plus the table sections of `web/style.css`. Everything a player can see change on the table since 1.4.0 is documented: what it looks like, exact sizes/colors/durations/easings, when it fires, what triggers it.
3. Header: verified against `4b87c8f` (patch 1.7.0); fix stale line ranges in the scope description.
4. Keep existing `##` numbers; new sections at the end (before the two required final sections).
5. "Changes since 1.4.0" section per the brief.

## Done when

- `python3 docs/ios-port/tools/reanchor.py check 4b87c8f docs/ios-port/C1-table-rendering.md` prints `C1-table-rendering.md: 0 still marked ⚠, 0 outside their file` and exits 0.
- Both required final sections present.
- Your final report per the brief (≤400 words).
