# Dispatch — Appendix D1: home & setup screens (UPDATE)

Repo: /Users/spencersteadman/Desktop/Code/GolfBot — branch `ssteadman/home-screen-redesign`, HEAD `4b87c8f` (patch 1.7.0), 128 commits past `2b39bc0` (patch 1.4.0). Tree is clean except untracked `docs/ios-port/` and `data/`.

Read `docs/ios-port/tools/AUDIT-BRIEF.md` in full first — it is the contract. You write exactly one file: `docs/ios-port/D1-screens-home-setup.md`.

## Your scope (from the brief's ownership table)

`app.js` shared helpers, the emote bar and its editor, presence/queue/invite banners and pills, what's-new, the Notifications page and its history, Settings, themes sheet, debug tools, match setup, the old Spectate list, Pass & Play.

## Hints (verify before trusting)

- The home screen was rebuilt at 1.5.0-era commits into five swipeable tabs (Flags, You, Play, Watch, Aces). The tab shell, pager, nav bar and tab bar are Appendix I's (new, being written in parallel) — do not re-document them. Where a D1-owned element (banners, pills, emote bar, what's-new) now lives inside a tab, update its location citation and say so in one line.
- `web/app.js` grew by ~2,500 lines and lost ~900; your old range was `app.js:1-2227` plus handlers at 3576–4116 — re-derive both.
- New since 1.4.0 that may be yours: Quick Play's setup UI, settings for new options (move clock, themes), Pass & Play changes, debug tool changes. G owns the newcomer's welcome and the tutorial's intro sheets — if what's-new overlaps, document yours and write `See G §n`.
- Match setup: nine new rules and Ranked splits change what can be set up — diff match_settings.py and the setup UI together.

## Task

1. Resolve every ⚠ — your list is the `## D1-screens-home-setup.md` section of `docs/ios-port/tools/reanchor-report.md`. For each: read the code at `4b87c8f`, update the text, re-cite, delete the ⚠.
2. Walk the whole scope diff: `git diff 2b39bc0 4b87c8f -- web/app.js` plus the CSS of your screens. Every screen, state, string and edge case since 1.4.0 is documented exactly.
3. Header: verified against `4b87c8f` (patch 1.7.0); fix stale line ranges.
4. Keep existing `##` numbers; new sections at the end (before the two required final sections).
5. "Changes since 1.4.0" section per the brief — for things that moved to Appendix I, one line each saying so.

## Done when

- `python3 docs/ios-port/tools/reanchor.py check 4b87c8f docs/ios-port/D1-screens-home-setup.md` prints `D1-screens-home-setup.md: 0 still marked ⚠, 0 outside their file` and exits 0.
- Both required final sections present.
- Your final report per the brief (≤400 words).
