# Dispatch — Appendix D2: lobbies, stats, tournaments (UPDATE)

Repo: /Users/spencersteadman/Desktop/Code/GolfBot — branch `ssteadman/home-screen-redesign`, HEAD `4b87c8f` (patch 1.7.0), 128 commits past `2b39bc0` (patch 1.4.0). Tree is clean except untracked `docs/ios-port/` and `data/`.

Read `docs/ios-port/tools/AUDIT-BRIEF.md` in full first — it is the contract. You write exactly one file: `docs/ios-port/D2-screens-lobbies-stats-tournaments.md`.

## Your scope (from the brief's ownership table)

Play with Friends, the live table connection, account, Match history, leaderboard and stats pages, patch notes and rules pages, `navigate()` and every global listener, routing and boot, tournaments (client: `tournament.js`).

## Hints (verify before trusting)

- Your old scope was `web/app.js:2227-4209` and all of `web/tournament.js`; app.js grew ~2,500 lines and tournament.js is 918 lines at HEAD — re-derive the ranges.
- New since 1.4.0 that may be yours: accounts changes, friend/challenge entry points into Play with Friends (H owns friends and challenges themselves), tournament changes (bracket UI, entry), stats pages for new modes (puzzles, tutorial), routing changes for new pages.
- The live table connection section must stay consistent with A's WebSocket schema — cite A where the contract lives.

## Task

1. Resolve every ⚠ — your list is the `## D2-screens-lobbies-stats-tournaments.md` section of `docs/ios-port/tools/reanchor-report.md`. For each: read the code at `4b87c8f`, update the text, re-cite, delete the ⚠.
2. Walk the whole scope diff: `git diff 2b39bc0 4b87c8f -- web/app.js web/tournament.js` plus your screens' CSS. Every screen, state, string, route and listener since 1.4.0 is documented exactly.
3. Header: verified against `4b87c8f` (patch 1.7.0); fix stale line ranges.
4. Keep existing `##` numbers; new sections at the end (before the two required final sections).
5. "Changes since 1.4.0" section per the brief.

## Done when

- `python3 docs/ios-port/tools/reanchor.py check 4b87c8f docs/ios-port/D2-screens-lobbies-stats-tournaments.md` prints `D2-screens-lobbies-stats-tournaments.md: 0 still marked ⚠, 0 outside their file` and exits 0.
- Both required final sections present.
- Your final report per the brief (≤400 words).
