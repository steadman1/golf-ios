# Dispatch — Appendix I: home tabs (WRITE — new appendix)

Repo: /Users/spencersteadman/Desktop/Code/GolfBot — branch `ssteadman/home-screen-redesign`, HEAD `4b87c8f` (patch 1.7.0). The appendix set was written at `2b39bc0` (patch 1.4.0), before the home screen was rebuilt into tabs. Tree is clean except untracked `docs/ios-port/` and `data/`.

Read `docs/ios-port/tools/AUDIT-BRIEF.md` in full first — it is the contract, including the "If you are writing a new appendix" rules. Skim `docs/ios-port/C2-table-interaction.md` for the standard shape. You write exactly one file: `docs/ios-port/I-home-tabs.md`.

## Your scope (from the brief's ownership table)

The five-tab home screen: its pager, navigation bar and tab bar, the Play tab and Start a Game, Watch, Aces.

## Hints (verify before trusting)

- The five tabs are Flags, You, Play, Watch, Aces (verify the exact order and labels at HEAD). Find the pager code in `web/app.js` (the rebuilt home) and the tab bar in `web/ui.js`/`style.css`.
- What each tab shows, in what order, with what empty/error states; how you move between tabs (swipe? taps? both? momentum?); what the nav bar and tab bar look like exactly (sizes, colors, icons, safe areas); which tab is selected on boot and how that is remembered.
- Play tab and Start a Game: the entry points to match setup (D1 owns match setup itself — document the Play tab's part and cite D1), Quick Play, and whatever live content the tab shows.
- Watch: spectating entry (A owns the spectate contract, D1 the old Spectate list — document the tab's part). Aces: whatever it is — read the code.
- Boundary with D1 (updated in parallel): D1 owns banners, pills, emote bar, what's-new, settings, match setup, Pass & Play even where they now live inside tabs; you own the shell, the tabs, and the tab content that is not D1's or another appendix's. When in doubt, document it and say so in your final report.
- Which patch introduced the rebuild: `patches.py` plus `git log --oneline --grep=tab`.

## Task

Write the appendix from scratch at `4b87c8f`. For every element: entry points, every screen and state, every string verbatim, layout and styling (exact CSS values), motion, input, the server contract it uses where it has one, client state and storage, timers, and edge cases (offline, signed out, first launch, small screens, reduced motion). Porting notes wherever the web relies on something browser-specific.

## Required final sections (per the brief)

- "Changes since 1.4.0 (2b39bc0 → 4b87c8f)": list each feature as *Added* with the patch version that introduced it. Audited commit-by-commit afterwards — do not omit anything small.
- "Open items": UNVERIFIED things, Quirks, Dead code, owner questions.

## Done when

- `python3 docs/ios-port/tools/reanchor.py check 4b87c8f docs/ios-port/I-home-tabs.md` prints `I-home-tabs.md: 0 still marked ⚠, 0 outside their file` and exits 0.
- Your final report per the brief (≤400 words).
