# Dispatch — Appendix H: social & progression (WRITE — new appendix)

Repo: /Users/spencersteadman/Desktop/Code/GolfBot — branch `ssteadman/home-screen-redesign`, HEAD `4b87c8f` (patch 1.7.0). The appendix set was written at `2b39bc0` (patch 1.4.0); most of this did not exist then. Tree is clean except untracked `docs/ios-port/` and `data/`.

Read `docs/ios-port/tools/AUDIT-BRIEF.md` in full first — it is the contract, including the "If you are writing a new appendix" rules. Skim `docs/ios-port/C2-table-interaction.md` for the standard shape. You write exactly one file: `docs/ios-port/H-social-progression.md`.

## Your scope (from the brief's ownership table)

Friends, challenges, invite links, Flags (achievements), claims and drops, Your Deck (choosing card designs), profiles, Ranked splits and the split recap, records and progression changes.

## Hints (verify before trusting)

- Server modules: `friends.py`, `flags.py`, `claims.py`, `drops.py`, `progression.py`, `splits.py`, `records.py`, `glicko.py`, `rerate_152.py`, `player_stats.py`, `match_history.py`, `avatars.py` — and their routes in `server.py` (`grep -n` each name).
- Client: the social and progression UI in `web/app.js` (friends list, challenges, invite links, Flags display, Your Deck, profiles, split recap). Entry points from the home tabs are I's shell — document yours and cite I.
- Your Deck: how card designs are chosen, stored, applied at the table (C1 owns how a face is drawn; you own the choosing and the data).
- Ranked splits: what a split is, how one starts and ends, the recap screen, every string.
- Which patch introduced each feature: `patches.py` plus `git log --oneline --grep=<feature>`.

## Task

Write the appendix from scratch at `4b87c8f`. For every feature: entry points, every screen and state, every string verbatim, layout and styling (exact CSS values), motion, input, the server contract it uses (request/response shapes with field types, error statuses and messages), client state and storage, timers, and edge cases (offline, signed out, no friends, small screens). Porting notes wherever the web relies on something browser-specific.

## Required final sections (per the brief)

- "Changes since 1.4.0 (2b39bc0 → 4b87c8f)": list each feature as *Added* with the patch version that introduced it. Audited commit-by-commit afterwards — do not omit anything small.
- "Open items": UNVERIFIED things, Quirks, Dead code, owner questions.

## Done when

- `python3 docs/ios-port/tools/reanchor.py check 4b87c8f docs/ios-port/H-social-progression.md` prints `H-social-progression.md: 0 still marked ⚠, 0 outside their file` and exits 0.
- Your final report per the brief (≤400 words).
