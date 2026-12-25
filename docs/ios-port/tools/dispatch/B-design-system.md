# Dispatch — Appendix B: design system (UPDATE)

Repo: /Users/spencersteadman/Desktop/Code/GolfBot — branch `ssteadman/home-screen-redesign`, HEAD `4b87c8f` (patch 1.7.0), 128 commits past `2b39bc0` (patch 1.4.0). Tree is clean except untracked `docs/ios-port/` and `data/`.

Read `docs/ios-port/tools/AUDIT-BRIEF.md` in full first — it is the contract. You write exactly one file: `docs/ios-port/B-design-system.md`.

## Your scope (from the brief's ownership table)

Units, tokens and themes (Original, Poker, Night Golf, Pool, Focus), typography and fonts, the sticker primitive and its rough edge, shared components, backdrops, global motion, icons, the asset inventory, design tools.

## Hints (verify before trusting)

- `web/style.css` is now 12,144 lines (appendix says 5,844 — fix); `web/ui.js` is 812 (says 494); also `web/icons.js`, `web/index.html`.
- Enumerate the themes that actually exist at HEAD (grep theme selectors/custom-property blocks in style.css) and document each one's tokens exactly; the Pool theme is newer than your appendix.
- Custom card faces as *drawn* are C1's; the tokens and primitives behind them are yours. Where they overlap, document yours and write `See C1 §n`.
- The sticker primitive (`icon`, `glyph`, `textSymbol`, `tilted`, `stickerText`, `idleStyle`, `shadowVars` in ui.js) may have grown — re-read it whole.
- `web/icons.js` is one line of path data; document its count and structure, not its contents.

## Task

1. Resolve every ⚠ — your list is the `## B-design-system.md` section of `docs/ios-port/tools/reanchor-report.md`. For each: read the code at `4b87c8f`, update the text, re-cite, delete the ⚠.
2. Walk the whole scope diff: `git diff 2b39bc0 4b87c8f -- web/style.css web/ui.js web/icons.js web/index.html` (start with `--stat`; the CSS diff is huge — work section by section, guided by the section comments in the file). Every new token, theme, component, keyframe, font, backdrop and icon since 1.4.0 is documented with exact values.
3. Header: verified against `4b87c8f` (patch 1.7.0); fix stale line counts and ranges.
4. Keep existing `##` numbers; new sections at the end (before the two required final sections).
5. "Changes since 1.4.0" section per the brief.

## Done when

- `python3 docs/ios-port/tools/reanchor.py check 4b87c8f docs/ios-port/B-design-system.md` prints `B-design-system.md: 0 still marked ⚠, 0 outside their file` and exits 0.
- Both required final sections present.
- Your final report per the brief (≤400 words).
