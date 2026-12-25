# M0 — CPython Spike (golf-ios) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** De-risk decision D13 before anything depends on it: embed a Python 3.14 XCFramework in a bare app target, import GolfBot's own `offline_table.py` bundle, run `start`/`act`/`bot_move`, and record bundle size, cold-start cost and memory on simulator and device. If the spike fails, D13 is revisited before any milestone builds on embedded CPython (DESIGN §17-M0, §3.1 D13–D14).

**Architecture:** A throwaway `PythonSpike` app target in golf-ios (not shipped, kept for regression) with a thin C-API shim — no PythonKit, per decision D11's empty dependency list — over the official PEP 730 Python 3.14 XCFramework. The engine code is the game's own: `offline_bundle.py`'s `python_bundle()` computes the exact import closure (~15,000 lines, 30 modules) plus `RULES.md`, versioned by a sha256 of the files (DESIGN §6.7). Nothing here touches the online path; `GolfEngine` proper is M7 work.

**Tech Stack:** Python 3.14 XCFramework (PEP 730; python.org builds carry the App Store review patch — docs.python.org/3.14/using/ios.html §7.3), C shim, Swift Testing, Xcode 27, physical device + simulator.

**Spec:** `docs/ios-port/DESIGN.md` §6.7 (the bridge, the bundle, parity, failure policy), §3.1 D13–D14, §17-M0, §18 (the two engine risks); `docs/ios-port/J-offline.md` (every observable behaviour of offline play); GolfBot's `tests/test_offline_table.py` (the load pattern the transcript mirrors) and `offline_bundle.py` (the bundle it computes).

## Global Constraints

- The engine ships inside the app bundle, stamped at build time (D14; guideline 2.5.2): nothing is fetched to be run.
- The shim's surface is tiny: JSON in, JSON string out, one entry point per engine call (the thirteen of §6.7; the spike needs `start`, `act`, `bot_move`, `state`).
- CPython lives off the main thread; the GIL belongs to the interpreter (§6.7). Interpreter init is lazy — on first offline play, not at launch — and the spike measures both.
- No third-party runtime dependencies (D11): no PythonKit; the shim is C against libPython.
- A Python error inside the shim becomes the web's table-error words, never a crash (§6.7 failure policy) — the spike checks this with a deliberately malformed call.
- This spike gates nothing in `2026-12-19-m0-foundations.md`; it may run in parallel and in any order.

## Review Focus

1. **PEP 730 build actually runs on this Xcode/Simulator/OS combination** — the whole decision rests on it; a build that links but fails at `Py_Initialize` on a real device is exactly what the spike exists to find. Pinned by Tasks 2–3's device run.
2. **The bundle is complete and version-stamped** — a missing module in the import closure fails at import time on device, not on desktop; the sha256 stamp must refuse a stale save (engine `SCHEMA` check). Pinned by Task 1's desktop verification + Task 3's device transcript.
3. **Numbers recorded honestly** — cold start, bundle size and memory on device (the exit criterion), with the lazy-init distinction (launch vs first engine call) made explicit, or the M7 budget decisions are made on fiction. Pinned by Task 4's recorded table.

---

### Task 1: Engine bundle tool

**Files:**
- Create (GolfBot): `tools/ios/bundle_engine.py`
- Create (golf-ios): `GolfKit/Sources/GolfEngine/Resources/engine-bundle.json` (spike copy; the real GolfEngine target lands in M7)

**Interfaces:**
- Consumes: GolfBot's `offline_bundle.py` (`python_bundle()`), `offline_table.py` and its import closure, `RULES.md`, at `WEB_COMMIT`.
- Produces: `engine-bundle.json` = `{ "version": "<sha256 of the file set>", "files": { "<path>": "<source>" }, "rules": "<RULES.md text>" }` — exactly the file set the web's Pyodide loads (§6.7). The script takes the golf-ios checkout path; it writes into golf-ios only (§16.1).

