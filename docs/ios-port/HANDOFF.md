# Handoff: build the iOS app from the plans

Written 25 December 2026, for the AI agent that implements them. Everything is on `alex-qwen`. **P1 is built. Your next job is P2.**

## The prompt to start with

> Read `docs/ios-port/HANDOFF.md` in the golf-ios repository, then the master plan and P1 it links to. Build P2, the table, on `alex-qwen`, following its tasks in order.

## Where things stand

- **Goal:** a native iOS app with everything the live GolfBot web app has, behaving the same way, with no silent failures.
- **Done:** the design system, the models, networking and move logic, the three stores (session, presence, table), a proof of the offline engine, and CI.
- **Built:** P1, the first playable (Play Solo by tapping, the table, results, Home), on `alex-qwen`. It differs from the web in about 80 places: see the [gap ledger](../superpowers/specs/2026-12-25-web-parity-gaps-design.md).
- **Not started:** P2 to P8. Read the ledger and the [amendments plan](../superpowers/plans/2026-12-25-web-parity-amendments.md) first: where a plan task ends with an Amendments block, the block is part of the task.
- **Settled by Spencer (25 December 2026):** the three choices in the gap ledger (8.1 items 1, 3 and 9). P2 Task 15 fixes a drag's moves when the drag begins and P3 Task 16 uses the web's leave prompt, both as the web does; P5 Task 11 keeps claiming only the flags it knows, which `PARITY.md` records.
- **Written before P1 was built:** the sections below. Where they speak of P1 as still ahead, or of what a P1 task will add or fix, read them as history.
- **CI** passed on `c2a01e6`, the commit with the plans.
- **Spencer** (`steadman1`, who owns the repository) had nothing unmerged on 25 December, and Alex believes Spencer is not working on anything now. Run `git fetch` and look again before you start.
- Draft pull request [#1](https://github.com/steadman1/golf-ios/pull/1) takes `alex-qwen` to `main`. A push to `alex-qwen` runs CI.

## Read, in this order

1. [Master plan (P0)](../superpowers/plans/2026-12-24-p0-remaining-features.md): constraints, shared names, order, what is blocked, choices made.
2. [P1](../superpowers/plans/2026-12-24-p1-first-playable.md): 9 tasks.
3. As the tasks cite them: [`DESIGN.md`](DESIGN.md) and appendices A–J in this folder.
4. [`ROADMAP.md`](ROADMAP.md) and [`PARITY.md`](../../PARITY.md): update these as features land.

If they disagree, the web source at GolfBot `5b0f48f` wins, then the appendices, then the plans.

## What Alex has decided

- The plans' approach, and all 14 planned defaults at the end of the master plan. Do not ask about them again.
- The server parts (P8 Tasks 19–25) may be written on a separate GolfBot branch, `ios-server`.
- Full parity with the web, iOS 18, and the repository stays public.
- Use Claude Opus 5.6 (`claude-opus-5-6`), not Opus 5, for the work and any subagents.
- Use the Superpowers skills.

**Not decided:** whether each task gets a fresh agent and review, or one agent builds P1 with a review at the end. The recommendation is the second, with `superpowers:executing-plans`: P1's tasks depend closely on each other, and it uses less of Alex's usage limit.

## Limits

- **Never push to GolfBot's `main`: that deploys the live site.** Only Alex merges and deploys `ios-server`.
- Nobody has approved merging pull request #1.
- Run tests against a local GolfBot server, never the public one.
- Both repositories' contents may be read by others: no keys, tokens, email addresses or other personal details in commits, pull requests or requests to outside services.

## Working on this Windows PC

There is no Mac here. Windows builds and tests `GolfCore` and `GolfAPI` only. SwiftUI, the simulator and pictures are checked by GitHub's Mac.

**Swift tests**, in Git Bash from the repository's root:

```bash
. .superpowers/sdd/2026-12-19-ios-port/swift-env.sh    # git-ignored: exists on this PC only
swift test --package-path GolfKit
```

**A local game server**, for the live tests. Make a fresh clone outside this repository. The existing `GolfLive` clone is far behind: leave it alone.

```bash
git clone https://github.com/alexslep04/GolfBot.git ../GolfBot-play
cd ../GolfBot-play && git checkout 5b0f48f
python -m pip install -r requirements.txt
GOLFBOT_DEBUG=1 GOLFBOT_HISTORY_DB=./golf-test.sqlite3 python -m uvicorn server:app --port 8000
```

Then, in the first shell: `GOLFBOT_URL=http://127.0.0.1:8000/golf/ swift test --package-path GolfKit --filter LiveServerTests`

**CI:** `gh run list --branch alex-qwen`, then `gh run watch <id>`. The last three complete runs took 8 to 26 minutes.

## Easy to get wrong

- **New Swift files go in `GolfKit`, not `Golf/`.** The Xcode project lists `Golf/`'s files one by one, and only a Mac can regenerate it. P1 Task 6 adds a CI job that makes the project file for you to download and commit.
- **`project.yml` spells `excludes` as `exclude`**, so reference pictures are listed in the project. P1 Task 6 fixes this, and sets up how every later picture is recorded.
- **`//` starts a comment in an `.xcconfig`** and cuts addresses short. CI checks for it.
- **A job started by hand (`workflow_dispatch`) does not work yet**, because `main` has no workflows.
- **Two GolfBot versions are in use on purpose:** the art is pinned to `4dd1b2b` (`WEB_COMMIT`), and behaviour follows `5b0f48f`. Moving the art needs Spencer's generator tools, which are not on GitHub.
- Outside Apple's platforms, Foundation ignores GolfBot's lower-case `set-cookie`. The client already works around it.

## When P1 is done

P1 ends with a whole solo game, played by tapping, in the simulator on GitHub's Mac. Show Alex the screenshots from the CI run, and say what was tested and what was not. Alex cannot run it on a phone until there is a signed build, which needs Spencer's Apple developer account.

Then follow the order in the master plan: P2 and P3, P4, then P5, P6 and P7, then P8.

## Still needed from people

None of this blocks P1.

| Who | What |
|---|---|
| Alex | An iOS client ID from the game's Google project; merging and deploying `ios-server` |
| Spencer | Apple team ID, push key and Apple sign-in; one offline test on an iPhone; the generator tools; where the Seurat font came from |
