# Appendix C2 — Game table: moves, gestures, interaction

Scope: everything the player can *do* at the table and exactly how the web client decides, animates and sends it. Layout, rendering and state-change animation are Appendix C1; the server schema is Appendix A; tokens and the sticker primitive are B; menus are D; gamepad.js itself is E.

**Verified against `4b87c8f` (patch 1.7.0).** Sources: `web/board.js` (1–197 shared state and opponent cycling, 1636–1677 turn helpers, 2103–2121 `actionAllowed`, 2666–2676 `settleLifted`, 3689–3727 the two decision modals, 3729–4174 moves, flips, selection, Confirm and carry, 4176–4471 pointer input and taps, 4473–4647 swipes, 4650–4726 the rules sheet), plus the helpers they call; `web/motion.js`, `web/app.js`, `web/ui.js`, `web/style.css`, `server.py`, `game.py`, `scoring.py`. Every item cites `file:line`. Strings in backticks are verbatim.

Sections 0–14 keep the numbers they had at 1.4.0. §15–§17 are new (the 1.7.0 rules' abilities; the move clock; other things that gate input) and §18 lists every change. §14 "Open items" keeps its number but stands last in the file.

Conventions used below

- **ref**: a two-element card address, exactly as sent to the server: `[seat:Int, index:0…5]` for a hand card (index = row*3 + column, row 0 on top), or `["draw", null]`, `["discard", null]`, `["held", null]`, `["under", null]` for the piles (`board.js:538-540, 656-667, 762-772`). `refKey(ref)` = `"{ref[0]}:{ref[1] ?? ""}"`, e.g. `"0:4"`, `"draw:"` (`board.js:135`).
- **me** = `state.viewer`. **g** = `state.game`. **legal** = `g.legal`.
- **slot**: the on-screen element for a ref. Only these refs have a slot: the viewer's six cards, the six cards of the *opponent currently shown*, `draw`, `held`, `discard`, `under` (`board.js:627-701, 762-773`). `slotFor(ref)` is `nil` for a card of an opponent who is not on screen.
- **empty slot**: a pile slot with no card (`key === ""`): it ignores presses (`pointer-events: none`, `style.css:2743-2745`) and is never a target. A **burned** place (`key === "B"`, §15.6) is *not* empty: it takes presses and can be a target (`board.js:826-833`).
- **rem**: root font size in px (`parseFloat(getComputedStyle(documentElement).fontSize) || 10`, `board.js:3870`); design value 10 px, see Appendix B.
- **busy**: the global in-flight lock for table actions (`app.js:22`, §5.3).
- Face angle: `face` spring is `180` = face down, `0` = face up (`motion.js:24, 39-42`).

---

## 0. Constants and shared state

| Name | Value | Meaning | Source |
|---|---|---|---|
| `DRAG_START` | `7` px | travel before a press becomes a drag (or a swipe) | `board.js:103` |
| `DOUBLE_TAP_MS` | `400` ms | max gap, first tap's lift → second tap's press | `board.js:104` |
| `TAP_SLOP` | `30` px | a quick press may slide this far and still be a tap… | `board.js:105` |
| `TAP_SLOP_MS` | `280` ms | …if press→lift took less than this | `board.js:106` |
| draw-drag distance | `44` px | go-fish pile dragged further than this: release draws | `board.js:4342, 4376` |
| `WHEEL_QUIET` | `120` ms | no wheel event for this long: the scroll is over | `board.js:4596` |
| `RESULTS_DELAY` | `750` ms | last move → results, at the earliest (§13.27; C1) | `board.js:2601` |
| `RESULTS_SETTLE` | `350` ms | extra wait once the table's cards have come to rest (§13.27) | `board.js:2602` |
| results button wait | `8000` ms, polled every `40` ms | how long a results button waits for a move still in flight (§17.4) | `app.js:3899-3900` |
| `CLOCK_LOW` | `15` s | the move clock shows on the name tag from here down (§16) | `board.js:1720` |
| `HAND_TILT` | `[[-0.6,0.6,-0.4,-0.8,-0.4,0.5],[-0.4,0.6,-0.4,-0.8,-0.4,0.5]]` deg | resting `--rot` of hand cards (`[0]` = mine, `[1]` = opponent) | `board.js:99-102` |

`board` interaction state (`board.js:108-131`, reset in `mountBoard` `board.js:707-719`):

| Field | Type | Meaning |
|---|---|---|
| `selected` | `[ref]` (0, 1; 2 only via controller) | selected cards |
| `drag` | object or null | the press/drag in progress (§2) |
| `hover` | slot or null | mouse hover target (§2.8) |
| `lastTap` | `{ref, time}` or null | last tap, for double-tap |
| `primed` | `Map<refKey, slot>` | cards already turning while the server is asked (§3.3) |
| `guessHeld` | ref or null | card just flipped, held up while an opponent guesses |
| `guessSave` | Bool | the Beggars card's `Save choice and don't show again` switch as it stands now (§1.8) |
| `queuedFlip` | ref or null | a flip asked for while another move was in flight |
| `pendingDrop` | `{key, pose}` or null | where a dropped card was released (flight origin for C1) |
| `staged` | object or null | a move waiting for Confirm (§6) |
| `carry` | object or null | a card carried with the controller (§7) |
| `viewedOpponent`, `viewedTurn`, `slide`, `quiet` | | which opponent is shown / the slide in progress (§8) |

Spring table (owned by C1/motion.js; repeated because every number below is a target or impulse on these springs) — `motion.js:16-25`:

| Property | CSS var | Unit | Rest | Stiffness | Damping | Epsilon |
|---|---|---|---|---|---|---|
| `x` | `--dx` | px | 0 | 520 | 34 | 0.15 |
| `y` | `--dy` | px | 0 | 520 | 34 | 0.15 |
| `lean` | `--lean` | deg | 0 | 190 | 16 | 0.05 |
| `scale` | `--scale` | – | 1 | 420 | 20 | 0.002 |
| `lift` | `--lift` | – | 0 | 300 | 30 | 0.01 |
| `rx` | `--rx` | deg | 0 | 260 | 24 | 0.05 |
| `ry` | `--ry` | deg | 0 | 260 | 24 | 0.05 |
| `face` | `--face` | deg | 180 or 0 | 340 | 31 | 0.4 |

API: `to({k: target})` sets spring targets; `jump({k: v})` sets value with zero velocity; `kick({k: v})` **adds `v` to the spring's velocity** (units per second) and is a no-op under reduced motion (`motion.js:47-68`). Integration: semi-implicit Euler, sub-steps of ≈4 ms, frame dt capped at 50 ms (`motion.js:77-102, 151-169`). Under reduced motion every spring jumps to its target each step (`motion.js:81-83`). "Reduced motion" everywhere in this appendix = the system setting **or** the player's own `Reduce motion` preference (`prefs.reduceMotion`, `motion.js:5-11`). A spring is at rest when `|value-target| ≤ ε` and `|velocity| ≤ 8ε` (`motion.js:91-99`).

`popSlot(slot, strength = 1)` = `kick({scale: 2.6*strength, lean: (random-0.5)*90*strength})` (`motion.js:243-248`).

---

## 1. Move derivation

### 1.1 Gates

All three of the following return "nothing" when `state.game` is missing, **`state.void_offer` is set**, or `state.status !== "playing"`:

- `movesFrom(source)` → `[]` (`board.js:3733`)
- `canFlip(ref)` → `false` (`board.js:3768`)
- `actionAllowed(action)` → `false`, and additionally when `busy` (`board.js:2105`)

There is **no explicit "is it my turn" check** in `movesFrom`/`canFlip`: they trust `legal`, which the server empties for anyone who is not the deciding player (`server.py:1605-1628`).

Two further gates sit in front of these: in the Tutorial, a step that takes one particular move refuses every other (`tutorRefuses`, §17.1); and while Rule Draft's draft is on, its overlay covers the table (§17.2). The move clock does **not** gate input (§16).

### 1.2 `legal` per phase (server, for the viewer)

`active` = not a spectator ∧ `status == "playing"` ∧ no void offer ∧ `game.decision_player == viewer`. `opening` = not a spectator ∧ playing ∧ no void offer ∧ `phase == "setup"` ∧ viewer has fewer than 2 face-up cards (`server.py:1605-1606`). `decision_player` is the guesser in `guess`/`guess_trade`, the owner of the four-of-a-kind in `arrange`, the holder of the ability in `socialism`/`peek`/`lock`/`burn` (§15), otherwise `current` (`game.py:479-487`).

| Phase | `flip` | `swap` | `draw` | `discard` | `end_turn` | `bonus` | `guess` | `trade` | `pick` | `arrange` / `keep_layout` |
|---|---|---|---|---|---|---|---|---|---|---|
| `setup` (opening) | own face-down indices | `[]` | F | F | F | F | F | `[[],[]]` | `[]` | `[]` / F |
| `choose` (active) | own face-down indices | `[0,1,2,3,4,5]` † | **T** | F | F | F | F | `[[],[]]` | `[]` | `[]` / F |
| `revealed` (active) | `[]` | `[flipped]` † | **T** | F | **T** | F | F | `[[],[]]` | `[]` | `[]` / F |
| `drawn` (active) | own face-down indices | `[0,1,2,3,4,5]` † | F | **T** | F | F | F | `[[],[]]` | `[]` | `[]` / F |
| `drawn_revealed` (active) | `[]` | `[flipped]` † | F | **T** | F | F | F | `[[],[]]` | `[]` | `[]` / F |
| `bonus` (active) | `[]` | `[]` | F | F | F | **T** | F | `[[],[]]` | `[]` | `[]` / F |
| `guess` (active = guesser) | `[]` | `[]` | F | F | F | F | **T** | `[[],[]]` | `[]` | `[]` / F |
| `guess_trade` (active = guesser) | `[]` | `[]` | F | F | F | F | F | `[own…],[other…]` | `[]` | `[]` / F |
| `socialism` (active = holder) | `[]` | `[]` | F | F | F | F | F | `[own…],[lowest scorer's…]` | `[]` | `[]` / F |
| `peek` / `lock` / `burn` (active = holder) | `[]` | `[]` | F | F | F | F | F | `[[],[]]` | the refs it may be used on (§15) | `[]` / F |
| `arrange` (active = owner) | `[]` | `[]` | F | F | F | F | F | `[[],[]]` | `[]` | valid column pairs / **T** |
| `over`, not active, spectator | `[]` | `[]` | F | F | F | F | F | `[[],[]]` | `[]` | `[]` / F |

† minus any index whose place is **locked** (Interlocking 10s); and with no card drawn, `[]` altogether when the discard pile is empty or its top card is locked (`game.py:835-840`). A burned place stays in the list: a swap fills it.

Sources: `server.py:1605-1628`; `swap` = `game.targets()` (`game.py:825-840`); `trade` in `guess_trade` = `guess_trade_targets()` = (guesser's face-up cards of the highest base points, flipper's face-up cards of the lowest base points), locked and burned places left out of both, each a list of `[seat, index]` (`game.py:518-530`); `trade` in `socialism` and `pick` = `ability_refs()` (`game.py:705-727`); `arrange` (`server.py:1621-1623`).

Other fields the move code reads: `g.held` (drawn card or null), `g.ability` (`{kind, player, left, target?}` while an ability is in use, else null — `server.py:1662-1663`), `g.table_refs` (non-empty only when `legal.bonus`: every seat's six cards `[p,i]` face up **or down**, plus `["draw",null]` if the draw pile is non-empty, plus `["discard",null]` if the discard pile is non-empty — `server.py:1682`, `game.py:946-952`; it also lists locked cards and burned places, which the server then refuses, §15.5), `g.guess_target` (index, only in `guess`, `server.py:1680`), `legal.set_rules` (§9.6).

### 1.3 `movesFrom(source) -> [Move]` (`board.js:3731-3765`)

`Move = { ref: destination ref, label: String, action: String, extra: payload }`.

Evaluate in this order; the first matching block returns.

1. **Gate** (§1.1) → `[]`.
2. **Bonus** (`legal.bonus`): if `source[0] !== "held"` and `source ∈ g.table_refs`: for every `ref ∈ g.table_refs`, `ref ≠ source`, in `table_refs` order → `{ref, label: "bonus swap", action: "swap", extra: {refs: [source, ref]}}`. Return (possibly empty).
3. **Beggars trade, or Socialism's swap** (`legal.trade[0].length > 0`): `label` = `swap` when `g.phase === "socialism"`, else `trade`. For `[from, to]` in `[[trade[0], trade[1]], [trade[1], trade[0]]]`: if `source ∈ from`, for each `ref ∈ to` → `{ref, label, action: "swap", extra: {refs: [source, ref]}}`. Return.
4. **Normal play** (accumulate, in this order):
   - `source[0] === me` and `legal.swap.includes(source[1])`:
     - `g.held` set → `{ref: ["held", null], label: "swap with go-fish", action: "swap", extra: {index: source[1]}}`
     - else → `{ref: ["discard", null], label: "swap with discard", action: "swap", extra: {index: source[1]}}`
   - `source[0] === "held"` and `g.held`:
     - if `legal.discard` → `{ref: ["discard", null], label: "discard", action: "discard", extra: {}}`
     - for each `index ∈ legal.swap` → `{ref: [me, index], label: "swap", action: "swap", extra: {index}}`
   - `source[0] === "discard"` and `!g.held`: for each `index ∈ legal.swap` → `{ref: [me, index], label: "swap", action: "swap", extra: {index}}`

Complete label set (all lower case, verbatim): `bonus swap`, `trade`, `swap with go-fish`, `swap with discard`, `discard`, `swap`. Plus the drag note `release to draw` (§2.5).

A lock, a peek and a burn are **not** in `movesFrom`: they have no destination. They are played by a single tap on a card in `legal.pick` (§3.2 step 5, §15).

Ref equality is structural (`JSON.stringify`, `board.js:133-134`).

### 1.4 `canFlip(ref)` (`board.js:3766-3773`)

`true` iff gate passes and (`ref[0] === "draw"` ∧ `legal.draw`) ∨ (`ref[0] === me` ∧ `legal.flip.includes(ref[1])`).

"Flipping" the go-fish pile **is** drawing. The action sent (`board.js:3801`):

| ref | action + payload |
|---|---|
| `["draw", null]` | `draw` `{}` |
| `[me, i]` | `flip` `{index: i}` |

### 1.5 Decision table: phase × source

"Targets" lists `destination — label — payload`. "Flip" = what a double-tap (or the Flip button / controller LB) does. Rows not listed for a phase: no targets, no flip.

| Phase (viewer is deciding) | Source | Targets | Flip |
|---|---|---|---|
| `setup` | own face-down `[me,i]` | none | `flip {index:i}` |
| `setup` | anything else | none | – |
| `choose` | own card `[me,i]`, face up or down | `["discard",null]` — `swap with discard` — `swap {index:i}` | face-down only: `flip {index:i}` |
| `choose` | `["discard",null]` | each `[me,0…5]` — `swap` — `swap {index}` | – |
| `choose` | `["draw",null]` | none (see §2.5: drag > 44 px + release draws) | `draw {}` |
| `revealed` (flipped = f) | `[me,f]` | `["discard",null]` — `swap with discard` — `swap {index:f}` | – |
| `revealed` | `["discard",null]` | `[me,f]` — `swap` — `swap {index:f}` | – |
| `revealed` | `["draw",null]` | none (drag-to-draw) | `draw {}` |
| `revealed` | other own cards | none | – |
| `drawn` | own card `[me,i]`, face up or down | `["held",null]` — `swap with go-fish` — `swap {index:i}` | face-down only: `flip {index:i}` |
| `drawn` | `["held",null]` | `["discard",null]` — `discard` — `discard {}`; then each `[me,0…5]` — `swap` — `swap {index}` | – |
| `drawn` | `["discard",null]` | none (`g.held` is set) | – |
| `drawn` | `["draw",null]` | a press on it is redirected to the held card (§2.2 step 1) | – |
| `drawn_revealed` (flipped = f) | `[me,f]` | `["held",null]` — `swap with go-fish` — `swap {index:f}` | – |
| `drawn_revealed` | `["held",null]` | `["discard",null]` — `discard` — `discard {}`; `[me,f]` — `swap` — `swap {index:f}` | – |
| `bonus` | any `ref ∈ table_refs` (own cards, **any** opponent's cards face up or down, `draw`, `discard`) | every other `table_refs` entry — `bonus swap` — `swap {refs:[source, target]}` | – |
| `bonus` | `["held",null]` | none | – |
| `guess` (viewer = guesser) | cards | none; the rank modal sends `guess {rank: 1…13, save: Bool}`; there is no passing — §1.8 | – |
| `guess_trade` (viewer = guesser) | a ref in `legal.trade[0]` | every ref in `legal.trade[1]` — `trade` — `swap {refs:[source, target]}` | – |
| `guess_trade` | a ref in `legal.trade[1]` | every ref in `legal.trade[0]` — `trade` — `swap {refs:[source, target]}` | – |
| `socialism` (viewer = holder) | a ref in `legal.trade[0]` (own face-up cards) | every ref in `legal.trade[1]` (the lowest scorer's face-up cards) — `swap` — `swap {refs:[source, target]}` | – |
| `socialism` | a ref in `legal.trade[1]` | every ref in `legal.trade[0]` — `swap` — `swap {refs:[source, target]}` | – |
| `peek`, `lock`, `burn` (viewer = holder) | any card | none; **one tap** on a ref in `legal.pick` sends `pick {refs:[ref]}` (§15) | – |
| `arrange` (viewer = owner) | cards | none; the columns modal sends `arrange {columns:[a,b]}` or `arrange {columns:null}` — §1.8 | – |
| `over` / not deciding / spectator / void offer pending | anything | none | – |

Notes

- `swap` with `{index}` is resolved by the server against "held if a card is drawn, else the top discard" (`game.py:842-857`); `swap` with `{refs}` is only read in `bonus`/`guess_trade`/`socialism` (`server.py:2093-2100`).
- Rows for `choose`…`drawn_revealed` assume nothing is locked. A **locked** card of yours has no targets and is nobody's target (it may still be flipped face up); a **locked top discard** means no swap with the discards at all until another card covers it (`game.py:835-840, 859-864`). If the card you just flipped is locked, `legal.swap` is `[]`: nothing is pinned (§1.9), and the choices left are draw / end turn (or, with a card drawn, discard).
- A hand card that is the swap target is **replaced face up**; the card it replaces goes to the discard pile (`game.py:846-857`). Swapping into a **burned** place fills it and discards nothing (`game.py:851-853`).
- In `bonus`, targets on an opponent who is not on screen have no slot, so they are not highlighted; the selection survives cycling to another opponent, which is how two opponents' cards are swapped (§4.1, §13.14).
- In `choose`/`revealed` with an empty discard pile the discard slot is `empty` and is skipped as a target (`board.js:3849, 4267`). The pile *can* be empty: before the opening flips are in at the Tutorial's table, and after its only card has been burned (`server.py:1664-1667`, `game.py:769-774`).

Unit-test vectors (each asserts the returned `[{ref,label,action,extra}]` in order):

```
phase choose, held nil, legal.swap [0..5], me 0
  movesFrom([0,2])        -> [ {["discard",nil], "swap with discard", "swap", {index:2}} ]
  movesFrom(["discard",nil]) -> 6 × {[0,i], "swap", "swap", {index:i}}  (i = 0…5)
  movesFrom(["draw",nil]) -> []
  movesFrom([1,2])        -> []
phase drawn, held K♠, legal.swap [0..5], legal.discard true
  movesFrom(["held",nil]) -> [ {["discard",nil],"discard","discard",{}}, {[0,0],"swap","swap",{index:0}}, … {[0,5],…} ]
  movesFrom([0,4])        -> [ {["held",nil], "swap with go-fish", "swap", {index:4}} ]
  movesFrom(["discard",nil]) -> []
phase drawn_revealed, legal.swap [3]
  movesFrom(["held",nil]) -> [ discard…, {[0,3],"swap","swap",{index:3}} ]
  movesFrom([0,1])        -> []
phase bonus, table_refs = 12 hand refs + draw + discard
  movesFrom([1,5])        -> 13 moves, each "bonus swap", extra {refs:[[1,5], target]}
  movesFrom(["held",nil]) -> []
phase guess_trade, legal.trade [[[1,0],[1,3]], [[0,2]]]   (viewer 1 guessed)
  movesFrom([1,3])        -> [ {[0,2],"trade","swap",{refs:[[1,3],[0,2]]}} ]
  movesFrom([0,2])        -> [ {[1,0],"trade",…{refs:[[0,2],[1,0]]}}, {[1,3],"trade",…} ]
phase socialism, legal.trade [[[0,0],[0,3]], [[1,1]]]   (viewer 0 holds it)
  movesFrom([0,3])        -> [ {[1,1],"swap","swap",{refs:[[0,3],[1,1]]}} ]
  movesFrom([1,1])        -> [ {[0,0],"swap",…}, {[0,3],"swap",…} ]
phase lock | peek | burn  -> [] for every source; tapSlot(ref in legal.pick) sends pick {refs:[ref]}
phase choose, [0,4] locked, legal.swap [0,1,2,3,5]
  movesFrom([0,4])        -> []
  movesFrom(["discard",nil]) -> 5 × swap (no [0,4])
phase choose, discard locked, legal.swap []
  movesFrom([0,2]) -> [] ; movesFrom(["discard",nil]) -> []
state.void_offer set, or status != "playing"  -> [] and canFlip false for everything
```

### 1.6 Action buttons: `actionAllowed(action)` (`board.js:2103-2121`)

The five actions (`board.js:552-558`): `flip` `Flip`, `swap` `Swap`, `draw` `Draw`, `discard` `Discard`, `end_turn` `End Turn`. They exist twice: the desktop action bar (`[data-actionbar]`, shown only at `min-width: 760px` and `hover: hover`, `style.css:3757-3759, 6304-6319`) and the phone side buttons beside the piles (`[data-side-actions]`: left of go-fish = Flip, Draw; right of discards = Swap, Discard, End Turn — `board.js:659-671`). Layout is C1; enabling is here.

With `picked = board.selected`, `own = picked.count == 1 && picked[0][0] == me`, `index = own ? picked[0][1] : nil`:

| Action | Enabled iff (after the gate, and `!busy`) |
|---|---|
| `flip` | `picked.count == 1 && picked[0][0] == "draw"` → `legal.draw`; otherwise `own && legal.flip.includes(index)` |
| `draw` | `legal.draw` |
| `discard` | `legal.discard` |
| `end_turn` | `legal.end_turn` |
| `swap` | `picked.count == 2` → `movesFrom(picked[0])` contains `picked[1]`; otherwise `own && legal.swap.includes(index)` |

None of the five is ever enabled by a lock, peek or burn, and Swap is enabled by Socialism, a bonus swap or a Beggars trade only with **two** cards selected, which only the controller can do.

Visibility (`board.js:3906-3919`): action-bar buttons are always present, `disabled` when not allowed (opacity `0.35`, `style.css:6391-6394`). Side buttons are `hidden` when `board.staged` exists **or** the button is disabled — on phones only the usable actions are shown.

### 1.7 `barAction(action)` — what the buttons do (`board.js:4159-4174`, wired at `app.js:5436-5440`)

| Button | Behavior |
|---|---|
| Flip | `picked.count > 0` → `flipMove(picked[0])` (§3.3); else nothing |
| Swap, 2 picked | find `movesFrom(picked[0])` whose ref is `picked[1]` → `playMove(item.action, item.extra, {from: picked[0], to: picked[1], label: item.label})`; none → nothing |
| Swap, 1 picked | `playMove("swap", {index: picked[0][1]}, {from: picked[0], label: "swap"})` |
| Discard | `playMove("discard", {}, {from: ["held",null], to: ["discard",null], label: "discard"})` |
| Draw, End Turn | `move(action)` — sent at once, never staged |

`playMove` stages when Confirm moves is on (§6). A `[data-action]` button on the results (`next_round` / `rematch`) goes through `resultsMove` (§17.4, `app.js:5438`); any other one calls `move(action)` directly (`app.js:5439`).

### 1.8 Modal decisions (rendered by C1's `renderModal`, `board.js:3689-3727`; clicks at `app.js:5412-5428`)

**Beggars guess** — shown while `legal.guess` (panel `c-p4`, aria-label `Beggars rank guess`):

- Title `Beggars Will be Choosers`; body `Guess the hidden card in row {floor(target/3)+1}, column {target%3+1}.`
- 13 rank buttons labelled `A`,`2`…`10`,`J`,`Q`,`K` (aria `Guess {label}`), five to a row (`style.css:5423-5428`) → `move("guess", {rank: 1…13, save: board.guessSave})`.
- **A guess must be made: there is no passing** and no ✕ (both gone since 1.7.0; the server answers a null rank `422` `Choose a rank to guess.`, `server.py:2087-2090`).
- Under the ranks, a switch row (`role="switch"`, full width, `1.5rem`, styled as a preference row, icon `checkmark.circle.fill` 24): `Save choice and don't show again` with the value `On` / `Off` (`board.js:3705`, `style.css:12134-12138`). Tapping it flips `board.guessSave`, plays haptic `snap` and redraws the modal; nothing is sent (`app.js:5412-5416`).
- Below it a note (`600 1.3rem/1.3`, centered, opacity `0.85`): off → `Just for this game.`; on → `The rank you pick now is guessed for you for the rest of this game.`
- The switch goes back to off only after a guess is **accepted** (`app.js:5417-5421`); refused, it stays as set. `board.guessSave` is not cleared by `mountBoard`.
- Saved (`save: true`), the server makes the same guess for this player at once, every later time one is theirs in this game, so no modal appears again (`game.py:409-412, 489-498`). Both players are told by toast (§15.8).

**Fantastic 4** (named `4 of a Kind` at 1.4.0) — shown while `legal.keep_layout` (panel `c-p4`, aria-label `Arrange four of a kind`):

- Title `Fantastic 4`; body `Choose two columns for the four matching cards, or keep your layout. Hidden cards stay hidden.`
- Buttons `Columns 1 + 2`, `Columns 1 + 3`, `Columns 2 + 3` (`data-columns` `"0,1"`, `"0,2"`, `"1,2"`), each disabled unless its pair is in `legal.arrange` → `move("arrange", {columns: [a,b]})`. (A pair of columns that would have to move a locked card or a burned place is not offered, `game.py:569-572`.)
- `Keep layout` → `move("arrange", {columns: null})`.

Neither modal can be dismissed any other way (controller B is ignored on `.modal-shade`, `gamepad.js:394`). Neither is staged. If the move clock runs out on them, the server guesses a random rank / keeps the layout (§16).

### 1.9 Turn helpers used by input

- `myTurn()` (`board.js:1636-1642`): false for spectators, when `status !== "playing"`, or `phase === "over"`; in `setup` → `legal.flip.length > 0`; otherwise `g.decision_player === me`.
- `ownTurn()` (`board.js:1653-1658`): like `myTurn`, except in `guess`/`guess_trade` it is `g.current === me` (your turn continues while an opponent guesses at your card).
- For `socialism`, `peek`, `lock` and `burn`, `myTurn()` and `ownTurn()` are both simply "the ability is mine" — including when it is mine during someone else's turn (§15.1).
- `pinnedCard()` (`board.js:3858-3862`): `[me, legal.swap[0]]` iff `myTurn()` ∧ phase ∈ {`revealed`, `drawn_revealed`} ∧ `legal.swap.length === 1`; else null. The card just flipped is the only one in play and stays selected until the turn is settled.

---

## 2. Pointer state machine

Listeners (`board.js:725-730, 758-760`): on the board element — `pointerdown`, `pointermove`, `pointerup`, `pointercancel` (→ same handler as up), `pointerleave` (→ `setHover(null)`), `wheel` (non-passive), `contextmenu` (prevented when on a `.slot`). Slots have `touch-action: none` and `-webkit-touch-callout: none` (`style.css:2650-2659`); the whole board has `touch-action: none` (`style.css:2015-2024`). Document-level listeners for the swipe are in §8.

### 2.1 Drag record (`board.js:4225-4241`)

```
drag = { slot, ref,
         second:  Bool,   // this press is the 2nd of a double-tap
         flipped: Bool,   // …and the flip was already played on press-down
         began:   ms,     // press time (for TAP_SLOP_MS)
         pointer: id,
         startX, startY,  // press position (client px)
         x, y,            // last pointer position
         time:    ms,     // last move time
         velocity: 0,     // smoothed horizontal px/s
         active:  false,  // has it become a drag
         moves:   [],     // movesFrom(ref), fixed at beginDrag
         hot:     nil,    // Move under the card right now
         settle:  timer } // 70 ms "stopped moving" timer
```

### 2.2 `pointerdown` (`board.js:4193-4246`) — in order

1. `slot` = the `.slot` under the press. **If it is the go-fish pile and `g.held` is set, use the held slot instead** ("a press on the pile's visible edge means the drawn card sitting on top of it").
2. **Staged move** (§6): if `board.staged` exists and the press is not inside `[data-confirm]` or a rules tag `[data-rules-for]`: remember `moved = staged.movers.contains(slot)`, call `cancelStaged()`, and **stop here** if `moved` or the press was on `[data-undo]` ("the cards just go back"). Otherwise continue: the same press can start a new gesture on another card.
3. **Lost lift**: if a `drag` exists, this event is primary and has a different pointer id → synthesize `pointercancel` for the old drag.
4. Ignore if: no slot, a drag still exists (second finger), `event.button > 0`, or the slot is `empty`.
5. `second = secondTap(ref)` (§3.1); `flipped = second && movesFrom(ref).isEmpty`.
6. If `second`: `lastTap = nil`, `selected = []`, `paintSelection()`, then `flipped ? flipMove(ref) : primeFlip(ref)` (§3.3).
7. Create `drag`, capture the pointer on the slot (failures ignored).
8. If not `second`: press squish `to({scale: 0.95, rx: 0, ry: 0})`.

### 2.3 `pointermove` (`board.js:4300-4345`)

Not the drag's pointer → only hover handling (§2.8). Otherwise, with `dx = clientX - startX`, `dy = clientY - startY`:

**While not active**

- `drag.flipped` → ignore all movement (the press can never become a drag).
- `hypot(dx, dy) < DRAG_START (7)` → ignore.
- else `swipeFromCard(drag, dx, dy)` (§8.3): if it takes the gesture, stop.
- else `beginDrag(drag)`.

`beginDrag` (`board.js:4247-4260`): `active = true`; if `second` → `unprime(ref)` ("it was the start of a drag after all"); `selected = []`; `paintSelection()`; slot classes: remove `returning`, add `dragging` (z-index 60, `style.css:3309-3311`); `drag.moves = movesFrom(ref)` (in a Tutorial step that takes one move, only that move: §17.1); `showTargets(drag.moves)` (§4.3); pickup pop `to({scale: 1.14, lift: 1})` + `kick({scale: 2.4})`; `haptic("grab")`.

There is **no legality check before a drag starts**: any non-empty card — an opponent's, on someone else's turn, as a spectator — lifts and follows the finger with no targets, and springs back on release. That includes locked cards, peeked cards and a burned place (the last has no card to see; its dashed outline stays put). The lock and eye stickers belong to the slot, not the card: they stay where they are while the card is lifted (`style.css:2683-2701`, `board.js:1043-1047`).

**Every move while active**

```
elapsed       = max(1, now - drag.time)                               // ms
drag.velocity = drag.velocity*0.6 + ((clientX - drag.x)/elapsed)*1000*0.4   // px/s, horizontal only
drag.x, drag.y, drag.time = clientX, clientY, now
to({ x: dx, y: dy, lean: clamp(drag.velocity*0.02, -20, 20) })        // spring targets, not a direct set
restart 70 ms timer → when it fires (still the same drag): to({lean: 0})
```

The card therefore chases the finger on the `x`/`y` springs (520/34), leans up to ±20° into horizontal travel (`0.02°` per px/s; positive = clockwise when moving right), and swings upright 70 ms after the finger stops. `scale` rests at `1.14`, `lift` at `1` (shadow offset/blur: C1). `rx`/`ry` stay 0 while dragging.

Then the hot target and the note:

- `hot = hotTarget(drag)` (§2.4). If it changed: remove `hot` class from the old target slot; set `drag.hot`; if non-nil: add `hot` to its slot, `kick({scale: 1.2})` on the dragged card, `haptic("snap")`.
- `drawing = ref[0] === "draw" && legal.draw && hypot(dx, dy) > 44`.
- `dragNote(drag, hot ? hot.label : drawing ? "release to draw" : nil)` (§2.5).

### 2.4 `hotTarget(drag)` — hit-testing (`board.js:4261-4281`)

```
center = poseOf(drag.slot)            // on-screen center of the dragged CARD (it lags the finger)
for item in drag.moves:
    slot = slotFor(item.ref); skip if nil or empty
    rect = slot.getBoundingClientRect()            // the target slot's upright layout box
    c    = center of rect
    inside   = pointer (drag.x, drag.y) is within rect (edges inclusive)
    distance = hypot(center - c)                   // card center → target center
    reach    = max(rect.width, rect.height) * 0.62
    if (inside || distance < reach) && distance < bestDistance: best = item
return best
```

A target is hot when **the finger is inside its box, or the dragged card's center is within 0.62 × the target's longer side of its center**. Among candidates, the smallest card-center distance wins (also for "inside" candidates). Pile slots are upright boxes of 8.822 × 12.3 rem even though their cards are drawn rotated ~90° (`style.css:2650-2654, 2665-2670`).

### 2.5 Drag note (`board.js:4282-4299`, `style.css:3406-3419`)

One fixed-position element `.drag-note` on `body`: text = the hot move's label, or `release to draw`. Position recomputed on every move: `left` = horizontal center of the dragged card's bounding box, `top` = that box's top − `6` px, with `transform: translate(-50%, -100%)` → centered above the card with a 6 px gap. Style: background = **the viewer's own seat color** (the table's `--p1`, copied onto the note as `--note` on every move; it was `--p3` yellow before 1.7.0), text `#fff`, `1.3rem`, padding `0.3rem 1rem`, radius `1.4rem`, `white-space: nowrap`, hard shadow `0.2rem 0.2rem 0 var(--shadow)`, z-index 90, no pointer events. Removed on release. Hidden entirely (as are target labels) when tooltips are off: `.no-tips:not(.bonus-move) .move-label, .no-tips:not(.bonus-move) .drag-note {display: none}` (`style.css:5830-5833`, pref `hideTips`) — **except during a bonus move of yours** (§4.4), when both are always shown.

### 2.6 `pointerup` / `pointercancel` (`board.js:4354-4407`)

`board.drag = nil`, clear the 70 ms timer, remove the drag note, release capture. `lifted = (event is pointerup)`.

`tapped()`:

```
if drag.flipped: return                       // already played on press-down
if !drag.second:
    to({scale: restPose(slot).scale})         // undo the press squish
    if lifted: tapSlot(ref, slot)             // §3.2
else if lifted && canFlip(ref): flipMove(ref) // 2nd tap of a double-tap on a card that could also be dragged
else: unprime(ref)
```

Then:

1. **Never became a drag** → `tapped()`. Done.
2. Was a drag: `clearTargets()`; `traveled = hypot(drag.x - startX, drag.y - startY)` (net displacement of the last reported position, not path length); `drawing = ref[0] === "draw" && legal.draw && traveled > 44`.
3. **Miss / refusal** — if `!lifted || busy || (!drag.hot && !drawing)`: `releaseDrag(slot)` (§2.7), `paintSelection()`; then if `lifted && !hot && !drawing && traveled < TAP_SLOP (30) && now - drag.began < TAP_SLOP_MS (280)` → `tapped()` ("a quick tap that slid a little under the finger is still a tap"), else `lastTap = nil`. Done. No toast is shown when a drop is refused because `busy`.
4. `lastTap = nil`. (Tutorial: a drop the step on show does not take → `releaseDrag`, `paintSelection()`, done; §17.1, `board.js:4387-4392`.)
5. **Confirm on and a hot target** → `stageMove({...drag.hot, to: drag.hot.ref, from: drag.ref})` (§6). Done. (A draw is never staged: "a draw just happens".)
6. **Immediate drop**: `haptic("drop")`; `to({lean: 0, scale: 1.04})` — the card **holds where it was dropped**; `board.pendingDrop = {key: refKey(ref), pose: poseOf(slot)}`; `ok = await (hot ? move(hot.action, hot.extra) : move("draw"))`; clear `pendingDrop` if it is still this one; if `!ok` or the slot still has class `dragging` → `releaseDrag(slot)`. On success the new state's card flights start from the drop pose (`syncCards`, `board.js:1334-1348` — C1).

### 2.7 `releaseDrag(slot)` — spring-back (`board.js:4346-4353`)

Remove `dragging`, add `returning` (z-index 55, `style.css:3315-3317`); `to({x: 0, lean: 0, rx: 0, ry: 0, ...restPose(slot)})`; when the springs rest, remove `returning`. `restPose` (`board.js:3868-3872`): not selected → `{scale: 1, lift: 0, y: 0}`; selected → `{scale: 1.07, lift: 0.8, y: -0.6*rem}`.

### 2.8 Hover (mouse / trackpad pointer only) — `setHover` (`board.js:4177-4192`)

Runs on `pointermove` with `pointerType === "mouse"` and no drag in progress; `pointerleave` on the board clears it. For iPad pointer parity:

- Leaving the previous slot (unless it is `dragging`): `to({rx: 0, ry: 0, scale: restPose(prev).scale})`.
- Over a slot that is not empty and not `dragging`: `px = clamp((clientX - rect.left)/rect.width - 0.5, -0.5, 0.5)`, `py` likewise → `to({ry: px*20, rx: -py*20})` (max ±10° tilt toward the pointer); and if not selected, `scale` → `1.06` if the slot has class `can-act`, else `1.02`.
- `can-act` = non-empty ∧ (`canFlip(ref)` ∨ `movesFrom(ref)` non-empty ∨ `ref ∈ legal.pick`) (`board.js:3891-3895`); it also gives `cursor: grab` (`style.css:3318-3320`).

### 2.9 State diagram

```
                 pointerdown on a non-empty slot (primary button, no drag in progress)
                 [first: go-fish → held redirect; a staged move is cancelled and may swallow the press]
                                         │
        ┌────────────────────────────────┼─────────────────────────────────┐
        │ not a second tap               │ second tap,                     │ second tap,
        │                                │ movesFrom(ref) non-empty        │ movesFrom(ref) empty
        ▼                                ▼                                 ▼
 ┌──────────────┐               ┌─────────────────┐               ┌──────────────────┐
 │ PRESSED      │               │ PRESSED-PRIMED  │               │ PRESSED-FLIPPED  │
 │ scale → 0.95 │               │ primeFlip(ref)  │               │ flipMove(ref)    │
 │ rx, ry → 0   │               │ (nothing sent)  │               │ (sent on press)  │
 └──────────────┘               └─────────────────┘               └──────────────────┘
   │    │    │                     │    │    │                       │
   │    │    │ T3                  │    │    │ T3                    │ T7
   │    │    ▼                     │    │    ▼                       ▼
   │    │  ┌──────────────────────────────────────┐                IDLE
   │    │  │ DRAGGING                             │
   │    │  └──────────────────────────────────────┘
   │    │ T2        │ T4 / T5 / T6
   │    ▼           ▼
   │  SWIPING     IDLE (or STAGED, §6)
   │  (§8.3)
   │ T1                            │ T1p (from PRESSED-PRIMED)
   ▼                               ▼
  IDLE                            IDLE
```

| # | From | Trigger | Side effects | To |
|---|---|---|---|---|
| T1 | PRESSED | `pointerup`, travel never reached 7 px | `scale → restPose.scale`; `tapSlot(ref, slot)` (§3.2) | IDLE |
| T1 | PRESSED | `pointercancel` | `scale → restPose.scale` only | IDLE |
| T1p | PRESSED-PRIMED | `pointerup` and `canFlip(ref)` | `flipMove(ref)` — the flip is sent now | IDLE |
| T1p | PRESSED-PRIMED | `pointerup` and not `canFlip`, or `pointercancel` | `unprime(ref)` | IDLE |
| T2 | PRESSED | travel ≥ 7 px, opponent's card, `movesFrom` empty, `abs(dx) > abs(dy)`, `canCycle()` | `board.drag = nil`, release capture, `scale → 1`, swipe tracking starts at the press point | SWIPING |
| T3 | PRESSED, PRESSED-PRIMED | travel ≥ 7 px (and not T2) | `beginDrag`: from PRIMED first `unprime(ref)`; selection cleared; class `dragging`; targets shown; `scale → 1.14`, `lift → 1`, kick `scale 2.4`; haptic `grab` | DRAGGING |
| – | DRAGGING | every `pointermove` | `x, y →` finger offset; lean from velocity; hot target (haptic `snap`, kick `scale 1.2`); drag note | DRAGGING |
| T4 | DRAGGING | `pointerup` on a hot target, Confirm on | `stageMove` (§6) | IDLE, move staged |
| T5 | DRAGGING | `pointerup` on a hot target with Confirm off, **or** go-fish pile dragged > 44 px (any Confirm setting) | haptic `drop`; hold at drop pose (`lean → 0`, `scale → 1.04`); `move(...)`; on failure `releaseDrag` | IDLE |
| T6 | DRAGGING | `pointerup` with no hot target and not drawing; or `busy`; or `pointercancel` | `releaseDrag`; `paintSelection()`; then if lifted ∧ no hot ∧ not drawing ∧ net travel < 30 px ∧ press lasted < 280 ms → the tap action of the state it came from (T1 / T1p); else `lastTap = nil` | IDLE |
| T7 | PRESSED-FLIPPED | any movement | ignored (can never become a drag) | PRESSED-FLIPPED |
| T7 | PRESSED-FLIPPED | `pointerup` / `pointercancel` | nothing (already played) | IDLE |

Every exit to IDLE also: clears the 70 ms lean timer, removes the drag note, releases pointer capture, sets `board.drag = nil` (`board.js:4357-4362`).

What distinguishes the gestures:

| Gesture | Definition |
|---|---|
| Tap | press and lift with < 7 px of travel at every sampled move (no time limit); or a drag that ended on no target with net travel < 30 px **and** total duration < 280 ms |
| Double-tap | a press on the same ref within 400 ms (inclusive) of the previous tap's **lift**, while `canFlip(ref)`; recognised on the second press's **down** |
| Drag | travel ≥ 7 px from the press point (not from a press-down flip; not converted to a swipe) |
| Swipe | §8: a press in the opponent's area off a card, or on an opponent's card with no moves, travelling ≥ 7 px mostly sideways at a table of 3+ |

---

## 3. Tap and double-tap

### 3.1 `secondTap(ref)` (`board.js:4417-4420`)

`lastTap != nil && same(lastTap.ref, ref) && now - lastTap.time <= DOUBLE_TAP_MS && canFlip(ref)`. "Nothing about the table having changed in between matters, only that the card can still be flipped" — the state version may differ.

`lastTap.time` is stamped inside `tapSlot`, i.e. at the first tap's **lift** (pointer path) or at the key/controller activation. `lastTap` is cleared by: a recognised double-tap, a completed drag that was not a tap, `stageMove`, `grabCard`.

### 3.2 `tapSlot(ref, slot)` — single tap (`board.js:4422-4471`)

Called on pointer lift (§2.6), on keyboard activation of a focused slot (`app.js:5025-5031`: a click with `detail === 0` whose target is the slot itself), and by the controller's A button (`gamepad.js:385`).

1. Return if no game, void offer pending, `status !== "playing"`, or `ref[0] === "under"`.
2. If `secondTap(ref)` (keyboard/controller path; touch catches it on press) → `lastTap = nil`, `selected = []`, `paintSelection()`, `flipMove(ref)`. Done.
3. `lastTap = {ref, time: now}` — recorded **before** the turn check.
4. **Not my turn** (`!myTurn()`) → `popSlot(slot, 0.3)`: a nudge, no selection. Done.
5. **A lock, a peek or a burn is mine to use** (`legal.pick` non-empty): tapped ref ∈ `legal.pick` and `!busy` → `move("pick", {refs: [ref]})`, **sent at once** — no selection, no Confirm step, no undo, whatever the `Confirm moves` setting. Otherwise → `popSlot(slot, 0.3)`. Done either way. (`board.js:4436-4442`; §15.)
6. **Pinned card exists** (`pinnedCard()`):
   - tapped ref ≠ pinned and `movesFrom(pinned)` has a move to it, and `!busy` → `selected = []`, `paintSelection()`, `playMove(item.action, item.extra, {from: pinned, to: ref, label: item.label})`. Done.
   - otherwise → `popSlot(slot, tapped the pinned card itself ? 0.45 : 0.3)`, `selected = [pinned]`, `paintSelection()`. Done. (The pinned card cannot be deselected; other cards can only receive it.)
7. **Tap-then-tap**: exactly one card selected, it is not this ref, `movesFrom(selected[0])` has a move to this ref, and `!busy` → `selected = []`, `paintSelection()`, `playMove(item.action, item.extra, {from, to: ref, label})`. Done.
8. **Select / deselect**: `selected = selected.contains(ref) ? [] : [ref]`; `popSlot(slot, 0.45)`; `paintSelection()`.

Consequences

- Any non-empty slot can be selected on your turn, including ones with no moves (an opponent's card in `choose`); it just shows no targets.
- Selecting never needs the selected card to be the "source": tap the discard pile then one of your cards, or tap your card then the discard pile — both play `swap {index}`.
- Selecting a second card that is not a destination moves the selection to it (step 8), so tap A, tap B, tap B (within 400 ms of B's first lift) flips B.
- While `busy`, a tap on a destination does not play; it falls through to selection (step 7 → 8) or the pinned branch (step 6).
- **Quirk:** `lastTap` is recorded (step 3) before the pick branch. Peeking at one of *your own* face-down cards with a double-tap therefore flips it: the first tap sends the peek, and if the answer is back and your turn goes on in `choose` or `drawn` within 400 ms, the second press satisfies `secondTap` and sends `flip`.

### 3.3 Flips: priming, sending, queueing, retry

Flips and draws are **never staged**: "there is no confirm step for turning a card over" (`board.js:3774-3779`).

`primeFlip(ref)` (`board.js:3812-3822`) — the card starts turning before the server answers:

- no slot or empty → nothing.
- go-fish pile, or reduced motion → only `kick({scale: 2.2})` (a no-op under reduced motion).
- already face up, or already primed → nothing. (A card you have **peeked** at is drawn face up to you, so it counts here: flipping it plays no turn and no pop at all; when the answer comes it just loses its eye and its fade, `board.js:826-834, 3817`.)
- else record `primed[refKey] = slot`; `to({face: 140, lift: 1, scale: 1.1, rx: 0, ry: 0})`; `kick({scale: 2.2})`. Face `140` = lifted off the table and turned 40° from face-down, back still showing.

`flipMove(ref)` (`board.js:3780-3792`): if the Tutorial's step refuses it → resolve `false`, nothing starts to turn (§17.1); `haptic("flip")`; `primeFlip(ref)`; then

- if `busy`: if another flip is already queued for a different ref → `unprime(thatRef)` ("only the latest one waits"); `queuedFlip = ref`; resolve `false`.
- else `sendFlip(ref)`.

`sendFlip(ref)` (`board.js:3793-3811`):

1. If the card is primed and motion is not reduced → `to({face: 92})`: it keeps turning toward edge-on while the request is out, so the answer "carries it the rest of the way without a stop".
2. `ok = await move(ref is draw ? "draw" : "flip", ref is draw ? {} : {index: ref[1]}, {stillLegal: () => canFlip(ref)})` — the retry option of §5.4.
3. If `ok` ∧ `ref[0] === me` ∧ new `g.phase === "guess"` ∧ `g.guess_target === ref[1]` (Beggars: an opponent guesses before the card turns): `guessHeld = ref`; if still primed → `to({face: 140})` ("tipped back, its back showing, while they guess").
4. Otherwise `unprime(ref)`.

When the accepted state shows the card face up, C1's `syncCards` takes it out of `primed` and finishes the turn from the angle it had reached (`board.js:1327-1333, 1428-1430`; `flipSlot(slot, true, 0, primedFace)`), so step 4's `unprime` finds nothing to do.

`unprime(ref)` (`board.js:3824-3830`): remove from `primed`; if the slot is still on screen and still face down → `to({face: 180, lift: 0, scale: 1})` (lay it back).

`drainFlip()` (`board.js:3832-3838`, called at the end of every `renderBoard`, `board.js:1078`): if a flip is queued and `!busy`: clear the queue, then `canFlip(ref) ? sendFlip(ref) : unprime(ref)`. Because `move()` clears `busy` and re-renders in its `finally` (`app.js:3883-3886`), a queued flip goes out immediately after the in-flight move resolves, succeeds or fails, provided it is still legal in the state that move produced.

`settlePrimed()` (`board.js:1305-1310`, every `renderBoard`): if a card is `guessHeld`, `!busy`, and the phase is no longer `guess` → clear it and `unprime` (lays it down if the guess ended without turning it; nothing to do once it has turned).

Timeline of a double-tap on your own face-down card:

| Situation | 2nd press down | During press | Lift |
|---|---|---|---|
| card has **no** `movesFrom` (opening flips in `setup`; the go-fish pile) | `flipMove(ref)` — request sent now | movement ignored | nothing |
| card has moves (`choose`, `drawn`: it could be dragged) | `primeFlip(ref)` — starts turning to 140°, nothing sent | ≥ 7 px → becomes a drag, `unprime` | `canFlip` → `flipMove(ref)` (sends; face → 92°); else `unprime` |
| …and the drag then ends on no target within 30 px / 280 ms | | | `tapped()` → `flipMove(ref)` |
| pointer cancelled | | | `unprime(ref)` |

Committed vs laid back: committed when the server accepts (state shows the card face up, or phase `guess` holds it at 140°); laid back to 180° on refusal, on cancel, on the press becoming a drag, when a newer queued flip replaces it, or when a queued flip is no longer legal.

### 3.4 After a flip

On a successful `flip`, if the new state has `legal.swap.length === 1`, `move()` sets `board.selected = [[viewer, legal.swap[0]]]` (`app.js:3867-3869`), and `paintSelection` keeps enforcing the pin on every render (§4.1).

---

## 4. Selection visuals

### 4.1 `paintSelection()` (`board.js:3873-3921`) — runs at the end of every render and after every selection change

1. `selected = myTurn() ? selected.filter(onTable) : []`, where `onTable(ref)` = it has a slot on screen **or** it is a hand card `[seat, i]` that exists in `g.players`. ("Nothing stays outlined when it is not your turn; a card picked from an opponent's hand stays picked while you cycle to another opponent, so a bonus swap can trade cards between two opponents.")
2. If `pinnedCard()` exists and nothing is staged, carried, or actively dragged → `selected = [pinned]`.
3. For every slot: toggle class `selected`; if that changed and the slot is not `dragging`/`returning` → `to(restPose(slot))` and write the values immediately (so the stylesheet pose never shows for a frame); toggle class `can-act` (§2.8).
4. Targets: staged → `showTargets([])` ("the preview itself shows the move"); else carrying → `showTargets(carry.moves)` and re-add `hot` on `carry.hot`; else if no active drag → `showTargets(selected.count == 1 ? movesFrom(selected[0]) : [])`. (During an active drag the targets set by `beginDrag` are left alone.)
5. Every `[data-action]` button: `disabled = !actionAllowed(action)`.
6. `[data-confirm]` and `[data-undo]`: `hidden = !(staged && staged.ready)`; Confirm's aria-label = `Confirm: {staged.label}`.
7. Side action buttons: `hidden = staged exists || disabled`.
8. At the Tutorial's table, redraw the coach (it points at these buttons) — G.

Other places that change the selection: `accept()` clears it when `phase` or `decision_player` changed (`app.js:3594`); every successful `move()` clears it (`app.js:3865`); `enterRoom`/`mountBoard` clear it.

### 4.2 Selected card (`style.css:3321-3337`, `board.js:3868-3872`)

- Pose: `scale 1.07`, `lift 0.8`, `y −0.6rem` (springs; the CSS fallback is identical: `--scale: 1.07; --lift: 0.8; --dy: -0.6rem`).
- Outline `::after`: `inset: -0.5rem`, `border-radius: 2rem`, `border: 0.4rem dashed var(--p1)`, follows the card's own transform (translate, rotate `--rot + --lean`, scale), no pointer events.
- Breathing: `animation: march 1.6s ease-in-out infinite alternate`:
  ```css
  @keyframes march { to { filter: hue-rotate(12deg); opacity: 0.82; } }
  ```

### 4.3 Targets — `showTargets(moves)` / `clearTargets()` (`board.js:3840-3853`, `style.css:3341-3399`)

`showTargets`: clear all, then for each move whose slot exists and is not empty: add class `target`, set its `.move-label` text to the move's label. `clearTargets`: remove `target` and `hot` everywhere.

- Outline `::before`: `inset: -0.6rem`, `border-radius: 2.2rem`, `border: 0.4rem dashed var(--p1)`, `background: color-mix(in srgb, var(--p1) 14%, transparent)`, follows the card transform, z-index 3. Breathing: `animation: target-pulse 1.6s ease-in-out infinite alternate`:
  ```css
  @keyframes target-pulse { to { opacity: 0.8; } }
  ```
- **Hot** (`.target.hot`): `border-style: solid; border-color: var(--p3); background: rgb(255 203 32 / 0.3); animation: none;` and the outline scales to `--scale × 1.06`.
- Label `.move-label`: centered on the **slot** (`left/top 50%`, not rotated with the card), `padding: 0.3rem 0.9rem`, `border-radius: 1.4rem`, `background: var(--p1)`, `color: #fff`, `font-size: 1.3rem`, `line-height: 1.4`, hard shadow `0.2rem 0.2rem 0 var(--shadow)`, z-index 4. Hidden at `scale(0)`; on `.target` → `scale(1)`; on `.target.hot` → `scale(1.15)`, in the same colors (before 1.7.0 the hot label turned `--p3` yellow; the hot *outline* still does). Transition `transform 0.25s var(--spring)` where `--spring: cubic-bezier(0.34, 1.56, 0.64, 1)` (`style.css:190`).
- `--p1` inside the table is the viewer's own seat color (B/C1).
- Reduced motion: both breathing animations off (`style.css:6453-6464`, and for the in-game setting `6479-6486`). Tooltips off: labels hidden, outlines stay (`style.css:5830-5833`), except during a bonus move (§4.4).

### 4.4 Bonus moves show their labels whatever the setting (`board.js:1952-1969`)

`bonusMove()` = `status === "playing"` ∧ `phase` ∈ {`bonus`, `guess_trade`, `socialism`, `peek`, `lock`, `burn`} ∧ `myTurn()`. While true, the root carries the class `bonus-move`: the target labels, the drag note and your own prompt are all shown even with `Show tooltips` off, "as they come up seldom and work unlike a turn". The class is recomputed on every render. (Prompt wording: §15.2; the callout itself: C1 §8.)

**Quirk:** cards that a lock, peek or burn can be used on get **no outline**. The source calls them "lit", but the only thing that marks them is `can-act` (a `grab` cursor and a larger hover on a mouse). On a touch screen nothing on the table shows which cards can be picked; only the prompt says so.

---

## 5. Sending moves

### 5.1 Request (`app.js:3848-3888`, `server.py:296-308, 5001-5025`)

```
POST {base}/api/lobbies/{roomId}/action          (session cookie; Content-Type: application/json)
{ "action": <String>, "version": <state.version at send time>, ...extra }
```

`extra` fields by action: `flip {index}` · `draw {}` · `discard {}` · `end_turn {}` · `swap {index}` or `swap {refs: [ref, ref]}` · `pick {refs: [ref]}` (a lock, peek or burn) · `guess {rank: 1…13, save: Bool}` · `arrange {columns: [Int,Int]|null}` · `set_rule {rule: String, enabled: Bool}` · also `next_round {}`, `rematch {}` from the results (§17.4), `draft_pick {rule: String}` (§17.2) and `retry {}` (the Daily Puzzle dealt again, F). The model forbids unknown fields (`extra="forbid"`). Response `200`: the full snapshot for this seat (the same object the WebSocket pushes).

At a table played with no connection the same call is answered inside the app instead of by the server (`offlineRoute`, `app.js:502-505`); nothing in this appendix changes — J.

### 5.2 `move(action, extra = {}, opts = {})` — exact logic

```
if busy || state == nil || state.void_offer: return false         // silently
if tutorRefuses(action, extra): return false                      // Tutorial only, §17.1
roomId = state.id; ok = false; busy = true
try:
  for attempt in 0…:
    try:
      next = POST …/action {action, version: state.version, ...extra}
      if session.room_id != roomId: return false                    // left the table meanwhile
      ok = true
      board.selected = []
      accept(next)                                                  // §5.5; renders while busy is still true
      if action == "flip" && next.game?.legal.swap.count == 1:
          board.selected = [[next.viewer, next.game.legal.swap[0]]]
      break
    catch error:
      again = false
      if error.status == 409 && state != nil:
          try:
            accept(GET …/api/lobbies/{state.id}/state)              // re-read the table
            again = attempt < 2 && session.room_id == roomId && opts.stillLegal?() == true
          catch: (ignored)
      if again: continue                                            // resend with the new state.version
      toast(error.message); break
finally:
  busy = false
  if state != nil && page == "room": renderRoom()                   // re-enables buttons, drains a queued flip
return ok
```

### 5.3 Locking

One global `busy` flag. While it is set:

| Entry point | Behavior while busy |
|---|---|
| `move()` | returns `false`, no toast |
| action buttons | disabled (`actionAllowed`) |
| `playMove` with Confirm on | does not stage |
| tap on a destination | not played (falls through to select) |
| drag released on a target | springs back, nothing sent |
| `flipMove` | queued (`queuedFlip`), sent when the lock clears |
| tap on a card in `legal.pick` | not played; the card only nudges (`popSlot 0.3`) |
| a Rule Draft pick | ignored (`app.js:5430`) |
| the results' main button | waits up to 8 s for the lock, then sends (§17.4) |
| `confirmStaged`, `grabCard` | refuse (`false`) |
| `dropCarry` | puts the card back |

### 5.4 Errors

`api()` (`app.js:501-547`) throws `Error(message)` with `.status`: message = the response's `detail` when it is a string; `Check the form fields and try again.` when `detail` is not a string (validation errors); `The server could not complete the request.` when the body is not JSON. Every failure of a table action is shown with `toast(error.message)` (toast behavior: Appendix B/D; auto-dismiss 4200 ms, `app.js:420-431`).

| Case | What happens |
|---|---|
| `409` (any) | the table is re-read (`GET /state` → `accept`). With `stillLegal` (flips and draws sent through `sendFlip` only) and the check still passing: resent, up to **3 attempts in total** (attempts 0, 1, 2). Otherwise toast. |
| session lost (the server restarted: `detail` starts `Open the home page to create a session.` or `Refresh the page and try again.`) | not shown: the session is reopened (`GET /api/session`) and the same request sent once more (`app.js:499, 535-541`) |
| `409` stale version | toast `The table changed. Please try your action again.` (`server.py:1968-1969`; `next_round` and `rematch` are never refused for a stale version) — after the refresh, so the table already shows the new state |
| `409` void offer pending | `Respond to the pending offer before continuing play.` (`server.py:1958-1959`) |
| `409` not playing | `This table is not playing a game.` (`server.py:2031-2032`) |
| `403` | `It is not your decision.` (`server.py:2064-2065`) · `You do not have a seat.` (`server.py:1970-1971`) · `Lobby rules stay fixed during a match.` (`server.py:2044-2045`). Toast only; no refresh. |
| `409` rules | `Rules can only change before you flip a card.` (`server.py:2046-2047`) |
| `409` others | `There is nothing to pick right now.` (`server.py:2103-2104`) · `Draft your rules first: the cards are turned up once both of you have.` (`server.py:2037-2038`) · `The race is over.` / `The race has not started yet.` (Puzzle Rush, `server.py:5006-5009`) |
| `422` game rule violations (`ValueError` text, `server.py:5013-5014`) | e.g. `You cannot flip a layout card right now.` · `Choose a face-down card to flip.` · `Reveal exactly two of your own cards to start.` · `You may draw once, before or after flipping your own card.` · `Select an eligible card from your own layout.` · `Draw a card before discarding it.` · `You may end without another action only after flipping your own card.` · `Select two different table cards for the bonus swap.` · `Choose an existing table card.` · `Choose the guesser's highest and the opponent's lowest eligible visible card.` · `Choose a card rank to guess.` · `Choose a rank to guess.` · `A locked card, or an empty place, can't be swapped.` · `Pick one of the cards that are lit.` · `Pick one of your face-up cards and one of theirs.` · `There is nothing to use right now.` · `Pick one card.` · `Those columns can't hold the four matching cards.` · `No cards available to draw.` · `The deck is empty.` (a puzzle's) (`game.py:387-1001`), `Select two different cards.` · `Invalid card selection.` (`server.py:1687-1695, 2087-2107`). Toast only. |
| Network failure (no HTTP response) | toast `You're offline.` when the device says it has no connection, else `Can't reach Golf. Check your connection.` (`offline.js:35-39`, `app.js:514-522`). Not resent by itself. |
| Any failure | the card involved returns: `releaseDrag` after a drop (`board.js:4406`), `unprime` after a flip (`board.js:3809`), movers released after a failed Confirm (`board.js:4038-4042`). |

The 409 retry exists because "someone else acting at the same moment (opening flips are everyone's at once) only changes the table's version" (`board.js:3798-3800`).

### 5.5 Reconciling WebSocket snapshots and POST responses — `accept(next)` (`app.js:3563-3596`)

Both paths deliver the same full snapshot and both go through `accept`:

1. **Stale rule**: `if state && state.id === next.id && next.version < state.version → ignore`. Strictly older only; an **equal** version is accepted and re-rendered (emotes, presence and watcher counts are broadcast without bumping the version — "Cosmetic events must not invalidate a simultaneous card action", `server.py:5100`). A snapshot for a different table id is always accepted.
2. `syncEmotes(next)` (§10.5).
3. `changed` = phase differs or `decision_player` differs from the old state.
4. `state = next`; if this state is the one that finished a game you are seated at (`playing` → `round_over`/`finished`, same table, not a Puzzle Rush), flags are looked up after `700` ms and records after `900` ms (H); `renderVoidOffer()` (§10.4).
5. Pass & play (`next.local`) → `holdForPass(next)` (§13.12). Any other table: a "pass it on" card or cover still up from a pass & play table is removed (`app.js:3580-3585`).
6. Spectator: `next.viewer = min(watchSeat, names.count - 1)`; if the table is `closed` → follow the players to their next game. Otherwise `session.room_id = next.id`.
7. If the current page is one of the side pages (`history`, `stats`, `account`, `patches`, `notifications`, `rules`, `leaderboard`, `cards`, `spectate`, `passplay`, `tournament` — `app.js:27`) → stop: state is kept current but nothing is drawn.
8. `page = "room"`; if `changed` → `board.selected = []`; `renderRoom()`.

Whichever of the socket push and the POST response arrives first applies the new version; the other is an equal-version no-op re-render (the card diff finds nothing changed, `board.js:1321-1325`).

### 5.6 Optimism

**The client never changes `state` locally.** Nothing in the game model is predicted. What is applied before the server answers is presentation only:

| Local effect | When | Undone if refused |
|---|---|---|
| dropped card holds at its drop pose (`lean 0`, `scale 1.04`), `pendingDrop` recorded | immediate drop (§2.6 step 6, `dropCard`) | `releaseDrag` |
| staged preview positions stay as they are | Confirm pressed (§6.5) | `releaseDrag` on every mover |
| flip priming: face 140° → 92° | double-tap / Flip (§3.3) | `unprime` → 180° |
| haptics `flip`, `drop`, `grab`, `snap` | at the gesture | – |
| selection cleared | when the move is played or staged | – |

### 5.7 Connection (`app.js:3507-3562`; the socket itself is Appendix A)

- `wss|ws://{host}{base}/ws/{id}`; on open sends `hidden` or `visible`, spectators also `seat:{n}`; `ping` every `20000` ms.
- On close (not replaced by a newer socket): if it had opened, the page is the table and the document is visible → toast `Reconnecting to the table…`; retry after `1800` ms.
- On `visibilitychange` / window `focus` / `blur`: report `hidden`/`visible`; if back in front on the table page with no open or connecting socket → reconnect at once.
- Moves are plain HTTP and keep working while the socket is down; their response carries the new state.
- A table played in this browser with no connection opens no socket at all (`app.js:3517-3518`; J).

---

## 6. Confirm moves

### 6.1 The setting

`wantsConfirm()` = `prefs.confirm` (`board.js:3924`), default **`true`** (`ui.js:342`), shown in the table menu as `Confirm moves` (`app.js:1902`). Turning it off calls `cancelStaged()` (`app.js:2274`).

`playMove(action, extra, info)` (`board.js:3926-3930`): Confirm off → `move(action, extra)`. Confirm on → if `!busy`, `stageMove({action, extra, ...info})`; resolves `false`.

### 6.2 What is staged

| Staged (Confirm on) | Never staged |
|---|---|
| every `swap` and `discard`, Socialism's swap included: a drag dropped on a hot target; tap-then-tap; the Swap and Discard buttons; controller X (discard), RB (swap), trigger-carry drop | flips and draws by any route (double-tap, Flip/Draw buttons, dragging the go-fish pile, controller LB/Y); `end_turn`; `pick` (lock, peek, burn); `guess`; `arrange`; `draft_pick`; `set_rule`; `next_round`; `rematch` |

### 6.3 `stageMove(staged)` (`board.js:3971-4018`)

0. Tutorial: a move the step on show does not take is refused — `selected = []`, `paintSelection()`, stop (§17.1).
1. If something is already staged → `cancelStaged(false)` (and re-render the tags if it had a score preview).
2. `item = board.staged = {...staged, version: state.version, ready: true, movers: [], preview: nil}`. (`ready` is always `true` at once: "Confirm and Undo are there at once: the preview plays out beside them".)
3. `plan = previewPlan(item)` minus pairs with a missing slot or `slot === to`.
4. `selected = (item.from && plan is empty) ? [item.from] : []`; `lastTap = nil`; `paintSelection()` (hides targets and side actions, shows Confirm/Undo); `previewScore(item)` (§6.6).
5. If the plan is empty, stop (no card moves, no haptic).
6. For each slot in the plan, its **rest pose** = current on-screen pose minus its current spring offsets (`x`, `y`, `lean`).
7. For each `[slot, to]` (skipping an `empty` slot): add to `item.movers`; classes: remove `returning`, add `dragging`; `to({x: goal.x - from.x, y: goal.y - from.y, lean: goal.angle - from.angle, scale: 1.04, lift: 0.8, rx: 0, ry: 0})` — every card involved travels to where the move will leave it and turns to lie the way its new place does (a card dragged there glides the rest of the way from the drop point).
8. `haptic("snap")`.

### 6.4 `previewPlan(item)` — `[card's slot, slot it lands on]` (`board.js:3935-3956`)

| Move | Plan |
|---|---|
| `discard` | held → discard pile |
| `swap {refs:[a,b]}` (bonus, trade, Socialism) | a → b's place, b → a's place |
| `swap {index}` with a drawn card | held → hand slot `[me,index]`; that hand card → discard pile |
| `swap {index}` without a drawn card | top discard → hand slot; that hand card → discard pile (they trade places) |
| anything else | nothing |

Swapping into a **burned** place plans the same two moves, but the place has no card to see: only the incoming card is seen to travel.

Cards keep the face they have (a face-down hand card slides to the discard pile still face down; nothing hidden is revealed in a preview).

### 6.5 Buttons, Undo, Confirm

- Markup (`board.js:660, 669`): **Undo** — icon `delete.left.fill` (30), label `Undo`, in the column left of the go-fish pile. **Confirm** — icon `checkmark.circle.fill` (30), label `Confirm`, in the column right of the discard pile; aria-label `Confirm: {label}` (e.g. `Confirm: swap with discard`). Both `hidden` unless `staged.ready`; they pop in with the `pop` keyframes (`from {scale: 0.6; opacity: 0}`) over `0.16s` (`style.css:3628-3633, 3691-3695`). While they show, all five side action buttons are hidden.
- `confirmStaged()` (`board.js:4029-4047`; click `app.js:5074`): refuses if nothing staged, not `ready`, or `busy`. Else `staged = nil`, `selected = []`, `paintSelection()`, `haptic("drop")`, `ok = await move(staged.action, staged.extra)`. "The cards stay where the preview left them; the new state settles from there." After: each mover still on screen — `ok` → remove `dragging`; not ok → `releaseDrag`. Then on success any mover that still has live spring values → `releaseDrag` (glide whatever is left home).
- `cancelStaged(paint = true)` (`board.js:4019-4028`; Undo click `app.js:5075`): `staged = nil`; `releaseDrag` every mover still on screen; `selected = []`; if `paint`: `paintSelection()` and, if a score preview was showing, re-render the tags ("the bar goes back to the table as it is").

### 6.6 Score preview while staged — `previewScore(item)` (`board.js:3958-3970`)

Only for `swap`/`discard`, and **only when `state.score_preview !== false`**. **Quirk:** Socialism's swap asks too, but the server previews `refs` only in `bonus` and `guess_trade` and answers `422` `Only a swap or a discard can be previewed.` (`server.py:2186-2195`); the error is swallowed, so a staged Socialism swap never shows a new score.

```
POST {base}/api/lobbies/{id}/preview   { action, version: item.version, ...item.extra }
200 → { version, effect_totals: [Int], effects: [[String]], modifier_counts: [Int], face_values: [Int] }
```

(`server.py:2168-2197, 4990-4999`.) The server plays the move on a copy and scores only face-up cards; `face_values[p]` = sum of base points of player p's face-up cards after the move. The result is kept (`item.preview = result`, tags re-rendered) only if this item is still the staged one **and** `result.version === state.version`. All errors are swallowed ("a server from before previews: the bar keeps what it showed").

What the tags show while `staged.preview` exists (`renderTags`, `board.js:1841-1913`; visuals C1):

- Score tag of each side: `preview.effect_totals[player]` instead of the live total (unless phase `over`); the digits roll as for any score change; aria-label gains ` once this move is confirmed` when it differs.
- Rules tag: switches to the preview form when `side === "me"` **or** that player's previewed total differs from the live one. Then: `total = preview.effect_totals[p]`, `count = preview.modifier_counts[p]`, `delta = total − preview.face_values[p]`; text
  `New score: {total}pts` (bold, class `new-score`) / line break / `{count} Rule{s} ({±delta}pts)`
  instead of the normal `{count} Rule{s} in` / `play ({±delta}pts)`. (`Rule` singular when count is 1; `signed` prefixes `+` for positive, `board.js:1632`.) Class `previewing` is toggled on the tag. No rule for `.previewing` or `.new-score` exists in `style.css` (the only stylesheet), so the only visible difference is the text and the browser's default bold of `<b>`.
- Stickers on the rules tag come from `preview.effects[p]`, reordered so what the move newly sets off comes first: `poisoned_card` (if new) first, then other new rules, then rules already showing; first 3 shown (`board.js:1882-1889, 1905-1908`).

**Host turned score previews off** (`state.score_preview === false`; `Room.shows_previews`: the host's choice, **always on against Golfbot, never in a puzzle** — `server.py:517-520, 1402`): staging, card preview, Confirm and Undo all work the same; no request is made and the tags do not change. (The endpoint would answer `403` `The host turned off score previews at this table.`, also at a puzzle, `server.py:4994-4995`.) `g.near_rules` is also empty then, so no `one move away` pills (§9.4).

### 6.7 What calls a staged move off

| Trigger | Source |
|---|---|
| Undo button | `app.js:5075` (and the press itself, below) |
| **Any press inside the table** other than on Confirm or a rules tag — another card, a pile, the gear, the emote button, a score tag, empty felt. If it lands on one of the moved cards or on Undo, the press does nothing else; otherwise it also starts its own gesture. | `board.js:4199-4205` |
| Keys `Escape`, `Delete`, `Backspace` (§11) | `app.js:5532-5542` |
| A new state: `staged.version !== state.version` or `status !== "playing"` (checked at the top of every `renderBoard`) — any real table change, including the turn moving on, the move clock running out (§16) or a void offer (it bumps the version). An equal-version re-render does not cancel. | `board.js:1058-1062` |
| Staging another move | `board.js:3978` |
| Turning `Confirm moves` off | `app.js:2274` |
| Results coming up (`settleLifted`: staged dropped, lifted cards set down) | `board.js:2666-2676` |
| Controller: moving the cursor, or B | `gamepad.js:316, 402` |
| The table being rebuilt (`mountBoard`) | `board.js:716` |

Rules can be read without losing the staged move: opening a rules tag's sheet does not cancel it (`board.js:4199-4201`).

---

## 7. Carry mode (controller trigger-drag) — board.js side

Appendix E owns the buttons and stick; this is what they drive.

`board.carry = {slot, ref, moves, hot, home: poseOf(slot), x: 0, y: 0, version: state.version}`.

**`grabCard(slot)`** (`board.js:4059-4080`): refuse (`false`) if `busy`, already carrying, something staged, or a pointer drag exists. `moves = movesFrom(ref)` filtered to destinations that have a non-empty slot on screen. None → `popSlot(slot, 0.3)`, `false`. Else `selected = []`, `lastTap = nil`, `paintSelection()`, create `carry`, classes (remove `returning`, add `dragging`), `showTargets(moves)`, `to({scale: 1.14, lift: 1})` + `kick({scale: 2.4})`, `haptic("grab")`, `true`. (Unlike a pointer drag, a card with nowhere to go cannot be picked up.)

**`carryBy(dx, dy)`** (px step; `board.js:4085-4131`):

1. `carry.x = clamp(carry.x + dx, board.left − home.x, board.right − home.x)`; `y` likewise with top/bottom — the free position stays inside the board's bounds.
2. `at = home + (x, y)`. For a move, its **well**: center of the target slot's box, `pull = max(width, height) × 0.5`, `away = hypot(at − center)`.
3. If snapped (`hot`) and `away > pull × 1.3` → let go ("it takes a firm push to pull free").
4. If not snapped: the nearest move with `away < pull` becomes `hot`, and the free position **jumps to its center** ("so leaving takes real travel").
5. If `hot` changed: move the `hot` class; on a new one `kick({scale: 1.2})`, `haptic("snap")`.
6. `to({x, y: (hot center or at) − home, lean: hot ? 0 : clamp(dx × 1.6, −18, 18)})`.

Controller speed: `48 × rem` px/s at full tilt, dead zone 0.18 (`gamepad.js:323-331`; E).

**`dropCarry()`** (`board.js:4133-4149`): `carry = nil`, `clearTargets()`. No `hot`, or `busy` → `releaseDrag`, `paintSelection()`. Confirm on → `stageMove({...hot, to: hot.ref, from: carry.ref})`. Else `haptic("drop")`, `paintSelection()`, `dropCard(slot, ref, hot)`.

**`dropCard(slot, ref, item)`** (`board.js:4049-4057`): identical to the immediate pointer drop — `to({lean: 0, scale: 1.04})`, set `pendingDrop`, `await move(item.action, item.extra)`, clear `pendingDrop`, `releaseDrag` on failure or if still `dragging`.

**`cancelCarry(paint = true)`** (`board.js:4150-4156`): `carry = nil`, `releaseDrag` if the slot is still on screen, optional `paintSelection()`.

A carry is dropped as stale exactly like a staged move (`carry.version !== state.version` or not playing → `cancelCarry(false)`, `board.js:1062`), when a sheet or dialog opens over the table (`gamepad.js:567`), when the controller stops being the input (`gamepad.js:507`), and at the results (`board.js:2668`).

Other controller entry points into this file: A → `tapSlot`; LB → `flipMove` if `canFlip && !busy` else `popSlot(0.3)`; RB → `barAction("swap")` (may temporarily form a 2-card selection); X → `playMove("discard", …)`; Y → `move("draw")`; LT → `cycleOpponent(1)`; a freshly drawn card auto-selects `["held", null]` once if nothing else is selected (`gamepad.js:364-377, 443-465, 587-599`).

---

## 8. Changing the opponent shown: swipe, button, trackpad

C1 documents what the slide looks like (`beginSlide`/`setSlide`/`settleSlide`/`endSlide`, `board.js:201-290`). This section is the gesture logic.

### 8.1 Preconditions and order

- `canCycle()` = a game exists ∧ `state.names.length > 2` ∧ the board is on screen (`board.js:160`). At a 2-player table there is no swipe at all.
- `otherPlayers()` = `g.turn_order` without the viewer; `neighbor(direction)` = `others[(indexOf(shown) + direction + n) % n]` — **wraps both ways** (`board.js:157-165`). With two opponents both directions reach the same one.
- Direction: `+1` = next in turn order, finger moving **left** (`dx < 0`); `−1` = previous, finger moving right.
- The view also resets by itself: whenever `"{id}:{round}:{turns}:{current}"` changes, the opponent shown becomes the player whose turn it is, or (on your own turn) the next player after you (`board.js:140-156`).

### 8.2 Zone swipe — document-level listeners (`board.js:4476-4490, 4503-4568`)

`tableSwipe = {pointer, x, y (press point), dx, at, time, velocity (px/ms), slide, plain}`.

**pointerdown** (document): if a swipe is already moving (`slide` or `plain`): a non-primary pointer is ignored entirely; a primary one first ends the old swipe as a cancel ("its lift was never reported"). Then: `tableSwipe = nil`; start tracking iff the press is inside the opponent's section (`.board:not(.board-ghost) .b-top` — rules tag, hand area, score tag, avatar, turn label gap, streak, cycle button) **and not on a `.slot`**, `button ≤ 0`, and `canCycle()`.

**pointermove** (same pointer): a mouse with no buttons down → end as cancel. `dx`, `dy` from the press point; `swipe.dx = dx`.

- Not yet sliding: `hypot(dx, dy) < DRAG_START (7)` → wait. Then **axis lock**: if `|dx| <= |dy|` or `!canCycle()` → abandon the swipe for this press (`tableSwipe = nil`). Otherwise the board captures the pointer.
- Already sliding but the board's slide is no longer this one ("something else moved the table on") → abandon.
- `direction = dx < 0 ? 1 : −1`. If there is no slide yet, or the direction flipped **and** `|dx| > 7` ("pulled back past where it began: the other neighbor comes in"): end the old slide (uncommitted → the original opponent returns) and `beginSlide(direction)`. If that returns nil (reduced motion) → `swipe.plain = true`, stop.
- `velocity = velocity × 0.6 + ((clientX − at) / max(1, now − time)) × 0.4` (px/ms); update `at`, `time`.
- `setSlide(slide, dx)`: the side follows the finger **1:1**, clamped to `[−width, 0]` for direction +1 or `[0, width]` for −1, where `width` = the board's width (`board.js:237-239`).

**pointerup / pointercancel** — `endSwipe` (`board.js:4543-4566`): if nothing ever slid (`!slide && !plain`) the press was a tap and is left alone. Otherwise `swipeEnded = now`, release capture, `lifted = pointerup`:

- Plain (reduced motion): `lifted && |swipe.dx| > 24` → `cycleOpponent(dx < 0 ? 1 : −1)`.
- Sliding:
  ```
  flick  = (now − swipe.time < 120 ms) ? swipe.velocity × (−slide.direction) : 0   // px/ms toward completion
  far    = |slide.x| > slide.width × 0.3
  commit = lifted && (flick > 0.35 || (far && flick > −0.2))
  settleSlide(slide, commit);  if commit: spinCycle(slide.direction)
  ```
  i.e. it goes over when flicked that way faster than 0.35 px/ms at any distance, or when carried past 30 % of the board's width without being flicked back faster than 0.2 px/ms. "A finger that stopped before lifting has no flick left" (last move older than 120 ms). A cancel never commits. Settle: `170 + 250 × (remaining distance / width)` ms, ease-out cubic (`board.js:251-265`).

**The click after a swipe** (capture phase, `board.js:4569-4589`): a click within `200` ms of `swipeEnded` is swallowed (`stopPropagation` + `preventDefault`) — a swipe that began on the cycle button or a tag opens nothing.

### 8.3 Swipe from a card — `swipeFromCard(drag, dx, dy)` (`board.js:4491-4502`)

Called when a press on a card first travels ≥ 7 px (§2.3). It takes the gesture iff **all** hold: `canCycle()`; `|dx| > |dy|`; the slot is in the opponent's hand; `movesFrom(drag.ref)` is empty ("a card that has nowhere to go can't be dragged off, so a sideways pull on an opponent's swipes instead"). Then: `board.drag = nil`, release the slot's pointer capture, `to({scale: 1})` (undo the press squish), and start a zone swipe **at the original press point** (`trackSwipe({pointerId, clientX: startX, clientY: startY})`). The same move event then reaches the document listener and begins the slide.

Otherwise the press becomes an ordinary card drag: a vertical pull on an opponent's card, any pull on an opponent's card that has moves (bonus swap, Beggars trade), any pull at a 2-player table.

### 8.4 Button and callout (`board.js:4577-4586`)

- Tap `[data-cycle-next]`: player → `cycleOpponent(1)`; spectator → `watchNextSeat()` (the next seat's hand comes to the bottom, `app.js:2703-2711`) then `spinCycle(1)`.
- `cycleOpponent(direction)` (`board.js:172-181`): `beginSlide` + `settleSlide(slide, true)` (full-width slide, 420 ms), or with reduced motion just switch and redraw; then `spinCycle(direction)` (arrows rotate `direction × 360°`, 620 ms, `cubic-bezier(0.3, 1.25, 0.5, 1)`).
- Tap a turn callout carrying `data-goto` (`"{name}'s turn"` pointing at the cycle button) → `goToOpponent(player)`: a slide if they are an immediate neighbor either way, else a direct switch + `spinCycle(1)` (`board.js:183-190`).

### 8.5 Trackpad / wheel (`board.js:4590-4647`) — iPad trackpad parity

State `wheelSwipe = {slide, x, y, spent, stamp, timer}`; `WHEEL_QUIET = 120` ms. Listener on the whole board (not only the top).

Per wheel event:

1. Ignore if `ctrlKey` (pinch-zoom), `!canCycle()`, or the pointer is over `.summary`, `.modal-shade` or `.emote-pop` (panels that scroll).
2. `preventDefault()` — every event of the scroll is claimed, from the first.
3. If `event.timeStamp − stamp > 120` → `endWheel()` first (a new scroll). `stamp = timeStamp`; (re)arm a 120 ms timer → `endWheel`.
4. If `spent` (this scroll already turned the table) or a finger swipe is sliding → stop.
5. `unit = deltaMode === 1 ? 16 : 1`; `x −= deltaX × unit` ("scrolling right moves what is under the pointer to the left"); `y += |deltaY| × unit`.
6. Not sliding yet and (`|x| < 6` or `|x| <= y`) → stop ("barely begun, or mostly up and down").
7. `direction = x < 0 ? 1 : −1`; start (or restart in the other direction) the slide. Reduced motion (no slide): `|x| > 60` → `spent = true`, `cycleOpponent(direction)`; stop.
8. `setSlide(slide, x)`. Once `|slide.x| >= width × 0.35` → `spent = true`, commit (`settleSlide(slide, true)`, `spinCycle(direction)`).

`endWheel()` (scroll stopped): reset `{slide: nil, x: 0, y: 0, spent: false}`; a slide left part-way commits iff `|slide.x| > width × 0.15`, else returns.

"One continuous scroll turns the table once and no more": the rest of the gesture and its momentum are ignored until 120 ms pass with no event.

### 8.6 Interaction with cards and selection

- A press on a card never starts a zone swipe; only §8.3 can hand it over.
- A press that starts a swipe still runs the board's pointerdown first: a staged move is cancelled by it (unless the press is on a rules tag).
- Beginning a slide redraws the top with the next opponent (`showOpponent`, quiet: no pop-in); an uncommitted slide puts the original back (`board.js:233, 280-285`).
- The selection survives the change of opponent (§4.1 step 1); targets are recomputed for the slots now on screen.

---

## 9. Rules sheet and player stats sheet

### 9.1 Opening, closing, staying in step

- Opens from: either rules tag (`[data-rules-for="me"|"opp"]` → the viewer, or the opponent shown, `app.js:5099-5102`); the table menu's `Rules & scores`; a player button inside the sheet (`[data-sheet-player]`, `app.js:5092`); the rules chip on a player's stats sheet (`[data-rules-player]`: that sheet is put away first, `app.js:5095-5098`); the controller's View button (`gamepad.js:476-480`).
- `openRulesSheet(player)` (`app.js:3679-3686`): `openSheet(rulesSheet(player), player)`, then restore the scroll position remembered for `"{state.id}|{player}"`, and `510` ms later redraw the sheet once in place, as a table update would (an iPhone paint workaround, `app.js:662-676`: no visible effect is intended; a native app can ignore it). `openSheet` (`app.js:629-646`) marks the sheet root with the player index (that mark is what makes it a *rules* sheet), and adds class `entering` for `500` ms (its stickers hold still meanwhile). The sheet rises with `sheet-in 0.45s var(--spring)` from `translateY(60%)`, opacity 0 (`style.css:5568-5579`; sheet primitive: B/D).
- Scroll memory: saved whenever a sheet is opened or closed (`rememberRulesScroll`, `app.js:776-784`), per table and player, for the life of the page.
- Closes on: the `Close` button, a tap on the dimmed backdrop (`app.js:5004`), `Escape` (`app.js:5531`), controller B, any full page change (`show()`), the leave prompt opening (`app.js:3375`), a void offer/reply click (`app.js:5067`).
- **`closeSheetIfStale()` never closes anything** (`app.js:3621-3638`). On every `renderRoom` while a rules sheet is open it: records the scroll offset; records for every `[data-flip]` node its top, its `data-on`, and whether it was mid-glide; replaces the sheet with a fresh `rulesSheet(player)`; adds class `settled` (no entrance animation, `style.css:5581-5583`); restores the scroll; calls `glideRules(before)`.
- The sheet goes away with the table: when `state.game` becomes null (rematch back to the waiting room) the room renders through `show()`, which closes sheets (`app.js:3616, 609`).
- The table menu and the stats sheet are **not** kept in step (their player mark is empty).
- While any pop-up (sheet, dialog, modal) is up, the page under it does not scroll: a vertical swipe or wheel that the pop-up cannot use goes nowhere (`app.js:708-759`).

### 9.2 `glideRules(before)` (`app.js:3639-3678`)

Skipped with reduced motion or when nothing was recorded. For each `[data-flip]` node now present whose key existed before and whose top moved by ≥ 1 px (`dy = oldTop − newTop`):

- `toggled` = (it is a rule card and its `data-on` changed) or it was already gliding (a second redraw mid-glide keeps it riding on top).
- Not toggled: `translateY(dy) → none`, `380` ms.
- Toggled: class `gliding` (above the rest, own background `var(--c2)`, radius `1.6rem`, `style.css:5781-5787`), `520` ms, keyframes: `0 %` `translateY(dy)` + no shadow → `22 %` lifted shadow → `70 %` lifted shadow → `100 %` `none` + no shadow. Lifted shadow = `0.2rem 0.6rem 1rem color-mix(in srgb, {--shadow or rgb(0 0 0 / 0.25)} 50%, transparent)`; none = `0rem 0rem 0rem transparent`.
- Easing for both: `cubic-bezier(0.3, 1.15, 0.5, 1)`. `gliding` is removed when the animation finishes.

Keys: `rule:{key}` for rule cards, `section:In-Play` / `section:Not In-Play` for the section headings, `puzzle:{key}` for the cards of a puzzle's rule list (§9.3).

### 9.3 `rulesSheet(player)` — content, top to bottom (`board.js:4690-4726`)

Container: `section.sheet.rules-sheet.{seat color}`, dialog, aria-label `Rules in play`.

1. **Header**: `{mark}{name}`, where the mark is the star if `isYou(player)`, else the friend mark (two figures) if that player is your friend, else nothing (`nameMark`, `ui.js:281-283`), with a subtitle `{n} rules in play` + (` · House rules` if `state.house_rules`), where `n = (g.modifier_counts || state.modifier_counts || [])[player] ?? 0`. The word is always `rules` (it reads `1 rules in play`). `isYou` is false for spectators and pass & play (`board.js:1635`). Close button: icon `xmark.circle.fill` (44), label `Close`.
2. **Score tally** (`.tally`):
   - `Face-up cards` | `{faceValue} pts` — sum of `card.points` of that player's face-up cards (`board.js:1629-1631`).
   - one row per string in `g.effects[player]`: the rule's sticker(s) (24), then name | amount (§9.5). If there are none: one row `No rules are affecting this hand yet`.
   - total row: `Final score` when `g.phase === "over"`, else `Active score` | `{g.effect_totals[player]} pts`.
3. **Other players** (only when `state.names.length > 2`): one small button per other seat in seat order, in that seat's color, labelled with their name → opens their sheet.
4. Only when editable (§9.6): hint `You can change rules until you flip your first card.`
5. **Rule cards**:
   - editable → two sections (`ruleSections`, `board.js:4682-4689`): heading `In-Play` over the rules that are on (empty: `Base scoring only — no optional rules.`), heading `Not In-Play` over the rest (empty: `Every rule is in play.`).
   - not editable → only the enabled rules, no headings; none: `Base scoring only — no optional rules.`
6. At a **rule puzzle's** table, on your own sheet, not in a Puzzle Rush: heading `Puzzle rules`; hint `The rules your puzzles can be about, from the next puzzle on. House rules are always in.`; sub-heading `Add-ons` over a card for each of `puzzle.addons`, with a checkbox (on if its key is in `prefs.puzzleAddons`); sub-heading `House rules` over a card for each of `puzzle.house`, with a padlock (`lock.fill` 22, aria-label `{name}: always in`) where the checkbox would be (`board.js:4668-4680`). Tapping a checkbox sends nothing: it changes the preference, plays haptic `snap` and redraws the sheet in place (`app.js:5103-5111`). F owns what it does to the puzzles.
7. Not at any puzzle's table: heading `Match`, then a tally:
   - `Game {state.round} · {matchLength}` — `matchLength` (`app.js:325-332`): `Play until you leave` (best_of null) / `Single game` (1) / `{n} games · total pts` (points series) / `Best of {n}`.
   - one row per player: `{name}` | `{points} pts` (points series) or `{wins} win` / `{wins} wins`.
   - one row per finished game: `Game {round}: {winner's name}` or `Game {round}: draw` | scores joined with ` · `.
8. Only when more than 2 players: heading `Turn order · {g.deck_count} decks`, then the names in `g.turn_order` joined with ` → `, the current player underlined.
9. Footer hint: `{g.last_move}` / line break / `Face-down cards are not counted until the game ends.`

**Rule order** (`board.js:4699-4704`): the list (whole catalog when editable, else enabled rules, in catalog order) is stable-sorted by, first, rank descending — `2` if the rule is active for this player, `1` if it is in `g.near_rules` (only for the viewer's own sheet), else `0`; then House rules (`matchOptions.house_rules[key]`) before the others. In editable mode this order applies within each of the two sections.

Catalog order and names (`game.py:82-105`; descriptions are the first paragraph of each rule's section in `RULES.md`, served by `GET /api/rules`, `server.py:3284-3286`, `rule_help.py` — Appendix A): `royal_pairs` `J-J / Q-Q: bonus swap` · `angel_numbers` `Angel numbers` · `king_queen` `King-Queen: color scoring` · `holdem` `Hold 'em` · `v10` `V10 engine` · `tricky_straights` `Tricky straights` · `ripped_five` `Ripped 5` (was `The ripped 5`) · `roman_fives` `V2` · `beggars` `Beggars Will be Choosers` · `four_kind` `Fantastic 4` (was `4 of a Kind`) · `poisoned_card` `Poisoned Card` · `suited_rows` `Suited rows` · `all_in_color` `All in red/black` · and, new in 1.7.0: `socialism` `Socialism` · `capitalism` `Capitalism` · `colorblind` `Colorblind` · `interlocking_tens` `Interlocking 10s` · `peeking_nines` `Peeking 9s` · `burn_card` `Burn a card` · `v3` `V3` · `royal_rows` `Royal rows` · `v_color` `V-Color`.

House rules are now nine (`match_settings.py:4-9`, version `14`): `royal_pairs`, `angel_numbers`, `king_queen`, `v10`, `ripped_five`, `roman_fives`, `poisoned_card`, `all_in_color`, `suited_rows` (Hold 'em and Tricky straights left).

At a Rule Draft table where only one half of J-J / Q-Q was drafted (`state.rules.royal_only` = `"J"` or `"Q"`) the rule's card is shown as that half alone (`ruleAsPlayed`, `board.js:1085-1103`): name `J-J: bonus swap` (icon `j.circle.fill`) or `Q-Q: bonus swap` (`q.circle.fill`), description `A face-up pair of {Jacks|Queens} in a column swaps any two table cards (hands or pile tops), at turn end or the final reveal. Each {Jack|Queen} counts once per game, so a pair needs two unused ones.`, and only that pair's variant chip (`board.js:4651-4659`).

### 9.4 Rule card — `ruleHelpCard(rule, {player, on, editable, toggle, locked, flip})` (`app.js:4649-4675`)

Left to right: the rule's icon (30; `RULE_ICON`, `board.js:18-41`, fallback `star.fill`; the new rules': `socialism` `person.2.fill`, `capitalism` `dollarsign.circle.fill`, `colorblind` `drop.fill`, `interlocking_tens` `lock.fill`, `peeking_nines` `eye.fill`, `burn_card` `flame.fill`, `v3` `triangle.circle.fill`, `royal_rows` `rectangle.split.3x1.fill`, `v_color` `chevron.down`) · copy · right-hand column.

Copy: **name** + state pill; description; variant chips; examples (collapsed).

| State | Condition | Shown |
|---|---|---|
| active | rule ∈ `activeRules(player)`: the keys of `g.rule_previews[player]` when the server sends it, else the rules whose stickers that hand has earned (`board.js:1624-1627`) | pill `active` (`pill rule-state active`) |
| one move away | not active, `player === state.viewer`, rule ∈ `g.near_rules` (server: a single card placed in one of your spots would bring it into play; empty when score previews are off or outside play — `server.py:1676-1678, 2147-2165`) | pill `one move away` (`pill rule-state near`) |
| in play | `on` (enabled at this table), neither of the above | no pill |
| off | `!on` (only ever listed in editable mode) | card class `off`: everything but the right-hand column at opacity `0.5` (`style.css:5741-5743`) |

Pill colors (`style.css:222-243`): `active` — background `var(--ct)`, text `var(--paper)`; `near` on the Original and Pool themes — background `var(--c)`, text `var(--c2)`; on the dark themes (Poker, Night Golf, Focus) — background `color-mix(in srgb, var(--c) 40%, var(--c2))`, text `var(--ct)`.

Variant chips — `variantsHtml(key)` (`board.js:4651-4659`), icon (22) + label, from `RULE_VARIANTS` (`board.js:44-81`):

| Rule | Chips |
|---|---|
| `angel_numbers` | `flame.fill` `666: opponents ×6` · `dice.fill` `777: your score ÷7` · `8.circle.fill` `888: opponents ×8` · `star.fill` `999: your score ÷9` |
| `royal_pairs` | `j.circle.fill` `Jack pair` · `q.circle.fill` `Queen pair` |
| `king_queen` | `equal.circle.fill` `Same color: 5 pts` · `notequal.circle.fill` `Different colors: 15 pts` |
| `holdem` | `heart.circle.fill` `Flush` · `arrow.right.circle.fill` `Straight` · `house.circle.fill` `Full house` · `4.circle.fill` `Four of a kind` |
| `tricky_straights` | `arrow.up.right.circle.fill` `Ascending: adds to opponents` · `arrow.down.right.circle.fill` `Descending: subtracts from you` |
| `suited_rows` | `suit.diamond.fill` `Red row: adds to opponents` · `suit.club.fill` `Black row: subtracts from you` |
| `all_in_color` | `suit.heart.fill` `All red: opponents ×2` · `suit.spade.fill` `All black: your score ÷2` |
| `v_color` | `suit.diamond.fill` `Red V: adds to opponents` · `suit.club.fill` `Black V: subtracts from you` |

Right-hand column:

- (editable only) checkbox button: `role="checkbox"`, `aria-checked={on}`, aria-label = rule name; icon `checkmark.circle.fill` when on, `circle.fill` (class `bare`) when off, size 24.
- (locked only, a puzzle's House rules) the padlock in the checkbox's place; not a button.
- eye button: icon `eye.fill` (18) over the word `View` (`700 1.1rem/1.2`), aria-label `Show examples for {name}`, `aria-expanded`; opacity `0.85`, and while closed its icon pulses (`eye-pulse 1.2s ease-in-out infinite alternate`; off with reduced motion); opacity `1` and tinted `c-p3` while its examples are open (`style.css:6933-6950`). Tap toggles the examples block (`app.js:5050-5061`). Which examples are open is remembered per `"{player}:{rule}"` for the current table and forgotten when the table id changes (`matchExampleKey`, `app.js:4635-4643`), so they stay open across the live re-renders.

Examples block:

- **Live** — when `g.rule_previews[player][rule.key]` exists (`scoring.py:361-443`): caption `Your current cards` (viewer's sheet) or `{name}'s current cards`; then that player's six positions with only the participating face-up cards (`preview.indices`) shown and every other position face down; then `preview.note` if any (`Earned earlier; still applies.` for an Angel number whose row is gone; `Finisher penalty retained, including while cards are hidden.` for Poisoned Card).
- **Static** — otherwise, every entry of `RULE_EXAMPLES[rule.key]`: caption, hand, and for an entry with a second hand: second caption, second hand.

`exampleHand(cards)` (`app.js:4629-4634`): a 3-column grid of six half-size cards (`4.411rem × 6.15rem`, gap `0.6rem`, `style.css:6942-6944`); `null` = face down; a string like `"10H"` = label `10`, suit = last character. aria-label: the six values joined with `, `, `face down` for null. (Example cards are always drawn in the ordinary face, never in a custom design from Your Deck: `faceHtml(card, false)`, `board.js:500-524`.)

`RULE_EXAMPLES` (`app.js:4597-4628`), positions `[0,1,2 / 3,4,5]`, `–` = face down:

| Rule | Caption | Hand |
|---|---|---|
| `royal_pairs` | `Queen pair earns one bonus swap` | `QH – – / QS – –` |
| | `Jack pair earns one bonus swap` | `JH – – / JS – –` |
| `angel_numbers` | `666: every opponent's final score times 6` | `6H 6S 6D / – – –` |
| | `777: your final score divided by 7` | `7H 7S 7D / – – –` |
| | `888: every opponent's final score times 8` | `8H 8S 8D / – – –` |
| | `999: your final score divided by 9` | `9H 9S 9D / – – –` |
| `king_queen` | `Same-color King-Queen column: 5 points` | `KH – – / QD – –` |
| | `Different-color column: 15 points` | `KH – – / QS – –` |
| `holdem` | `Five-card flush: -5 points` | `AH 3H 6H / 8H JH –` |
| | `Five-card straight: -5 points` | `3H 4S 5D / 6C 7H –` |
| | `Full house: -5 points` | `3H 3S 3D / 8C 8H –` |
| | `Four of a kind: -5 points` | `4H 4S 4D / 4C AH –` |
| `v10` | `10, J, Q in a V: final score divided by 5` | `10H – JS / – QD –` |
| | `Inverted V also counts` | `– 10H – / JS – QD` |
| `tricky_straights` | `Ascending 3-4-5: +5 to opponent` | `3H 4S 5D / – – –` |
| | `Descending 5-4-3: -3 from your score` | `5H 4S 3D / – – –` |
| `ripped_five` | `The 5 of diamonds and a 5 in the opposite row cancel` | `5D – – / – – 5S` |
| | `Already in a column pair, the 5 of diamonds still rips one more 5 in the opposite row` | `5D – – / 5H – 5S` |
| `roman_fives` | `8 + 4 + (-2) = 10 base points: final score divided by 2` | `8H – 2S / – 4D –` |
| | `Inverted V: 5 + 4 + A = 10` | `– 4S – / 5D – AH` |
| | `Both Vs at once stack: final score divided by 4` | `6H 4S AD / 5C 3H AS` |
| `beggars` | `Your 10 is the unique highest visible value. Guess the chosen hidden card's rank before it flips` | `10H – – / – – –` |
| | second caption `Opponent: a correct guess trades your 10 for their lowest visible card after the reveal` | second hand `3H – – / – – –` |
| `four_kind` | `Four visible 4s may be arranged into two columns` | `4H 4S – / 4D 4C –` |
| `poisoned_card` | `First player to reveal all six during play: +1 before divisions` | `AH 3S 5D / 7C 9H KC` |
| `suited_rows` | `Red row: middle 4 adds +4 to every opponent` | `AH 4H 8H / – – –` |
| | `Black row: middle 4 subtracts 4 from you` | `AS 4S 8S / – – –` |
| `all_in_color` | `All six red: every opponent's final score times 2` | `AH 3D 5H / 7D 9H KD` |
| | `All six black: your final score divided by 2` | `AS 3C 5S / 7C 9S KC` |
| `socialism` | `After the opening flips your 10 and Queen show the highest score: swap one of them for one of the lowest scorer's face-up cards` | `10H QS – / – – –` |
| | second caption `The lowest scorer: their 2 or Ace can come to you` | second hand `2C AD – / – – –` |
| `capitalism` | `After the opening flips your 2 and Ace show the lowest score: peek at any one face-down card` | `2C AD – / – – –` |
| `colorblind` | `All four suits: -4 points` | `2S 5H 8D / KC 3S 9H` |
| `interlocking_tens` | `A column of 10s: lock any card on the table in place` | `10H – – / 10S – –` |
| `peeking_nines` | `A column of 9s: peek at any two face-down cards` | `9H – – / 9S – –` |
| `burn_card` | `Showing 30 or more (10 + 10 + 10): burn any card in a hand, once` | `10H JS QD / – – –` |
| `v3` | `A V of 8s: each is worth 0` | `8S – 8D / – 8H –` |
| | `Inverted V also counts` | `– 4S – / 4D – 4H` |
| `royal_rows` | `King, Queen and Jack in a row: each red card +2 to opponents, each black card -2 from you` | `QH JS KD / – – –` |
| `v_color` | `A red V: its lowest card, the 5, is added to every opponent` | `8H – 5D / – 9H –` |
| | `A black V: its lowest card, the 5, comes off your score` | `8S – 5C / – 9S –` |

### 9.5 What each active rule adds or removes — the effect rows

The amounts are **server text**, one string per effect in `g.effects[player]`; the client only splits and decorates them. Formats (`scoring.py:447-509`; `POISON_POINTS = 1`, multipliers 6 and 8 — `scoring.py:7-11`):

| Effect string | Split name / amount |
|---|---|
| `Column {1-3} pair: 0 ({-n})` | `Column 2 pair` / `0 (-14)` — no sticker |
| `Ripped 5: 0 ({-n})` | `Ripped 5` / `0 (-10)` |
| `V3: 0 ({-n})` — one line per V of three alike, taking off all three cards' points (not twice for a card already paired in a column) | `V3` / `0 (-24)` |
| `V2 /2` — sent **twice**, as two rows, when both Vs total 10 (`scoring.py:39-51`) | `V2` / `/2` |
| `V10 engine /5` | `V10 engine` / `/5` |
| `Angel 666: opponents ×6`, `Angel 888: opponents ×8` | `Angel 666` / `opponents ×6` |
| `Angel 777: /7`, `Angel 999: /9` | `Angel 777` / `/7` |
| `Hold 'em: -5 ({categories})` — sorted, comma-joined from `flush`, `four kind`, `full house`, `straight` | `Hold 'em` / `-5 (flush, straight)` |
| `Straight row {1-2}: opponent +{v}` / `Straight row {r}: -{v}` | `Straight row 1` / `opponent +5` |
| `Suited row {r}: opponents +{v}` / `Suited row {r}: -{v}` | `Suited row 2` / `-4` |
| `All in red: opponents ×2` / `All in black: /2` | `All in red` / `opponents ×2` |
| `Royal row {r}: opponents +{2 × reds}, -{2 × blacks}` (either part left out when there are none) | `Royal row 1` / `opponents +4, -2` |
| `Red V: opponents +{v}` / `Black V: -{v}` | `Red V` / `opponents +5` |
| `Colorblind: -4` | `Colorblind` / `-4` |
| `Incoming straight row {r}{ (opponent k)}: +{v}` | name up to the colon / `+5` |
| `Incoming suited row {r}{ (opponent k)}: +{v}` | |
| `Incoming All in red{ (opponent k)}: ×2` | |
| `Incoming royal row {r}{ (opponent k)}: +{v}` | |
| `Incoming red V{ (opponent k)}: +{v}` | |
| `Incoming Angel {666 or 888}{ (opponent k)}: ×{6 or 8}` | |
| `Poisoned Card: +1` | `Poisoned Card` / `+1` |
| `King-Queen column {n}: 5 (-5)` / `King-Queen column {n}: 15 (+5)` | `King-Queen column 1` / `5 (-5)` |

(` (opponent k)` appears only with more than one opponent.)

`effectParts(effect)` (`board.js:1542-1548`): if the string contains `": "` at index > 0 → name = before, amount = after; else if it matches `^(.*\S) (\/\d+)$` → name, `/N`; else the whole string and no amount. Name is plain, amount bold.

Sticker per row — `effectStickers` + `groupStickers` (`board.js:1550-1579`): the first matching pattern of `EFFECT_RULE` (`board.js:83-98`) gives the rule: `/Ripped 5/` `ripped_five` · `/V10/` `v10` · `/^V2 /` `roman_fives` · `/Angel \d{3}/` `angel_numbers` · `/Hold/` `holdem` · `/traight row/` `tricky_straights` · `/uited row/` `suited_rows` · `/All in/` `all_in_color` · `/Poisoned/` `poisoned_card` · `/King-Queen/` `king_queen` · `/^V3\b/` `v3` · `/oyal row/` `royal_rows` · `/(Red|Black|red) V\b/` `v_color` · `/Colorblind/` `colorblind`. Variant sub-sticker (index into §9.4's chips): `king_queen` → 0 if the text matches `/: 5 \(/` else 1; `holdem` → one per listed word among `flush`, `straight`, `full house`, `four kind` (indices 0-3); `tricky_straights` → 0 if `/Incoming|opponent/` else 1; `suited_rows` → 0 if `/Incoming|opponents/` else 1; `all_in_color` → 0 if `/red/` else 1; `v_color` → 0 if `/Red|red/` else 1; `angel_numbers` → digit − 6. The sticker drawing itself is C1 (`ruleStickerHtml`).

### 9.6 Editing rules (solo, before the first flip)

`editable = g.legal.set_rules`: true only for a non-spectator at a **solo, non-tournament** table, seat 0, phase `setup`, with none of their cards face up yet (`server.py:1626-1627`).

- Tapping a rule's checkbox (`app.js:5112-5118`) → `move("set_rule", {rule: key, enabled: !on})`. (The server also accepts `set_rules {rules: {key: Bool}}`; the web table never sends it — `server.py:2043-2062`; the only reference in `web/` is `legal.set_rules`.)
- It goes through the same `move()` as everything else (busy lock, version, toast on failure: `Rules can only change before you flip a card.` / `Lobby rules stay fixed during a match.`).
- The response re-renders the sheet in place: the card glides to the other section (§9.2), the header count and `House rules` suffix update (the server recomputes whether the set still equals the House rules, `server.py:2059-2062`).
- As soon as the player flips a card the next state has `set_rules: false`: the checkboxes, the hint and the two section headings go, and only enabled rules remain listed.

### 9.7 Player's sheet — `playerStatsSheet(player)` (`app.js:3760-3784`)

Opens from either score tag (`[data-stats-for]` → the viewer or the opponent shown, `app.js:5093-5094`). Not live-updated. Since 1.5.0 it is that player's **profile** in a sheet of their own seat color (class `profile-sheet`, aria-label `Player profile`), no longer three rows and a `View stats` button.

1. Header: the player's name; `Close`. Once the profile is in, the header's name is emptied (the profile carries its own name).
2. `state.player_ids[player]` is null → the body is the series block below, at once, and nothing is fetched.
3. Otherwise the body reads `Loading…`, then `fetchProfile(id)`: success → the profile (H), with the series block inside it; failure → the series block and the error's message as a hint. What arrives waits for the sheet to finish rising (450 ms), then fades in over 220 ms while the sheet slides up by however much it grew (340 ms, `cubic-bezier(0.22, 1, 0.36, 1)`; `fillSheet`, `app.js:685-707`).

**Series block** — `seriesTally(player, everyone)` (`app.js:3688-3737`); `everyone` = you are spectating, or it is your own sheet.

- Heading: `Game {n}` (open-ended) or `Game {min(n, best_of)} of {best_of}`, where n = games finished + 1 while one is being played.
- Pills, each left out when empty: kind (`Ranked`, or the tournament's name) · style (`Play until you leave` / `Single game` / `Total points` / `Best of`) · length (`No set length` / none / `{n} games` / `{n} games · first to {floor(n/2)+1}`) · and a pill that is a **button**: `House rules`, or `{n} rule` / `{n} rules` + ` in play`, or `Vanilla`, with a small chevron. Tapping it closes this sheet and opens that player's rules sheet (§9.1); pressed, it scales to `0.95` (`style.css:9534-9543`).
- `everyone` → the table's games so far for every player, drawn as a saved match's card in Match history without its winner line (`tableSoFar`, `app.js:3739-3755`; the card: D2 §6).
- Otherwise, and only when the match is not a single game: a tally with a row per finished game `Game {round}` | `{that player's score} pts` (none: `No games finished yet`), a total row `Wins` | `{n} win` / `{n} wins`, and in a points series a second total row `Total` | `{sum} pts`.
- At a puzzle's table the block is different (`app.js:3708-3726`): F.

The older player sheet with `MMR`, `Best PvP win streak`, `Time played` and `Records held` (`playerSheet` → `loadPlayerCard`, `app.js:3789-3841`) still exists, opened at a table from any control carrying `data-stats-player` (`app.js:5370-5375`); its content is D2 §9's.

---

## 10. Table menu (gear), leaving, void offer, emotes

### 10.1 `gameMenuSheet()` (`app.js:2728-2753`)

Opens from the gear (`[data-game-menu]`, aria-label `Table menu`). Sheet color `c-fw`, aria-label `Table menu`.

- Header: `{state.name}` with the line below as a subtitle under it (it was a separate hint line before 1.5.0); `Close`.
- Subtitle (`tableMenuLine`, `app.js:2712-2727`): (`Spectating · ` if spectator) + line + (` · {state.watchers} watching` if any), where line is:

| Table | Line |
|---|---|
| rule puzzle | `Puzzle {count} · One move, lowest margin` |
| Daily Puzzle | `Try {round} · Same deal every try` |
| open-ended | `Game {round} · Play until you leave` |
| one game | `Single game` |
| points series | `Game {min(round, n)} of {n} · Lowest total wins` |
| best of n | `Game {round} · Best of {n} · {games left}` — `1 game left`, `3 games left`, `2–4 games left`; when finished `Match over` (`matchProgress`, `board.js:3632-3649`) |

Player's list, in order:

| Label | Icon (26) | Color | Condition | Action |
|---|---|---|---|---|
| `Rules & scores` | `checklist` | `c-p1` | always | your rules sheet (§9) |
| `How to play` | `list.bullet.clipboard.fill` | `c-p4` | not at a puzzle | rules page (side page: the table stays live) |
| `How puzzles work` / `How to play the daily puzzle` | `puzzlepiece.fill` | `c-p4` | rule puzzle / Daily Puzzle, instead of the row above | that puzzle's help sheet (F) |
| `Copy invite link` | `link` | `c-p3` | `!state.solo` (so also shown at a pass & play table, whose `solo` is false — `server.py:2876-2879`) | §10.2 |
| `Void game & end series early` | `eject.fill` | `c-p4` | `state.rated` only; disabled when `status !== "playing"`, an offer is pending, or `state.void_offered[viewer]` | §10.4 |
| (debug tools) | | | debug servers only (`app.js:2611-2637`) — not ported | |
| `Skip to another puzzle` | `arrow.clockwise` | `c-p1` | rule puzzle | closes the sheet, deals the next one (`tabs.js:1384-1388`; F) |
| `Restart the puzzle` | `arrow.clockwise` | `c-p1` | Daily Puzzle | closes the sheet, `move("retry")` (`tabs.js:1349-1353`; F) |
| `Leave table` | `rectangle.portrait.and.arrow.right` | `c-p2` | always | §10.3 |

Removed in 1.5.2: `Match history` from this menu.

Spectator's list: `Rules & scores` (`c-p1`), `How to play` / the puzzle's help (`c-p4`), `Stop watching` (icon `eye.fill`, `c-p2`, `data-leave`).

Below the list, `settingsBodyHtml({pages: false})` (`app.js:2293-2306`): heading `Preferences`, rows (`prefsHtml`, `app.js:1892-1917`) `Theme` (value = theme name), `High contrast cards`, `Join Ranked on open`, `Auto-accept matches`, `Confirm moves`, `Show tooltips` (stored inverted as `hideTips`), `Show win chances`, `Reduce motion`, `Haptics` (only where haptics exist), `Controller: trigger drag` (`Hold`/`Toggle`; only with a controller connected or on a non-touch device). Switch rows read `On`/`Off`. (No `Emotes` row any more.) Toggling one redraws the rows in place and re-renders the board (`app.js:2270-2280`). Then controller help when a controller is connected, then the note about who made Golf. Settings' behavior and the note's text: Appendix D1/E.

### 10.2 Invite link (`app.js:2729, 5403-5411`)

`{origin}{base}/lobby/{state.id}` → clipboard. Success toast `Invite link copied.`; failure toast `Copy the lobby link from the address bar.`

### 10.3 Leaving — `[data-leave]` (`app.js:5390-5402`; `tournament.js:821-827`)

Checked in this order:

1. Spectator of a tournament match → stop watching, open that tournament's bracket.
2. Spectator → the home screen's Watch tab (`home("watch")`), which stops watching.
3. Player: `if !(await abandonExisting()) return`; if the table epoch changed meanwhile, return; `state = nil`; home.

`abandonExisting({confirmed = false})` (`app.js:3400-3433`):

```
roomId = session.room_id
if roomId:
    leaving       = (state?.id == roomId) ? state : GET /api/lobbies/{roomId}/state
    guestPractice = leaving.practice && !session.account && !leaving.offline
    ratedWarning  = (leaving.rated || leaving.tournament) && leaving.status ∈ {"playing","round_over"}
    if !confirmed && (ratedWarning || guestPractice):
        choice = await leavePrompt(leaving)
        if choice == "signin":   leaveAfterSignIn = roomId; start signing in; return false
        if choice == "signedin": return false          // Google has signed them in: what follows leaves the table
        leaveAfterSignIn = nil
        if choice != "leave":    return false
    POST /api/lobbies/{roomId}/leave
    if same epoch && session.room_id == roomId: session.room_id = nil
if same epoch: close the socket
return true
```

**No prompt at all** — the table is left immediately — for: an unrated friends table, solo vs Golfbot that is not Practice, Practice when signed in, Practice played with no connection (it is kept on the device, J), Quick Play and Rule Draft, any puzzle, the Tutorial, pass & play, and a rated/tournament table whose series is already decided.

`leavePrompt(leaving)` (`app.js:3333-3384`) — a modal dialog; the open sheet is closed first; only one at a time (a second call resolves `stay`).

| | Guest leaving Practice (`practice && !account`) | Everything else that prompts |
|---|---|---|
| Title | `Sign in to keep your streak` | `Leave table?` |
| Body | `Save your streak by signing in, otherwise it will be lost.` | first match of: rated ∧ `playing` → `Leaving loses this game and the series, and costs you {forfeit_mmr_loss} MMR.` · rated ∧ `round_over` → `Leaving loses the series and costs you {forfeit_mmr_loss} MMR. Completed games are kept.` · tournament → `Leaving gives this tournament match to your opponent.` · rated → `This ends the series early. Completed games and their ratings are kept.` · else → `Your game and streak will be saved to your account so you can resume later.` |
| Left (small stacked sticker) | `Leave` — icon `rectangle.portrait.and.arrow.right` (30), color `c-p1` | `Leave` — same icon, `c-p1` if `leaving.practice` else `c-p2` |
| Right (wide) | `Sign in` — `c-p3`, icon `person.crop.circle.fill` (26) → choice `signin` | `Keep playing` — `c-fw` → choice `stay` |
| Top-right ✕ | yes: icon `xmark.circle.fill` (26), aria-label `Keep playing` → `stay` | none |
| Escape / tap outside the card | `stay` | `stay` |

`forfeit_mmr_loss` is in the snapshot of rated tables for seated players (`server.py:1556-1557`). The last two body strings cannot be reached through `abandonExisting` as written (a prompt needs `ratedWarning` or `guestPractice`); they are listed for completeness.

Sign-in branch: the `Sign in` button is Google's own sign-in laid over the sticker (`signInButton`; how it works: H/D2 §5), and the table stays on screen behind the dialog; the old account page is gone. Signed in by Google, the dialog closes by itself (choice `signedin`, `app.js:4099`). When sign-in completes with an account name, `finishPracticeSignIn()` (`app.js:3388-3399`) leaves with `confirmed: true`, goes home, and toasts `Your solo game and streak are saved.` Navigating anywhere, resuming the table, or keeping the dialog's table drops the pending leave (`app.js:3607, 4974-4975`).

Server side of leaving: `server.py:5281-5350` (a rated/tournament leave forfeits; a puzzle's table is simply put away; otherwise the table becomes `closed`; response `{left: true}`). New error: `409` `Your Classic match is starting. Please wait a moment.`

**Being left for you:** a player away for `180` s (`RATED_GRACE`, `server.py:1241`) forfeits a rated or tournament match, and closes a Quick Play table too (`server.py:5426-5440`).

### 10.4 Void offer

Button: `voidOfferButton()` (`app.js:2606-2610`) — label `Void game & end series early`; rated tables only; also in Settings.

Click (`app.js:5062-5071`): disable the button; `POST /api/lobbies/{id}/void-offer` with `{}` (offer) or `POST …/void-reply` with `{accept: Bool}`; close the sheet; `accept(response)` if still at that table; re-enable. Errors toast: `You may offer once during each Ranked game.` · `A tournament match cannot be voided.` · `That offer has expired.` · `Only your opponent can respond.` · `You are not at this table.` (`server.py:5455-5497`).

Server: an offer is `{by: seat, expires_at: unix seconds}` lasting **30 s**; one per player per game; it bumps the version; expiry is swept every second and broadcast (`server.py:696-699, 5417-5418, 5466-5470`).

`renderVoidOffer()` (`app.js:4677-4703`) — runs on every accepted state; a modal dialog (same layout class as the leave dialog), aria-label `Void game offer`; **Escape does not close it**.

- No `state.void_offer` → close it.
- `own = offer.by === state.viewer && !state.spectator`; `seconds = clamp(ceil((expires_at×1000 − now)/1000), 0, 30)` (30 if not finite).
- Content (rebuilt only when `"{id}|{by}|{expires_at}"` changes):
  - `Void game & end series early?`
  - `Waiting for your opponent.` (own) or `{name} wants to void this game and end the series early.`
  - **`NO RATING CHANGE.`** ` This game will not count. Completed rounds are preserved.`
  - `Play is paused. Offer expires in {seconds}s.` — the number is rewritten every `1000` ms.
  - Buttons, only for the *other* seated player (not the offerer, not spectators): `Decline` (small stacked sticker, `c-p2`, icon `xmark.circle.fill` 30) and `Accept` (wide, `c-p3`, icon `eject.fill` 26).
- Reaching 0 does not close the dialog; it closes when a state without the offer arrives.

While an offer is pending the move clock stands still (§16). `movesFrom` → `[]`, `canFlip` → false, `actionAllowed` → false, `tapSlot` returns, `move()` returns false, and the server sends an empty `legal` and refuses actions (`409` `Respond to the pending offer before continuing play.`). Staged moves and carries are dropped by the version change. Accepting closes the table (`status: "closed"`; results per C1).

### 10.5 Emotes — input side (`app.js:187-276, 5137-5165, 5445-5456`)

- The chat button (`[data-emotes]`, aria-label `Quick emotes`) toggles the tray; **any press outside the tray and the button closes it**.
- Tapping an emote: close the tray, then `sendEmote(id)`. **Your own bubble goes up at once**, before the server answers (not for a spectator, nor in a waiting room): shown for `4000` ms from the tap. `POST /api/lobbies/{id}/emote` `{emote: id}`; the answer → `accept(response)` if still at that table, and the same bubble carries on from where it had got to, still ending 4000 ms after the tap; failure → the bubble comes down and the error is toasted. Emote buttons are disabled when the table is `closed`. The emote POST does not change the version (equal-version accept, §5.5). Error for an emote a flag holds back: `403` `Earn the flag “{flag}” to use this emote.` (`server.py:5078-5080`).
- Mute bell: flips `opponentEmotesMuted` (persisted as `golf-mute-emotes`); muting removes every showing emote that is not yours.
- `syncEmotes(next)`: on a new table id or round, forget everything; for each item in `next.emotes` with a known id and a `sequence` above the last seen for that player: (muted and not the viewer's → drop) else show for `clamp(remaining_ms, 0, 4000)` ms, then remove.
- The tray reopens scrolled where it was left if it was closed less than `3000` ms ago, else at its start (`board.js:2282-2308`).
- Which emotes are on the bar: the player's own choice (`emoteBar`, `app.js:127-133`; D1 §3). Ids and words: `emoteNames` (`app.js:73-113`). Bubble rendering: C1 §9.
- The results screen has its own emote drawer, opened by a tab under the results (`app.js:5119-5124`; C1 §10).

---

## 11. Keyboard (hardware-keyboard parity)

All in one `keydown` listener (`app.js:5530-5571`), evaluated in this order:

| Key | Condition | Effect |
|---|---|---|
| `Escape` | a sheet is open | close the sheet (nothing else runs) |
| `Escape`, `Delete`, `Backspace` | table page, a move is staged, no sheet open, focus not in a text field/select | undo the staged move (`cancelStaged`), blur focus |
| `Enter` (no auto-repeat) | table page, staged move `ready`, no sheet open, focus not in a text field/select, and not on Undo, inside a dialog, or inside the emote tray | Confirm (`confirmStaged`), blur focus |
| `Enter` (no auto-repeat) | table page, no sheet open, `g.legal.end_turn`, focus not on a text field/select/button — **except** a focused card slot counts as allowed | End turn (`move("end_turn")`), blur focus |

Also:

- Card slots are focusable buttons; activating a focused slot (Space, or Enter when it does not end the turn) is a tap: `tapSlot(ref, slot)` (`app.js:5025-5031`). Two activations within 400 ms on a flippable card flip it (§3.2 step 2).
- A lock, peek or burn can be used the same way: activating a focused slot that is in `legal.pick` sends it (§3.2 step 5).
- The End Turn button in the desktop action bar carries the tooltip `Enter` (`board.js:2185`).
- Leave dialog: Escape = `stay`. Void dialog: Escape ignored.
- Focus rings show only after a key press without ⌘/⌃/⌥ and hide again on any pointer press (`ui.js:476-490`).
- There are no other bindings: no arrow keys, no letter shortcuts for Flip/Swap/Draw/Discard, nothing to change opponent.

---

## 12. Haptics and sound

**Sound: none.** There is no audio code in `web/` (no `Audio`, `AudioContext` or `.play()`).

`haptic(kind)` (`ui.js:635-650`) does nothing when `prefs.haptics` is off. Web patterns, in ms of vibration (alternating on/off for arrays) — `ui.js:562-573`:

| Kind | Pattern |
|---|---|
| `tap` | `8` |
| `grab` | `12` |
| `snap` | `6` |
| `point` | `12` (a point going into the Rule Puzzle level's bar, F) |
| `drop` | `14` |
| `flip` | `10` |
| `turn` | `[18, 70, 18]` |
| `win` | `[14, 50, 14, 50, 30]` |
| `lose` | `[40]` |
| `tie` | `[16, 90, 16]` |

(On iOS Safari the web app can only produce the system's single switch tick for every kind — `ui.js:556-561, 646-660`; the native app should map kinds to real feedback generators, see the main doc.) Each call also rumbles a connected controller (`padHaptic`, E).

Every table trigger:

| Event | Kind | Source |
|---|---|---|
| A flip or a draw is asked for (double-tap, Flip button, controller) — at the gesture, before the server answers | `flip` | `board.js:3783` |
| A pointer drag starts (card lifts) | `grab` | `board.js:4259` |
| A controller carry starts | `grab` | `board.js:4078` |
| The dragged card comes over a (new) hot target | `snap` | `board.js:4338` |
| The carried card snaps onto a target | `snap` | `board.js:4121` |
| A move is staged and its preview has cards to move | `snap` | `board.js:4017` |
| A drag is dropped on a target with Confirm off, or the go-fish pile is dragged off and released (any Confirm setting) | `drop` | `board.js:4399` |
| A carried card is dropped, Confirm off | `drop` | `board.js:4146` |
| Confirm pressed | `drop` | `board.js:4035` |
| Your turn arrives (also the first turn of a game, the opening flips, a turn already waiting when the table opens) **or** an opponent's flip asks you for a Beggars guess **or** a lock, peek, burn or Socialism swap becomes yours while it was not your decision — once per key `"{id}\|{round}\|{g.turns}\|{phase is setup}\|{guessing}"`, which is forgotten whenever it is not your decision (so if an opponent uses an ability during your turn, you are buzzed again when play comes back to you) | `turn` | `board.js:1764-1779` |
| …and at the same moment, if turn notifications are on and the page is visible, a short notification that buzzes (`[90, 70, 90]`) — Appendix E | – | `board.js:1777`, `app.js:1968-1984` |
| The deal: 12 cards, one tick each | `hapticFlurry(12, 45, 380)`: after 380 ms, twelve 7 ms ticks 45 ms apart | `board.js:1461`, `ui.js:662-675` |
| Results appear (once per `"{id}\|{round}\|{status}"`) | `win` / `lose` / `tie` | `board.js:2608-2612` |
| The `Save choice and don't show again` switch on the Beggars card | `snap` | `app.js:5412-5416` |
| A rule kept in Rule Draft | `snap` | `app.js:5432` |
| An add-on rule switched in a puzzle's rules sheet | `snap` | `app.js:5109` |
| The Tutorial's coach turns a move away | `lose` | `board.js:5139-5145` |
| Any button tap anywhere (`button`, `a.btn`, `summary`) | `tap` | `ui.js:723-732` |

A card is itself a button, so a tap on one gives the plain `tap` tick like any other button (an invisible native switch lies over every card on iOS, `ui.js:702-722`, `style.css:5857-5861`); selecting, deselecting or picking a card plays **nothing beyond that**. No haptic on: sending a `pick` (lock, peek, burn), a forced move, a refused move, a spring-back, changing opponent, Undo (beyond its button tap), a toast.

---

## 13. Edge cases and invariants

1. **A press whose lift was never reported** must not swallow the next one: a new primary press with a different pointer id first cancels the old drag (`board.js:4206-4208`). The swipe tracker does the same (`board.js:4504-4507`).
2. **Second finger** while a card is being dragged: ignored (`board.js:4209`). A non-primary finger during a swipe: ignored (`board.js:4505`).
3. **Secondary mouse button**: ignored for cards and swipes; the context menu is suppressed on cards (`board.js:4209, 4510, 758-760`).
4. **Empty piles** and the card drawn *under* the go-fish pile (`["under", null]`) take no input (`style.css:2672-2674, 2743-2745`, `board.js:4424`). A **burned** place in a hand does take input (§15.6).
5. **Go-fish pile with a card drawn**: pressing the pile means the drawn card on top of it (`board.js:4195-4198`).
6. **A card away from its slot is not hover-tilted**: measuring the pointer against the slot "would spin it right over" (`board.js:4181-4184`).
7. **Re-render during a drag**: `renderBoard` does not touch `board.drag`. `paintSelection` leaves the drag's targets alone, does not re-apply the pin, and never writes a rest pose to a `dragging`/`returning` slot (`board.js:3881, 3889, 3904`). `drag.moves` is **not** recomputed: it is the list from the moment the drag began.
8. **A new snapshot while dragging**: the drop sends the stale move with the *current* `state.version`; the server judges it and any refusal is toasted and the card springs back (`board.js:4402-4406`). If the snapshot changed the dragged card itself, its springs are reset by the card diff (`board.js:1349-1358`; the card under the finger keeps its place above the rest) and the next pointer move re-targets them. (Derived from the code; no comment covers it.)
9. **Anything half-done belongs to the table as it was**: a staged move or a carry whose `version` differs from the new state's, or when the table is no longer `playing`, is dropped before the redraw (`board.js:1058-1062`).
10. **The game ends with a card lifted** (dragged, staged, carried): when the results come up, everything is set back down — `settleLifted` (`board.js:2666-2676`): staged cleared, carry cancelled, a card **still under a finger is let go of** as if the press had been cancelled (so its later lift cannot try a move on a finished table), every `dragging`/`returning` slot → `to({x:0, y:0, lean:0, scale:1, lift:0, rx:0, ry:0})`.
11. **Not your turn / spectator**: a tap is a nudge (`popSlot 0.3`) with no selection; nothing stays outlined; a drag lifts the card and it springs back; side buttons are hidden; double-tap does nothing (`canFlip` false). Spectators get an empty `legal` from every seat (`server.py:1605-1606`), and `myTurn()` is always false for them.
12. **Pass & play** (`state.local`): the device acts for whoever is up (`viewer` = acting seat, `server.py:549-557`). When the turn moves on, the previous player's view is kept (`next.viewer` is overwritten with the seat on show) and an **invisible full-screen cover** (`.pass-wait`, z-index 120) swallows all taps for `750` ms "so nobody plays the next turn early"; then the board turns to the next seat and the hand-over card appears: `Pass to {name}`, body `Flip two of your cards to start.` (setup) or `It's your turn.`, button `I'm {name}` (`app.js:3238-3283`). The same hand-over happens when a Beggars guess, a Fantastic 4, or one of the new abilities belongs to another seat (the acting seat is the deciding player, `server.py:549-557`); the body still reads `It's your turn.` `isYou` is false, so no "you" star.
13. **Selection is cleared** when the phase or the deciding player changes (`app.js:3594`), after every accepted move (`app.js:3865`), when a drag begins, when a move is staged with a card preview, on a recognised double-tap.
14. **Tables of three or more**: only the viewer's and one opponent's cards have slots. Bonus-swap targets on other opponents are reached by selecting a card, changing opponent (selection kept), and tapping the second card. If the *source* of a staged move is no longer on screen, the preview plan is empty: no card moves, `selected` stays on the source, Confirm/Undo still show, and the score preview still runs (`board.js:3982-3987`). Beggars: only the next player in turn order can be the guesser (`game.py:402-404`).
15. **Flips are everyone's at once in `setup`**: an opening flip refused only because another player's flip changed the version is resent automatically (§5.4).
16. **Beggars**: your flipped card waits lifted at 140° while the opponent guesses (not at all when their guess is a saved one: the answer already shows the card turned over), and is laid down if the guess ends without turning it (`board.js:3802-3809, 1305-1310`). Your turn indicator stays on during their guess (`ownTurn`).
17. **A flip while another move is in flight** is kept and sent as soon as that one lands; only the latest waits (§3.3).
18. **Void offer**: play is paused client- and server-side (§10.4).
19. **Table closed / round over**: `status !== "playing"` disables `movesFrom`, `canFlip`, `actionAllowed`, `tapSlot`; cards can still be lifted and spring back until the results cover the table.
20. **Disconnected**: toast `Reconnecting to the table…`, retry every 1.8 s, immediate reconnect on return to the foreground; actions still go over HTTP (§5.7). An opponent's absence shows on their score tag (C1).
21. **Reading another page with the table open**: state keeps updating silently; no table code runs until the player returns (§5.5 step 7). `Resume` re-fetches the state.
22. **Leaving while a request is out**: a response for a table that is no longer the session's is discarded (`app.js:3863`); `tableEpoch` guards every async continuation that would enter or leave a table (`app.js:24, 3401-3431`).
23. **Buttons need a clean tap** (applies to Confirm, Undo, action buttons, tags, gear — not to cards): a click only counts when the press began and ended on the same control and the pointer travelled ≤ `12` px; a press cancelled by the system never clicks (`ui.js:492-554`). A control **redrawn under the finger** (the results redrawn as the other player readies up) still counts as the same one when its replacement does the same thing — same element kind, same `data-*` attributes (`ui.js:500-507`). A native app must likewise not lose a tap to a re-render.
24. **Reduced motion**: springs jump to their targets and kicks do nothing (`motion.js:64, 81-83`); priming does not turn the card; the opponent switch has no slide — a swipe just needs `> 24` px (finger) or `> 60` px (scroll) (§8.2, §8.5); outlines do not breathe.
25. **Tooltips off** (`hideTips`): target labels and the drag note are hidden; outlines, hot state and haptics remain (`style.css:5830-5833`). During a bonus swap, Beggars trade, Socialism swap, peek, lock or burn of yours they are shown all the same (§4.4).
26. **Rules can be read mid-decision**: a rules tag does not cancel a staged move, and the sheet stays open and current through opponents' moves (§6.7, §9.1).
27. **Results delay**: a game that ends while you watch leaves its last move on the table for at least 750 ms before the results appear, and until every flip, flight and burn has finished **plus 350 ms** (`board.js:3438-3458`; durations: C1). Once up, the results stay up.
28. **A locked card** can be flipped by its owner, but not swapped, traded, picked for a burn, or locked again; a lock on the top discard ends when a card is put on it (§15.5).
29. **The move clock runs out** while a move is staged, carried or dragged: the staged move is *not* played; the server's own move is (§16).
30. **A tap in the first 200 ms after launch** is not mistaken for the end of a swipe: the "last swipe ended" time starts at −∞ (it was 0 at 1.4.0), `board.js:4476-4477`.
31. **A spectator while an ability is in use** sees only `{holder}'s turn` (not what they are doing), and never a peeked card: `peeked` is only ever in the peeker's own snapshot (`board.js:2004-2008`, `server.py:1639-1657`).

---

## 15. Abilities: the moves the newer rules hand you (1.7.0)

Nine rules were added in 1.7.0 (`game.py:70-78`, commit `79d1087`). Five hand a player something to **do** (`ABILITY_RULES`, `game.py:109`); four only change scores and add no input:

| Rule | What it adds at the table |
|---|---|
| `socialism` | a swap (§15.2) |
| `capitalism` | one peek (§15.3) |
| `peeking_nines` | two peeks (§15.3) |
| `burn_card` | a burn (§15.4) |
| `interlocking_tens` | a lock (§15.5) |
| `colorblind`, `v3`, `royal_rows`, `v_color` | nothing to do: only effect rows (§9.5), stickers and scores |

### 15.1 How an ability reaches a player

- While one is in use, `g.phase` is its kind — `socialism`, `peek`, `lock` or `burn` — and `g.ability` = `{kind, player, left, target?}` (`left` = picks still to make; `target` = the lowest scorer, Socialism only) (`server.py:1661-1663`).
- **The holder is `g.ability.player` = `g.decision_player`, and need not be the player whose turn it is** (`g.current`): an opponent's bonus swap can complete *your* column of 10s.
- Earned abilities queue up and are used one at a time, the current player's first. One with nothing to act on is skipped (`game.py:684-703`).
- When they come (`game.py:411-424, 629-642, 651-682, 931-944, 1012-1015`):

| Moment | Which | Then play goes back to |
|---|---|---|
| the last opening flip | Socialism, then Capitalism | `choose`, first player |
| a flip (also after a Beggars guess or trade, or a Fantastic 4) | lock, peeks, burn | `revealed` / `drawn_revealed`: the turn goes on |
| a swap, a discard or End Turn | lock, peeks, burn | the turn then finishes (bonus swaps next, if any) |
| a bonus swap | lock, peeks, burn | the remaining bonus swaps, or the turn finishes |

- None is earned at the final reveal. None at a puzzle, except that a rule puzzle about Burn a card may give you your burn after your one move (`game.py:651-664`).
- **An ability must be used.** There is no button, gesture or message for declining it; everything else (flip, draw, discard, end turn, Enter) is off until it is used.
- The change of `phase` / `decision_player` clears the selection (§5.5). The `turn` haptic plays when it makes the decision yours (§12).
- **3+ players:** the table does not turn to the player concerned. Cards of an opponent not on show are in the legal lists but not on screen; the player swipes or taps the cycle button to reach them (§8). Reaching them does not use anything up.

Your prompt, always shown even with tooltips off (§4.4), and what the other seated players see in its place (`board.js:2022-2046`; both prefixed `Final turn · ` on the final turn):

| Phase | Holder's prompt | Other players see |
|---|---|---|
| `socialism` | `Socialism! Swap a card with theirs` | `{name} is swapping a card (Socialism)…` |
| `peek` | `Tap a face-down card to peek` + (` ({left} left)` when more than one is left) | `{name} is peeking at a card…` |
| `lock` | `Tap any card to lock it in place` | `{name} is locking a card…` |
| `burn` | `Tap any card in a hand to burn it` | `{name} is burning a card…` |

A spectator just reads `{holder}'s turn`.

A lock, peek or burn is sent by **one tap** (§3.2 step 5):

```
POST …/action  { "action": "pick", "version": n, "refs": [ [seat, index] ] }      // or [ ["discard", null] ]
200 → snapshot
409 There is nothing to pick right now.      422 Pick one card.  ·  Pick one of the cards that are lit.  ·  Invalid card selection.
```

(`server.py:2101-2107`, `game.py:729-760`.) Nothing moves on screen until the answer comes: no pop, no haptic but the button's own `tap`. A tap on a card outside `legal.pick`, or while a request is out, nudges the card (`popSlot 0.3`). Dragging does nothing: the card lifts with no targets and springs back.

### 15.2 Socialism — phase `socialism`

- Earned once a game, at the end of the opening flips: the one player alone with the highest score showing, if one other player is alone with the lowest. A tie at either end: nobody (`game.py:629-642`).
- `legal.trade` = `[the holder's face-up cards, the lowest scorer's face-up cards]`, less locked ones.
- Played exactly like a Beggars trade: drag one onto the other, either way round, or tap one and then the other. Label `swap`. It goes through **Confirm** like any swap (§6), without a score preview (§6.6).
- Sent: `swap {refs: [a, b]}`. Error: `422` `Pick one of your face-up cards and one of theirs.`
- Result: the two cards trade places face up (the two-cards-traded flight, C1 §4.7).

### 15.3 Peek — phase `peek` (Capitalism: 1; Peeking 9s: 2)

- Capitalism: once a game after the opening flips, to the one player alone with the lowest score showing. Peeking 9s: for each face-up column of two 9s, once per pair of cards (`game.py:640-641, 668-677`).
- `legal.pick` = every face-down card in **any** hand, your own included, that you have not peeked at.
- Each pick is its own request. After the first of two, `g.ability.left` goes to 1 and the phase stays `peek` (unless no card is left to peek at).
- Result, **in your snapshot only**: that card gains `peeked: {rank, suit, label, points…}` while `visible` stays false. It turns over to its face with the ordinary flip, rests at opacity `0.72` with an eye sticker on its top-left corner, and is labelled `{owner} face-down card you peeked at, {card}, row r, column c` (`board.js:792-804, 834-856`). Everyone else still sees a back.
- It stays shown to you for the rest of the game while it is face down in a hand, wherever a swap takes it (the server remembers the card, not the place: `server.py:1638-1656`). It still counts as face down: no points, and its owner can flip it.

### 15.4 Burn — phase `burn` (Burn a card)

- Earned when a player's score showing is `30` or more (`BURN_AT`), **once per player per game** (`game.py:111, 678-682`).
- `legal.pick` = every card in every hand, face up or down, not locked and not already burned, **plus the top discard** unless it is locked (`game.py:726-727`). The prompt mentions only hands.
- Result in a hand: the card burns away where it lay (`1250` ms; C1 §4.11) and leaves a burned place (§15.6). On the discard pile: the card burns and the one under it is on top again, or the pile is empty. Players see it burn if the place is on their screen; `g.last_burn` = `{ref, count}` tells the table about a discard's (`board.js:1064-1069`). With reduced motion the card is simply gone.

### 15.5 Lock — phase `lock` (Interlocking 10s), and what a lock stops

- Earned for each face-up column of two 10s, once per pair of cards (`game.py:668-677`).
- `legal.pick` = every card in every hand, face up or down, not locked and not burned, plus the top discard if it is not locked (`game.py:717-721`).
- Result: a lock sticker (`lock.fill` 30) over the middle of the card, and `, locked` at the end of its label (not for the discard pile). Nothing animates (`board.js:829-835`).
- The lock is on the **place** and lasts the rest of the game; on the top discard, until another card is put on it (`game.py:859-864`).

| A locked card… | |
|---|---|
| can be flipped face up by its owner | yes |
| can be swapped with the discard or the drawn card | no: its index is missing from `legal.swap` |
| top discard: can be taken | no: `legal.swap` is `[]` until you draw |
| can be traded (Beggars, Socialism), burned or locked again | no: not in the lists |
| can be moved by Fantastic 4 | no: plans that move it are not offered |
| can be used in a bonus swap | **no, but the client offers it** |

**Quirk:** `g.table_refs` in `bonus` lists *every* table card, locked cards and burned places included (`server.py:1682`, `game.py:946-952`). The web lights them up as targets, stages the swap and even previews its score; on Confirm the server answers `422` `A locked card, or an empty place, can't be swapped.` (`game.py:997-1001`), toasted, and the cards go back.

### 15.6 A burned place

The snapshot sends `{visible: false, card: null, burned: true}` (`server.py:1652-1657`). In the client its slot has the key `B` (`board.js:797`):

- Looks: a dashed outline, no card, no shadow (C1 §2.10). Label: `{owner} empty place (a card was burned), row r, column c`.
- It is worth nothing and counts as face up: it is **not** in `legal.flip`, and a hand whose other five are face up has gone out. So burning a player's last face-down card takes them out, and everyone else gets their final turn.
- It takes input. On your turn your own can be a swap's destination (from the discard pile or the drawn card), or be tapped or dragged as the source; filling it discards nothing (`game.py:851-853`).

### 15.7 When time runs out, or the holder is Golfbot

On the move clock a random legal choice is made for the holder (§16). Golfbot uses its own abilities as it makes its other moves (A). Pass & play hands the device to the holder first (§13.12), and shows that seat's peeked cards only while that seat is up.

### 15.8 Beggars since 1.7.0: who is asked, and the toasts

- A guess is asked of whoever **alone** shows the highest card; at a tie, of the one who showed that high a card first, if still among them; tied since the opening flips, of nobody (`game.py:354-371, 396-413`). With 3+ players, only of the next player in turn.
- Refusing to guess is gone; a guess can be saved for the game (§1.8).

Toasts, once per guess, not for one made before you arrived, and not to the guesser unless the guess was a saved one (`reportGuess`, `board.js:1272-1303`). `{a rank}` = `an Ace`, `a 2`, … `an 8`, … `a Jack`, `a Queen`, `a King`; `{whose}` = `your card` or `{name}'s card`.

| Case | Toast |
|---|---|
| right | `Beggars: {name} guessed {a rank} for {whose}, and got it right!` |
| wrong | `Beggars: {name} guessed {a rank} for {whose}. It was {a rank}.` |
| their saved guess, right | `Beggars: {name} guessed {a rank} (their saved guess) for {whose}, and got it right!` |
| their saved guess, wrong | `Beggars: {name} guessed {a rank} (their saved guess) for {whose}. It was {a rank}.` |
| your saved guess, right | `Beggars: your saved guess, {rank}, was right for {whose}!` |
| your saved guess, wrong | `Beggars: your saved guess, {rank}, missed {whose}. It was {a rank}.` |

---

## 16. The move clock and input (since 1.5.2, commit `69d5f46`)

Only tables of people each at their own device: not Golfbot's, pass & play, puzzles or the Tutorial (`server.py:594-601`). The server's side is A §A6; the clock as drawn is C1 §5. What matters for input:

- **It gates nothing on the client.** No control is disabled, hidden or sped up as time runs out, at 0 included. Only the server acts.
- State: `move_seconds` (`90`, or null at an untimed table); `clock` = `{seats: [Int], left: seconds, paused: Bool}` or null; `forced` = `{seats, version}` or null (`server.py:1587-1594`).
- The client counts `left` down from the moment that state **arrived**, by its own clock, and redraws every `250` ms. `paused` (a void offer is up): it stands still (`board.js:1720-1754`).
- From `15` s down the name tag of whoever is on the clock reads `{n}s left!`, flashing, in place of the turn label. It is the only warning; there is no haptic and no sound.
- One clock covers a whole turn, every step of it. When a guess, a Fantastic 4 or an ability passes to another player, that player gets a fresh 90 s, and so does the first when play comes back. The opening flips are one clock for everybody with cards to turn. It runs only while someone else is connected and being kept waiting (`server.py:627-658`).
- At 0 the server plays for that player (`server.py:660-694, 1698-1722`):

| Waiting on | Made for them |
|---|---|
| opening flips | their first face-down cards turned up, until two are |
| `choose` | a card drawn and discarded |
| `revealed` | the turn ended |
| `drawn`, `drawn_revealed` | the drawn card discarded |
| `guess` | a random rank |
| `arrange` | the layout kept |
| `socialism`, `peek`, `lock`, `burn` | a random legal choice |
| `bonus` | two of their own cards swapped, both face down if they have two |
| Rule Draft | the picks still to make, at random |

- The forced state arrives like any other: **a staged or carried move is dropped, not played** (§6.7); a card under the finger stays there with its old moves (§13.8); an open modal goes. Toast, to the player it was made for only, once: `Out of time: your move was made for you` (`tellForced`, `board.js:1755-1763`).

---

## 17. Other things that decide whether a touch counts

### 17.1 The Tutorial's one-move steps (G owns the coach)

Some steps take exactly one move (`step.must`). `tutorTakes(action, extra)` is true everywhere else (`board.js:5134-5138`). When it is false, `tutorRefuses` plays haptic `lose`, shakes the coach's bubble sideways (`0 → −0.7rem → 0.6rem → −0.4rem → 0`, 360 ms, ease-out) and the move is dropped (`board.js:5139-5145`). It is asked:

| Where | Refused means |
|---|---|
| `flipMove` | no haptic `flip`, the card does not start to turn (`board.js:3781-3782`) |
| start of a drag | only the lesson's destination is offered as a target (`board.js:4254-4255`) |
| a drop on a target | the card springs back (`board.js:4387-4392`) |
| `stageMove` | nothing staged, selection cleared (`board.js:3972-3976`) |
| `move` (Draw, End Turn, anything else) | `false`, nothing sent (`app.js:3850-3851`) |

While a step wants reading, the coach's layer covers the table and takes every tap; while one wants doing (or waits on Golfbot), touches go through it (`board.js:5265`, `style.css:11329-11348`).

### 17.2 Rule Draft's draft (G owns the mode)

The mode is **not released** at `4b87c8f` (`RELEASED = False`, `rule_draft.py:21`): only a debug server offers it. The client code is complete.

While `state.draft` exists and is not `done`, at `status: "playing"`, `phase: "setup"`, an overlay (`z-index: 60`, black at 60 %) covers the screen and the table under it takes no touch, though `legal.flip` is already filled in; a flip sent anyway gets `409` `Draft your rules first: the cards are turned up once both of you have.` (`board.js:1123-1143`, `server.py:2037-2038`).

Tapping one of the two rules (`app.js:5429-5435`): ignored while `busy` or while the last pick is still flying; else the card flies to its place (480 ms), haptic `snap`, and `move("draft_pick", {rule})` is sent at once — no confirm. Refused (`409` `Pick one of the two rules in front of you.` · `You have drafted all your rules.` · `There is no rule draft right now.`): toast, and the two are put back (`undoDraftPick`, `board.js:1252-1258`). The whole draft is on one clock of `60` s (`rule_draft.py:37`).

**Quirk:** the overlay also covers the gear and the emote button, and has no way out of its own, so a touch player cannot leave or emote until the draft is over.

### 17.3 Puzzles (F owns them)

- A Puzzle Rush that has not started: the piles and your hand take no touch, the prompt and the action bar are hidden (`.board.race-waiting`, `style.css:11796-11804`).
- A rule puzzle is one move: everything in this appendix applies to it, with no score preview.
- The first-puzzle tooltip by the gear, `New to puzzles? Tap here to read how to play`, opens that puzzle's help sheet when tapped (`board.js:4728-4777`).

### 17.4 The results' main button — `resultsMove(button, action)` (`app.js:3889-3914`)

Since 1.7.0 (commit `9a4c3aa`) `Play Again`, `Rematch`, `Ready`, `Next game`, `Accept rematch` answer the tap at once: the button is disabled but keeps its full color, pressed in at scale `0.96` with no shadow, and breathes (scale `0.97`, opacity `0.8`, `0.7s ease-in-out`, alternating, after `0.15s`; `style.css:4721-4734`).

If a move is still in flight it waits for it, up to `8000` ms looking every `40` ms, instead of losing the tap; then `move(action)`. Accepted: the results redraw or leave. Refused: toast, and the button is as it was.

A tap anywhere on the results that misses the panel, the graph, the emote drawer and every button puts the results aside to show the board; the `Results` button brings them back (`app.js:5005-5016`; C1 §10).

---

## 18. Changes since 1.4.0 (`2b39bc0` → `4b87c8f`)

**Added**

- Phases `socialism`, `peek`, `lock`, `burn`; `legal.pick`; `g.ability` — §1.2, §15 (`79d1087`, 1.7.0)
- One-tap `pick {refs:[ref]}`: lock, peek, burn; never staged — §3.2, §5.1, §15 (`79d1087`)
- Socialism's swap: drag or tap-tap, label `swap`, with Confirm — §1.3, §15.2 (`79d1087`)
- Locked cards and a locked discard leave `legal.swap`; burned places take swaps — §1.2, §1.5, §15.5, §15.6 (`79d1087`)
- Cards you have peeked at stay shown to you — §15.3 (`79d1087`)
- Labels and prompts always shown during a bonus move of yours, tooltips off or not — §4.4 (`79d1087`)
- Beggars: `Save choice and don't show again`, sent as `save`; saved-guess toasts — §1.8, §15.8 (`af9c190`, 1.7.0)
- Beggars: at a tie the guess goes to whoever showed the high card first — §15.8 (`game.py:354-371`)
- The 90 s move clock, the move it makes for you and its toast — §16 (`69d5f46`, 1.5.2)
- Tutorial steps that take one move and refuse others — §17.1 (`5d2d1a9`, 1.6.0)
- Rule Draft's picks, `draft_pick` — §17.2 (`af9c190`, reworked `1fb799c`)
- `J-J: bonus swap` and `Q-Q: bonus swap` as rules of their own in the rules sheet at a Rule Draft table — §9.3 (`af9c190`)
- Nine new rule cards with icons, examples and effect rows; V-Color's chips; the two-Vs example — §9.3–§9.5 (`79d1087`; V2 stacking `e31fdb5`)
- `Puzzle rules` in the rules sheet at a rule puzzle — §9.3 (`1fb799c`, 1.7.0)
- Friend mark before a friend's name in the rules sheet — §9.3 (`7d97e0a`, 1.5.0)
- The rules chip on a player's sheet opens their rules — §9.1, §9.7 (`7d97e0a`)
- The series block with style, length and rules pills; your own sheet, and any sheet while watching, shows the whole table's games — §9.7 (`7d97e0a`, `b7344fa`)
- Table menu: puzzle help, `Skip to another puzzle`, `Restart the puzzle`, `Auto-accept matches`, `Reduce motion` — §10.1 (`5d84b16`, `a793eea`, `5583d5d`, `7d97e0a`)
- The `Reduce motion` preference counts as reduced motion for every gesture — §0 (`7d97e0a`)
- Results button that answers at once and waits for a move in flight — §17.4 (`9a4c3aa`)
- Haptics: `snap` on the save switch, a draft pick and a puzzle add-on; `lose` on a Tutorial refusal; `point` — §12
- A tap in the first 200 ms after launch is no longer swallowed as the end of a swipe — §13.30
- The emote tray reopens where it was scrolled, within 3 s — §10.5 (`96f7b69`)
- A lost session is reopened and the action resent — §5.4 (`1d5ec47`, 1.5.2)
- Tables played with no connection — §5.1, §5.7 (`a7847e2`, 1.6.0)
- A pop-up holds the page under it still — §9.1 (`57e7948`, 1.5.0)

**Changed**

- Beggars: a guess must be made — §1.8 (`af9c190`)
- `4 of a Kind` is now `Fantastic 4` — §1.8, §9.3 (`96f7b69`, 1.5.0); `The ripped 5` is now `Ripped 5` — §9.3 (`8c55dae`)
- The drag note and the hot target's label are in your own seat color, not yellow — §2.5, §4.3 (`79d1087`)
- House rules: Hold 'em and Tricky straights left — §9.3 (`match_settings.py:4`)
- Score previews are off at every puzzle, and still always on against Golfbot — §6.6
- `next_round` and `rematch` are no longer refused for a stale version — §5.4 (`9a4c3aa`)
- No-connection toasts are the game's own words — §5.4 (`a7847e2`)
- Results wait for flips, flights and burns to finish, plus 350 ms — §13.27 (`597cd61`, 1.7.0)
- A card under a finger is let go of when the results come — §13.10 (`9a4c3aa`)
- A tap survives its button being redrawn under the finger — §13.23 (`9a4c3aa`)
- Your own emote shows at once — §10.5 (`31e4301`, 1.6.0)
- A player's sheet is their profile — §9.7 (`7d97e0a`)
- The rule card's eye has the word `View` and pulses — §9.4 (`69d5f46`)
- The table menu's line is the header's subtitle, with new wording — §10.1 (`5d84b16`)
- `How to play` moved up under `Rules & scores`; the menu ends with the note about who made Golf — §10.1
- Watching: `Stop watching` goes to the home screen's Watch tab — §10.3 (`7d97e0a`)
- Leaving Practice as a guest signs in from the dialog itself; a Practice game with no connection leaves without asking — §10.3 (`7d97e0a`, `a7847e2`)
- A Quick Play table closes when a player is away 180 s — §10.3 (`037b0b2`, 1.5.3)
- Example cards are always drawn in the ordinary face — §9.4

**Removed**

- Passing on a Beggars guess (the ✕; `rank: null`) — §1.8 (`af9c190`)
- `Match history` (`69d5f46`) and `Emotes` from the table menu — §10.1
- `View stats` on a player's sheet — §9.7 (`7d97e0a`)

---

## 14. Open items

*(Last in the file by rule; the number is the one it has always had.)*

Nothing is left `UNVERIFIED`.

**Quirks** (what the web does; decide whether to copy)

- **Quirk:** nothing on a touch screen marks which cards a lock, peek or burn can be used on (§4.4).
- **Quirk:** a quick second tap after peeking at your own card flips it (§3.2).
- **Quirk:** locked cards and burned places are offered as bonus-swap targets, can be staged and even previewed, and are refused on Confirm (§15.5).
- **Quirk:** Socialism's staged swap asks for a score preview the server never gives (§6.6).
- **Quirk:** the burn prompt says `Tap any card in a hand to burn it`, but the top discard can be burned too (§15.4).
- **Quirk:** peeking plays a full face-up turn of the card; flipping that card later plays nothing (§3.3, §15.3).
- **Quirk:** a staged move is thrown away, not played, when the move clock runs out (§16).
- **Quirk:** `board.guessSave` survives leaving the table: a switch left on without guessing is still on at the next game's first guess (§1.8).
- **Quirk:** the table menu's gear lies under Rule Draft's overlay, so a touch player cannot leave while drafting (§17.2).
- **Quirk:** the rules sheet always says `rules`, so `1 rules in play` (§9.3).

**Dead**

- **Dead:** the classes `previewing` and `new-score` (§6.6) have no styles.
- **Dead:** the last two bodies of the leave dialog cannot be reached (§10.3); `reportGuess`'s `passed on guessing` toast (§15.8) and the `beggars:passed` statistic cannot happen any more, since a guess must be made; `set_rules` is accepted by the server and never sent by the table (§9.6).

**For the owner / main doc**

- The exact mapping of haptic kinds to iOS feedback generators is a design decision for the main doc (§12).
- Should pickable cards be outlined in the native app (§4.4)? The web's code comments call them "lit".
- Debug tools in the table menu (`app.js:2611-2698`) are debug-server-only and intentionally not specified.
- Rule descriptions (the paragraph on each rule card) come from `RULES.md` through `GET /api/rules` — Appendix A must carry them (§9.3).