- [ ] **Step 1: Write `bundle_engine.py`.** Call `offline_bundle.python_bundle()`, stamp `version` with the sha256 of the concatenated file set (sorted paths), write the JSON.
- [ ] **Step 2: Verify on desktop.** `uv run --python 3.14 python tools/ios/bundle_engine.py ~/Desktop/Code/golf-ios` (match the interpreter the engine's own tests use — `tests/test_offline_table.py` runs under 3.11 and 3.14 in GolfBot CI; use 3.14, the Pyodide version; add `--with <pkg>` only if the engine's imports need it); then run the engine under desktop CPython the way `tests/test_offline_table.py` does: load the bundle's `offline_table`, call `start`, confirm a snapshot comes back and its `patch` matches the game's.
- [ ] **Step 3: Commit (both repos).** GolfBot: the script. golf-ios: the resource + a note in `PARITY.md` (engine bundle stamped at `WEB_COMMIT`).

### Task 2: XCFramework + bare spike target + shim

**Files:**
- Create (golf-ios): `PythonSpike/` target (app, iOS 18, bundle id `dev.sleptsov.golf.spike`, not shipped): `PythonSpikeApp.swift`, `SpikeShim.c` + `include/SpikeShim.h`, `BuildPythonStdlib` build phase (script), `Resources/engine-bundle.json` reference; `PythonSpikeTests/` test target (the transcript test lives here, not in GolfKit — GolfKit's targets must not link libPython)
- Vendor (golf-ios): Python 3.14 XCFramework (PEP 730 build from python.org) — **fetched, not committed**: `tools/ios/fetch_python.sh` (or the build phase) downloads the pinned URL and verifies its sha256, recorded in the repo; a ~100 MB framework does not belong in git history
- Modify: `Golf.xcodeproj` (add the target), `.github/workflows/ci.yml` (build the spike target for the simulator)

**Interfaces:**
- Consumes: the official "Adding Python to an iOS project" guide (docs.python.org/3.14/using/ios.html): Embed & Sign the XCFramework, install the standard library into the bundle by a build step.
- Produces:
  ```c
  // SpikeShim — the whole C surface the spike needs; JSON in, JSON string out (§6.7's thirteen entry points,
  // four of them here). Python errors are returned as the engine's own error JSON, never a crash.
  const char *spike_start(const char *json_args);     // start a Solo game        -> {id, result: snapshot}
  const char *spike_act(const char *json_args);       // make a move              -> {id, result: snapshot}
  const char *spike_bot_move(const char *json_args);  // let Golfbot move         -> {id, result: snapshot}
  const char *spike_state(const char *json_args);     // current snapshot         -> {id, result: snapshot}
  int spike_init(void);                               // Py_Initialize + install the bundle on sys.path; idempotent
  ```
  Swift wraps it in a `final class SpikeEngine` pinned to a dedicated thread (`Thread`/`DispatchQueue` with its own QoS; CPython off the main thread, §6.7).

- [ ] **Step 1: Vendor the XCFramework** per the official guide; add it Embed & Sign; write the stdlib build phase (the guide's "installing the standard library" step) so the bundle contains `lib-python3.14` + the engine files from Task 1.
- [ ] **Step 2: Write the shim + Swift wrapper.** `spike_init` puts the bundle's files on `sys.path` (they are the engine's import closure — `offline_table` must import with no missing modules); the four calls marshal JSON in/out. A malformed call must return the engine's error JSON shape, not crash (§6.7 failure policy) — that is the shim's only error handling.
- [ ] **Step 3: Build + run on the simulator.** The spike app's UI: one button per entry point, a text view for the last result. `xcodebuild build -scheme PythonSpike -destination 'platform=iOS Simulator,name=iPhone 18 Pro'` → BUILD SUCCEEDED; launch in the simulator.
- [ ] **Step 4: Commit.** `git commit -m "M0 spike T2: Python 3.14 XCFramework + bare spike target + C shim"`.

### Task 3: Transcript — a real offline table, simulator and device

**Files:**
- Create (golf-ios): `PythonSpike/Transcript.swift` (the scripted game), `PythonSpikeTests/TranscriptTests.swift` (Swift Testing; simulator-only — the target links the XCFramework, so iOS/simulator only, §5.1)
- Modify: `PARITY.md` (spike result rows)

**Interfaces:**
- Consumes: Task 2's shim; the transcript pattern of GolfBot's `tests/test_offline_table.py` (the web CI's witness, §6.7 parity).
- Produces: a recorded transcript — `start` → scripted `act` moves → `bot_move` → `state` — with every snapshot's key fields (phase, scores, hand sizes) captured; the same transcript passes on simulator and device.

- [ ] **Step 1: Write the failing test.** `testOfflineTableTranscript`: start a Solo game (seeded as the web's tests do), make the scripted moves through `spike_act`, take Golfbot's move through `spike_bot_move`, assert each snapshot decodes with the right shape and the game progresses (hand sizes shrink, bot responds); assert a deliberately malformed `spike_act` returns the engine's error JSON (no crash).
- [ ] **Step 2: Run on the simulator.** `xcodebuild test -scheme PythonSpike -destination 'platform=iOS Simulator,name=iPhone 18 Pro'` → PASS. Record simulator numbers in Task 4's table.
- [ ] **Step 3: Run on a physical device.** Pair a device, run the same test + the app manually. **If no device is available:** record the simulator numbers, mark the device rows `PENDING — device needed` in PARITY.md, and flag it to the owner (the M0 exit criterion is a device run; this plan cannot fake it).
- [ ] **Step 4: Commit.** `git commit -m "M0 spike T3: offline table transcript passes on simulator (and device, if available)"`.

### Task 4: Measure and record — the go/no-go numbers

**Files:**
- Modify: `PARITY.md` (a "M0 CPython spike" section with the recorded table + the D13 verdict), `docs/ios-port/DESIGN.md` (only if the spike fails: mark D13 as revisited and note what was learned — the design's own rule, §17-M0)

**Interfaces:**
- Consumes: Tasks 2–3's running spike.
- Produces: the numbers M7's budget decisions rest on (§18: "the M0 spike measures before anything depends on it"), recorded where the next milestone will find them.

- [ ] **Step 1: Measure, on device (and simulator where noted):**
  - **Bundle size:** total app size; the Python framework slice; the installed stdlib; `engine-bundle.json` alone; the delta over an empty app of the same target.
  - **Cold start:** launch → first frame, with the interpreter NOT initialized (lazy init, §6.7); then `spike_init` + first `start` call cost separately (interpreter init vs first engine call vs first snapshot decode).
  - **Memory:** resident memory at launch; after `spike_init`; after the Task 3 transcript completes (steady, not peak — note both).
  - Tooling: Instruments (Allocations + App Launch) or `xcrun simspawn`/`devicectl` where Instruments cannot attach; record the method beside each number.
- [ ] **Step 2: Verdict.** If the table ran on device and the numbers are within reach of §15.4's budgets (cold launch to interactive home < 1.5 s on the oldest supported class — the engine's lazy init must keep launch untouched; bundle size sane next to the app), record **D13 confirmed** with the numbers in PARITY.md. If anything failed (build, transcript, crash policy), record **D13 revisited** with exactly what failed, and stop: no milestone may depend on embedded CPython until the owner revisits D13.
- [ ] **Step 3: Commit.** `git commit -m "M0 spike T4: recorded size/launch/memory numbers; D13 confirmed|revisited"`.

---

## Self-review notes (run after writing)

- Spec coverage: §17-M0's spike clause maps task-by-task — bare app target + XCFramework (T2), import the bundle (T1/T2), run `start`/`act`/`bot_move` (T3), measure size/cold-start/memory on device and simulator (T4), record the numbers (T4), revisit-D13-on-failure (T4 step 2).
- Consistency: `engine-bundle.json` shape is fixed in T1 and consumed unchanged by T2's shim; the four shim calls match §6.7's entry-point names; the transcript mirrors `tests/test_offline_table.py`'s load pattern as §6.7 requires.
- Independence: no task here imports GolfKit's other targets, so this plan and `2026-12-19-m0-foundations.md` can execute in parallel.