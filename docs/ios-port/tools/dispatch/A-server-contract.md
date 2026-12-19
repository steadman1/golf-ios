# Dispatch — Appendix A: server contract (UPDATE)

Repo: /Users/spencersteadman/Desktop/Code/GolfBot — branch `ssteadman/home-screen-redesign`, HEAD `4b87c8f` (patch 1.7.0), 128 commits past `2b39bc0` (patch 1.4.0), when the appendix set was written. Tree is clean except untracked `docs/ios-port/` and `data/`.

Read `docs/ios-port/tools/AUDIT-BRIEF.md` in full first — it is the contract (hard rules, citation style, "never guess", section numbering, the two required final sections, report format). You write exactly one file: `docs/ios-port/A-server-contract.md`.

## Your scope (from the brief's ownership table)

Transport, identity, sessions, the index of every route, the WebSocket, the table snapshot schema, moves and game flow, the rules catalogue, timers and the move clock, presence, invitations, queues (Ranked, Quick Play), spectating, tournaments (server side), accounts, preferences, read-only data endpoints, push.

## Hints (verify before trusting)

- `server.py` is now 6,162 lines; the appendix header still says 3,236 — fix it, and fix any other stale size claims.
- Enumerate routes at HEAD yourself (`grep -n '@app\.' server.py` plus mounted routers) and reconcile against the appendix's route index; every new endpoint since 1.4.0 belongs here.
- Supporting modules at HEAD: match_settings.py, game.py, scoring.py, bot.py, rule_help.py, rule_puzzles.py, puzzle.py, puzzle_race.py, tournament.py, records.py, player_stats.py, progression.py, accounts.py, friends.py, flags.py, claims.py, drops.py, splits.py, glicko.py, patches.py.
- New server-side since 1.4.0 that you will almost certainly meet: puzzle endpoints, tutorial, Quick Play queue, friends and challenges, flags/claims/drops, Ranked splits, accounts, the move clock, offline support (GOLFBOT_OFFLINE). Find them via `git diff --stat 2b39bc0 4b87c8f` and `git log --oneline 2b39bc0..4b87c8f`, not from memory.

## Task

1. Resolve every ⚠ in your file — your list is the `## A-server-contract.md` section of `docs/ios-port/tools/reanchor-report.md`. For each: read the code at `4b87c8f` where the report hints it went, update the text beside the citation, give the citation its new numbers, delete the ⚠. Feature removed: replace the text with `Removed in <patch>: <what>`.
2. The check also flags two citations to `cloudflare-sharing.ps1:47` (the file is gone): find what replaced it (README.md, docs/raspberry-pi.md, deploy/) or drop the citation.
3. Walk the whole scope diff top to bottom (`git diff 2b39bc0 4b87c8f -- server.py match_settings.py game.py scoring.py bot.py rule_help.py rule_puzzles.py puzzle.py puzzle_race.py tournament.py records.py player_stats.py progression.py accounts.py friends.py flags.py claims.py drops.py splits.py patches.py`). Everything added/changed/removed that a client can observe — a route, a field, a status, a string, a timer — is documented in its existing section or a new `##` section with the next free number.
4. Header: say verified against `4b87c8f` (patch 1.7.0); fix scope line ranges.
5. Keep existing `##` numbers exactly; add new sections only at the end (before the two required final sections).
6. "Changes since 1.4.0" section: Added/Changed/Removed, one line each, with the § that now documents it and the commit where known. This list is audited commit-by-commit afterwards — do not omit anything small.

## Done when

- `python3 docs/ios-port/tools/reanchor.py check 4b87c8f docs/ios-port/A-server-contract.md` prints `A-server-contract.md: 0 still marked ⚠, 0 outside their file` and exits 0.
- Both required final sections present.
- Your final report per the brief (≤400 words).
