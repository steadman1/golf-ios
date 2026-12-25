# Dispatch playbook — carrying the appendices to 4b87c8f (patch 1.7.0)

Twelve agents, one per appendix. Each agent's full task lives in `docs/ios-port/tools/dispatch/<file>`; the
agent reads `AUDIT-BRIEF.md` first (the contract), then its dispatch file (the task). Agents write only
their own appendix file and must pass:

    python3 docs/ios-port/tools/reanchor.py check 4b87c8f docs/ios-port/<appendix>

which must print `0 still marked ⚠, 0 outside their file` and exit 0.

## Why this file exists

The first dispatch (session of 2026-12-18) died when the Claude session hit its 5-hour limit; nothing
it wrote survived. This playbook re-dispatches the same twelve passes. A one-shot Paseo schedule fires
at 19:32 America/New_York on 2026-12-18 (after the limit reset) and creates the agents below. If the
schedule is gone or failed, dispatch manually with `create_agent` using the table.

## Shared parameters (every agent)

| Parameter | Value |
|---|---|
| provider | `claude/claude-opus-5-5` |
| settings.modeId | `bypassPermissions` (unattended; the brief's rules are the guardrail) |
| settings.thinkingOptionId | `high` |
| workspaceId | `wks_50d5c9ad603d977e` (the real GolfBot checkout, HEAD `4b87c8f`) |
| labels | `{"ios-port": "appendix-refresh"}` |
| notifyOnFinish | `true` |

## The twelve agents

Initial prompts are templated — verb UPDATE or WRITE, and the appendix file. Verbatim templates:

**UPDATE** (re-baseline an existing appendix):

> Update one appendix of the GolfBot iOS-port reference docs so it is true at commit 4b87c8f (patch 1.7.0). Repo: /Users/spencersteadman/Desktop/Code/GolfBot. First read docs/ios-port/tools/AUDIT-BRIEF.md in full — it is the contract: hard rules, citation style, section numbering, the required final sections, and your report format. Then read docs/ios-port/tools/dispatch/DISPATCH-FILE, which names your appendix, its scope and its task. Follow both exactly. Write only docs/ios-port/OUT-FILE. Do not commit, stash, branch, push, or modify any other file.

**WRITE** (a new appendix that never existed at 1.4.0): same text with "Write one new appendix for the GolfBot iOS-port reference docs at commit 4b87c8f (patch 1.7.0)." in place of the first sentence.

| # | Title | Verb | dispatch file | output |
|---|---|---|---|---|
| 1 | Re-baseline Appendix A: server contract | UPDATE | `A-server-contract.md` | `docs/ios-port/A-server-contract.md` |
| 2 | Re-baseline Appendix B: design system | UPDATE | `B-design-system.md` | `docs/ios-port/B-design-system.md` |
| 3 | Re-baseline Appendix C1: table rendering | UPDATE | `C1-table-rendering.md` | `docs/ios-port/C1-table-rendering.md` |
| 4 | Re-baseline Appendix C2: table interaction | UPDATE | `C2-table-interaction.md` | `docs/ios-port/C2-table-interaction.md` |
| 5 | Re-baseline Appendix D1: home & setup screens | UPDATE | `D1-screens-home-setup.md` | `docs/ios-port/D1-screens-home-setup.md` |
| 6 | Re-baseline Appendix D2: lobbies, stats, tournaments | UPDATE | `D2-screens-lobbies-stats-tournaments.md` | `docs/ios-port/D2-screens-lobbies-stats-tournaments.md` |
| 7 | Re-baseline Appendix E: controller, prefs, tests | UPDATE | `E-controller-prefs-push-tests.md` | `docs/ios-port/E-controller-prefs-push-tests.md` |
| 8 | Write Appendix F: puzzles | WRITE | `F-puzzles.md` | `docs/ios-port/F-puzzles.md` |
| 9 | Write Appendix G: tutorial, welcome, rule draft | WRITE | `G-tutorial-welcome-ruledraft.md` | `docs/ios-port/G-tutorial-welcome-ruledraft.md` |
| 10 | Write Appendix H: social & progression | WRITE | `H-social-progression.md` | `docs/ios-port/H-social-progression.md` |
| 11 | Write Appendix I: home tabs | WRITE | `I-home-tabs.md` | `docs/ios-port/I-home-tabs.md` |
| 12 | Write Appendix J: offline play | WRITE | `J-offline.md` | `docs/ios-port/J-offline.md` |

(`dispatch/DISPATCH-FILE` in the template = `dispatch/<dispatch file>` from the table, e.g.
`docs/ios-port/tools/dispatch/A-server-contract.md`.)

## After the agents finish (orchestrator's job, not theirs)

1. Run `python3 docs/ios-port/tools/reanchor.py check 4b87c8f docs/ios-port/[A-J]*.md` — all twelve must pass.
2. Read each agent's final report; audit the "Changes since 1.4.0" lists against `git log --oneline 2b39bc0..4b87c8f` commit by commit.
3. Resolve every remaining `UNVERIFIED:` — or hand it to the owner.
4. Only then rewrite `DESIGN.md` into the implementation plan from the corrected appendices.