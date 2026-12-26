# Web Parity Amendments Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** after this plan, building P2 to P8 as written closes every row of the gap ledger, every kept difference is in `PARITY.md`, and no handoff document misstates where the port stands.

**Architecture:** documentation only. Each unplanned gap becomes one bullet in an "Amendments" block at the end of the plan task that owns the code, or a new lettered task where no task fits. Each bullet carries its ledger ID, so one command proves that every gap has a home. No Swift changes.

**Tech Stack:** Markdown, `git`, `grep`.

**Spec:** [`2026-12-25-web-parity-gaps-design.md`](../specs/2026-12-25-web-parity-gaps-design.md). Sections 7 (gaps with no plan), 8 (decisions) and 10 (stale documents) are what this plan carries out. Row IDs below (`TP-6`, `DS-3`) are that document's.

## Global Constraints

- Work on branch `docs/web-parity-gaps`. Do not push, and do not merge into `alex-qwen`, unless Spencer says so.
- Before editing a plan file, run `git fetch origin` and `git log --oneline origin/alex-qwen -15`. If commits since `62a8b40` have begun that plan's tasks, stop and tell Spencer: the edit must be agreed with whoever is building.
- Never renumber an existing task. Other plans cite tasks by number (`P2 Task 14`). A new task takes a letter: `Task 13a` sits between Tasks 13 and 14.
- Never delete or reword an existing step. Amendments are added. The one exception is Task 9 below, which is gated.
- An amendment bullet has this form, exactly: `- **<ID>** (<web spec>): <what must be true>. Test: <test name or picture>.` The test clause is left out only where the bullet says "no test".
- Amendment blocks go at the end of the target task, after its last step and before the next `### Task` heading, under the line `**Amendments** ([gap ledger](../specs/2026-12-25-web-parity-gaps-design.md)):`. One block per task; later tasks of this plan add to a block that exists.
- Copy quoted in `code style` is the web's and is copied character for character.
- Order of authority is unchanged: the web source at GolfBot `5b0f48f`, then the appendices, then the plans.
- No keys, tokens, email addresses or personal details in any commit.
- Commit messages start `docs:` and end with the attribution line the session provides.

## Review Focus

1. **A gap ID that ends up in no file.** Section 7 names 60 rows. Task 10's command lists any that neither a plan nor `PARITY.md` mentions. It must print nothing.
2. **An amendment placed in a task that is already built.** P1 is built; nothing is added to it. Task 2 puts the P1 defects in a new P2 task instead.
3. **A kept difference recorded as agreed.** Spencer has approved the ledger, not each recommendation in its section 8. Every row Task 1 adds to `PARITY.md` is marked **Proposed**.
4. **A reversal slipped in as an amendment.** The three places where the ledger recommends undoing a plan's choice (8.1 items 1, 3, 9) change existing steps. They are only in Task 9, which waits for Spencer.
5. **A cross-reference broken by an edit.** Task 10 checks that every `P<n> Task <m>` cited in this plan still exists as a heading.

---

### Task 1: Record the kept differences in `PARITY.md`

**Files:**
- Modify: `PARITY.md` (section 2, the "Intentional differences" table, after its last row)

- [ ] **Step 1: Check what is already there**

Run: `grep -n "Try again\|Offline play\|scroll\|share\|Sure?" PARITY.md`
Expected: no row for any of the differences below. If one exists, amend that row in place and skip its line here.

- [ ] **Step 2: Add one row per difference, each marked Proposed**

Append these rows to the table. The third cell of each begins `**Proposed** (ledger 8.1 item N):` or `**Proposed** (ledger 8.2):`.

| Web behavior | iOS behavior | Why (after the Proposed tag) |
|---|---|---|
| A bonus swap offers locked cards and burned places; the server refuses with `A locked card, or an empty place, can't be swapped.` (C2 §1.3, §15.5) | They are not offered (TP-9) | item 2: the web's offer is a dead end for the player |
| A failed launch says `Refresh to reconnect to your server.` (D2 §12.4) | A `Try again` button (SH-18) | item 4: "refresh" means nothing in an app |
| Settings' note says "website" (D1 §9) | "app" | item 5 |
| After a failure, Play's Match History box stays on `Loading…`; Notifications History and Patch notes show an error with no retry (D1, D2 §10.1, E §6.9) | Each shows the error with `Try again` (HM-27, ST-16, RC-15) | item 6: every wait has a way out (master plan) |
| The waiting room offers `Copy` only (D2 §3.4) | `Copy` and the system share sheet (LB-5) | item 7 |
| The host's Back closes a tournament unasked (D2 §13.4) | `Sure?` once anyone else has joined (TN-3) | item 8 |
| `Setting up the table on this device…` always shows (J §2) | Shown only when the deal takes 1 s or more (OF-2) | item 10 |
| Starting a puzzle can delete the saved offline game (J §11) | The save is kept (OF-6) | item 11: the web's is a fault |
| In a race the table menu's `Skip to another puzzle` does nothing (F §23) | The row is left out in a race (PZ-1) | item 12 |
| A styled pill scrollbar in `--scroll-thumb` (B §5.13) | The system's scroll indicators, shown (DS-7) | item 14 |
| A phone on its side gets the wide table (B §13) | iPhone is portrait only (DS-18) | item 15: owner default O5 |
| Settings has an `Offline play` row (J §1, added at `5b0f48f`) | No row: the engine ships in the app (OF-8) | item 16: ROADMAP §7 item 2 |
| A refused play leaves the selection cleared (C2 §3.2, §5.2) | The selection is restored (TP-4) | item 17: the player loses nothing by it |
| Nothing is said when a table has gone (DESIGN §9.3) | Toast `This table is no longer open.` (HM-9, TP-14) | 8.2: the master plan's "nothing fails silently" outranks going home with no word |
| Names and scores always come from the server | Fallbacks `Player N`, `Player` and `–` when a name or score is missing (TR-23) | 8.2: a guard against bad data |
| Without a game the table draws nothing (C1 §12.3) | A `Waiting for players…` panel until P4 Task 3's waiting room replaces it (TR-21) | 8.2 |
| An unreadable update is not handled | An overlay `This table needs a newer version of Golf.` with `Leave table`, until P8 Task 13's Update page replaces it (RS-15) | 8.2 |

- [ ] **Step 3: Record what will not be built**

Below the table, add a paragraph headed `### Not ported, on purpose (gap ledger 7.3)` listing, one line each with its reason from ledger 7.3: tinted debug card designs (TR-55); the words of the four lessons the web does not teach (TU-7); the unread fields `RatingChange.rd`, `Emote.expires_at`, `Emote.slot`, `Avatar.shared` (SV-9); optional server parts S7 to S9 and S1 unless the Google SDK needs it (SV-12); `GET /api/practice`, which no screen reads (SV-3).

- [ ] **Step 4: Verify**

Run: `for id in TP-9 SH-18 HM-27 LB-5 TN-3 OF-2 OF-6 PZ-1 DS-7 DS-18 OF-8 TP-4 HM-9 TR-23 TR-21 RS-15 TR-55 TU-7 SV-9 SV-12 SV-3; do grep -q "$id" PARITY.md || echo "missing $id"; done`
Expected: no output.

- [ ] **Step 5: Commit**

```bash
git add PARITY.md && git commit -m "docs: record proposed differences from the gap ledger in PARITY.md"
```

---

### Task 2: P2, the table

**Files:**
- Modify: `docs/superpowers/plans/2026-12-24-p2-table.md`

- [ ] **Step 1: Add `### Task 13a: Tap and retry rules, as the web's`** between Task 13 and Task 14, in P2's own task format.

Files it names: Modify `GolfKit/Sources/GolfAPI/Stores/TableStore.swift`, `GolfKit/Sources/GolfAPI/MoveSender.swift`, `GolfKit/Sources/GolfCore/Logic/MoveDeriver.swift`; Test `GolfKit/Tests/GolfAPITests/TableStoreTests.swift`, `MoveSenderTests.swift`. Its opening line: "P1 built these four rules differently from the web. Task 14 builds on this code, so they are put right first." Its failing tests, by name, with the assertion as a comment:

```swift
@Test func aQuickSecondTapAfterPeekingAtMyOwnCardFlipsIt()   // TP-5, C2 §3.2: the pick does not forget the tap
@Test func aDrawFromTheDrawButtonIsNotResentAfterA409()      // TP-6, C2 §5.4: one request, then the refusal
@Test func aFlipSentAsADrawIsResentUpToThreeTimes()          // TP-6: unchanged
@Test func nothingIsResentOnceThePlayerHasLeftTheTable()     // TP-7, C2 §5.2
@Test func thePinnedCardIsSelectedAgainAfterAResume()        // TP-8, C2 §3.4: phase revealed, fresh store
@Test func thePinnedCardIsSelectedAgainAfterAnAbility()      // TP-8: phase drawn_revealed
```

Its implementation step states the one interface change: `Move.survivesTableChange` becomes a property of how the move was asked for, so `MoveDeriver.versioned(_:)` takes `origin: MoveOrigin` where `enum MoveOrigin { case flipGesture, button, drag }` and only `.flipGesture` is resent.

- [ ] **Step 2: Add amendment blocks to existing tasks**

| P2 task | Bullets to add |
|---|---|
| Task 9 | `- **TR-15** (C1 §1.10): the gear's centre is 3.25rem below the top of the player's column, with no clamp. Test: \`theGearSitsThreeAndAQuarterRemBelowTheColumnTop\`.` |
| Task 10 | `- **TR-12** (C1 §2.7, C2 §4.3): a move label is drawn on the slot, outside the card's rotation, so it reads level on the piles. Test: picture \`table-labels-on-piles\`.` and `- **TR-22** (C1 §2): the card back has no fill behind it, and dash patterns are the web's. Test: the Task 10 card pictures.` |
| Task 11 | `- **TR-51** (C1 §8.1): with \`Show tooltips\` off, the viewer's prompt is \`Final turn\` or nothing; during a bonus swap, trade, Socialism, peek, lock or burn it shows whatever the setting. Test: \`withTooltipsOffOnlyFinalTurnAndAbilitiesAreSaid\`.`; `- **TP-10** (C2 §12, §13.23): action, rank and switch buttons use \`StickerPress\`, so each ticks \`tap\` and needs a clean tap of at most 12 px. Test: \`anActionButtonDraggedThirteenPixelsDoesNothing\`.`; `- **TR-5** (C1 §1.4, §1.12): a name on two lines grows its tag by 2.24rem, and no text on the table is shrunk to fit. Test: picture \`table-long-name\`.`; `- **TR-18** (C1 §8.2): a prompt on the opponent's side takes the shown opponent's colour when the decision is the viewer's. Test: \`aPromptOnTheirSideWearsTheirColour\`.`; `- **TR-36** (C1 §1.4): both of the viewer's tags pulse on their turn, 0.9 s, to 93 % \`--c\`. No test beyond Task 12's motion pictures.` |
| Task 15 | `- **TP-36** (C2 §13.10): when results come up, a staged, carried or pressed card is set down first. Test: \`resultsSetDownWhateverIsInTheFinger\`.` |
| Task 19 | `- **TP-16** (C2 §2.2): with a card drawn, the pile's VoiceOver element is named for the drawn card and offers its moves, not the pile's. Test: \`theDrawnCardIsReadAsItself\`.` |

- [ ] **Step 3: Verify**

Run: `for id in TP-5 TP-6 TP-7 TP-8 TR-15 TR-12 TR-22 TR-51 TP-10 TR-5 TR-18 TR-36 TP-36 TP-16; do grep -q "$id" docs/superpowers/plans/2026-12-24-p2-table.md || echo "missing $id"; done; grep -c '^### Task' docs/superpowers/plans/2026-12-24-p2-table.md`
Expected: no "missing" line, then `22`.

- [ ] **Step 4: Commit**

```bash
git add docs/superpowers/plans/2026-12-24-p2-table.md && git commit -m "docs: amend P2 with the gap ledger's table rows"
```

---

### Task 3: P3, home, shared components and solo

**Files:**
- Modify: `docs/superpowers/plans/2026-12-24-p3-home-and-solo.md`

- [ ] **Step 1: Add `### Task 6a: The guess and arrange dialogs, on the shared modal`** between Task 6 and Task 7.

Files it names: Modify `GolfKit/Sources/GolfTable/ChoiceDialog.swift`; Test `GolfKit/Tests/GolfTableTests/ChoiceDialogTests.swift` and pictures `dialog-beggars`, `dialog-fantastic4`. Consumes Task 6's `ModalHost`, `ModalPresenter` and `SettingRow`. Requirements it states (RS-11, RS-12; C1 §10.8, C2 §1.8): the dialogs are drawn by `ModalHost` (3 px blur, 0.2 s fade, a 0.4 s pop, a hard 0.4rem shadow) and labelled `Beggars rank guess` and `Arrange four of a kind`; rank stickers are 3.8rem with a 5.6rem minimum height and idle drift; Fantastic 4's choices are 4.8rem high, radius 1.6rem, 2rem type, and `Keep layout` is a small button; the save switch is a `SettingRow` in `c-p4` at 1.5rem with the `snap` haptic and the switch trait. The saved choice moves out of the view: `TableStore` gains `public var guessSave: Bool`, which outlives the dialog and is carried to the next table by `AppModel`. Failing tests by name:

```swift
@Test func theSaveChoiceIsStillOnAtTheNextGuess()        // set true, dismiss, present again: true
@Test func theSaveChoiceIsStillOnAtTheNextTable()        // new TableStore from AppModel: true
@Test func theSaveSwitchIsAnnouncedAsASwitch()
```

- [ ] **Step 2: Add amendment blocks to existing tasks**

| P3 task | Bullets to add |
|---|---|
| Task 2 | `- **SH-11**, **TR-50** (B §6.8, C1 §1.13): on Pool, \`Caustics\` is mounted in \`RootView\` above every page, the table included, and below sheets. Test: picture \`home-pool\` and \`table-pool\`.` |
| Task 4 | `- **SH-12** (D1 §17): the status bar's style follows the theme: light content on Poker, Night Golf and Focus. Test: \`theStatusBarIsLightOnDarkThemes\`.` and `- **SH-13** (DESIGN §8.5): a swipe from the left edge is Back on every page except home and a table. Test: \`anEdgeSwipeGoesBackExceptAtHomeAndATable\`.` |
| Task 5 | `- **DS-13** (B §3.1): \`…\` is drawn in SF Rounded Bold in every Seurat text, not only inside \`StickerText\`; \`Note\` and \`Loading\` do this for their callers. Test: \`anEllipsisInPlainSeuratTextIsRounded\`.`; `- **DS-14** (B §5.12): the launch line is 1.6rem in \`--on-bg2\` and fades in over 0.25 s. Test: picture \`launch-slow\`.`; `- **DS-15** (B §5.17): the toast's close mark uses \`StickerPress\`. Test: \`theToastCloseMarkTicks\`.`; `- **DS-17** (B §1.4): record reference pictures of a page, a sheet and a toast on a device shape with a home bar, beside the web's at 402 × 874; if \`PageScaffold\`, \`SheetHost\` or \`ToastHost\` counts an inset twice, or \`SheetHost\` takes 86 % of the safe-area height instead of the screen's, correct it. Test: pictures \`page-insets\`, \`sheet-insets\`, \`toast-insets\`.`; `- **DS-2** (B §5.2): \`PageScaffold\` takes an optional \`extra\` view under the title. No test beyond the gallery.`; `- **DS-10**, **HM-18** (B §7.1, I §2.5): list rows and cards enter with the web's \`row-in\` and \`card-pop\` staggers, through one modifier \`.rowEntrance(index:)\` that Match History, Friends, Aces, record cards, flag cards, open tables and history use. Test: \`rowsEnterInOrderAndAtOnceWithReducedMotion\`.`; `- **HM-20**, **PL-12** (B §7.6): while \`ProcessInfo.isLowPowerModeEnabled\`, \`.rowEntrance\` does nothing, as idle drift already does; move the ledger's row for this rule from Proposed once Spencer agrees. Test: \`rowsArriveWithThePageInLowPowerMode\`.` |
| Task 6 | `- **DS-3** (B §5.15): \`AnySheetRoute\` carries \`palette: Palette\`, \`subtitle: String?\` and \`showsClose: Bool\`, and \`SheetHost\` draws them; section headings are a \`SheetHeading\` view. Task 19 and P5 Tasks 9 and 11 use these. Test: \`aSheetWearsItsOwnPaletteAndCanHaveNoClose\`, picture \`sheet-purple-no-close\`.`; `- **DS-4** (B §5.15): one \`Scrim\` view blurs what is behind it by 3 px (nothing under Reduce Transparency) and is used by \`SheetHost\`, \`ModalHost\`, the results and the newer-version overlay. Test: picture \`sheet-blur\`.`; `- **DS-1** (B §5.3): \`StickerButton\` gains the states \`pending\` (breathing), \`dimmed\`, \`unavailable\` (0.5) and \`armed\`; a disabled close button is opacity 0.6 only. Test: \`aDisabledCloseButtonIsSixtyPercent\`, the gallery's button row.`; `- **DS-16** (B §11): sheet notes balance their lines. No test.`; `- **SH-17** (D1 §4.1): \`Field(limit:)\` counts grapheme clusters, and every name field passes 12. Test: \`aNameStopsAtTwelveGraphemes\` with a family emoji.` |
| Task 8 | `- **HM-13** (I §2.1): while swiping, the incoming page arrives at its top, the top bar glides 520 ms, and scroll is restored on a drag back. Test: \`anIncomingPageStartsAtItsTop\`.` and `- **HM-24** (I §4.1): above 560 px the bar is 2.8rem wider on each side than the strip. Test: \`theBarWidensAboveFiveSixty\`.` |
| Task 9 | `- **HM-17** (I §2.3): tapping the tab already in front scrolls Watch to its top and refetches, and switches You between Profile and Your Deck. Test: \`tappingTheFrontTabActsOnIt\`.`; `- **HM-19** (I §2.6): nothing redraws while the pager or bar is moving, and idle drift pauses. Test: \`aPollDuringASwipeIsDrawnAfterIt\`.`; `- **SV-4** (A §7): presence sends the app's real visibility. Test: \`presenceSaysHiddenInTheBackground\`.` |
| Task 11 | `- **HM-30** (I §5.3): the page is blurred 0.8rem behind Start a Game and the bar. Test: picture \`start-a-game-open\`.`; `- **HM-32** (I §5.4): on a short screen the open list scrolls between the safe-area top and the button. Test: picture at 375 × 667.`; `- **HM-5** (D1 §12): Play Solo shows no loading state; home stays as it is until the table arrives. Test: \`playSoloDimsNothing\`.` |
| Task 14 | `- **HM-6** (D1 §12): Play Solo's body is exactly \`{practice: true, best_of: null, username, avatar, house_rules: true}\`. Test: \`practiceSendsFiveKeys\`.` and `- **MS-8** (D1 §18.8): the draft's fields last for the launch, and Pass & Play starts from the rules last chosen. Test: \`passAndPlayInheritsTheLastRules\`.` |
| Task 18 | `- **RS-2**, **RS-3** (C1 §10.4): \`You Lose\` is filled \`theme.sad\`; the small line sits in a 0.225rem rounded \`--black\` outline, 0.9rem lower under a loss. Test: picture \`results-lose\`.` |
| Task 19 | `- **RS-23**, **RS-24**, **RS-25** (C2 §9.1–9.5): the rules sheet remembers its scroll per table and player and each example's open state per player and rule; it has the \`Match\` tally, \`Turn order · {n} decks\` and the footer. Test: \`theRulesSheetKeepsItsPlaceThroughAnUpdate\`, \`theRulesSheetHasItsThreeClosingBlocks\`.` |
| Task 22 | `- **RC-8** (D2 §12.4): the boards are fetched once at launch, after flags, so a record that changed hands while away is told. Test: \`launchAsksForTheBoards\`.` |

- [ ] **Step 3: Verify**

Run: `for id in RS-11 RS-12 SH-11 TR-50 SH-12 SH-13 DS-13 DS-14 DS-15 DS-17 DS-2 DS-10 HM-18 HM-20 PL-12 DS-3 DS-4 DS-1 DS-16 SH-17 HM-13 HM-24 HM-17 HM-19 SV-4 HM-30 HM-32 HM-5 HM-6 MS-8 RS-2 RS-23 RC-8; do grep -q "$id" docs/superpowers/plans/2026-12-24-p3-home-and-solo.md || echo "missing $id"; done; grep -c '^### Task' docs/superpowers/plans/2026-12-24-p3-home-and-solo.md`
Expected: no "missing" line, then `24`.

- [ ] **Step 4: Commit**

```bash
git add docs/superpowers/plans/2026-12-24-p3-home-and-solo.md && git commit -m "docs: amend P3 with the gap ledger's home and component rows"
```

---

### Task 4: P4, other people

**Files:**
- Modify: `docs/superpowers/plans/2026-12-24-p4-other-people.md`

- [ ] **Step 1: Add amendment blocks**

| P4 task | Bullets to add |
|---|---|
| Task 2 | `- **SV-14** (D2 §3.3): a join that began from a \`lobby/{id}\` link sends \`via: "link"\`. Test: \`aJoinFromALinkSaysSo\`.` |
| Task 5 | `- **SV-8** (A §7): a countdown from \`expires_at\` is measured against the server's clock: the difference between the response's \`Date\` header and the device's clock is kept and applied. Test: \`aCountdownAllowsForADeviceClockTwoMinutesFast\`.` |
| Task 7 | `- **SO-2** (H §2.3): an offline friend's avatar is greyed as B §11 item 27 gives. Test: picture \`friends-offline\`.` and `- **RC-16** (H §1.3): a missing avatar draws as the tree. Test: \`aNilAvatarIsTheTree\`.` |

- [ ] **Step 2: Verify**

Run: `for id in SV-14 SV-8 SO-2 RC-16; do grep -q "$id" docs/superpowers/plans/2026-12-24-p4-other-people.md || echo "missing $id"; done`
Expected: no output.

- [ ] **Step 3: Commit**

```bash
git add docs/superpowers/plans/2026-12-24-p4-other-people.md && git commit -m "docs: amend P4 with the gap ledger's rows"
```

---

### Task 5: P5, records and identity

**Files:**
- Modify: `docs/superpowers/plans/2026-12-24-p5-records-and-identity.md`

- [ ] **Step 1: Add amendment blocks**

| P5 task | Bullets to add |
|---|---|
| Task 3 | `- **LT-8** (ROADMAP §3, M6): a Fog of War or Rule Bonanza match is labelled with the mode's name on its card and in the match sheet. Take the strings from \`web/app.js\` at \`5b0f48f\`; do not write them. Test: \`aFogMatchIsNamed\`, over a captured history answer.` |
| Task 15 | `- **AC-8** (H §7.2, §18.10): after a sign-in succeeds, \`POST /api/clock\` is sent again. Test: \`signingInTellsTheTimeZoneAgain\`.` |
| Task 16 | `- **HM-17** (H §6): tapping You on the bar while on You switches between \`Profile\` and \`Your Deck\`. Test: \`tappingYouAgainSwitchesItsView\`.` |

- [ ] **Step 2: Verify**

Run: `for id in LT-8 AC-8 HM-17; do grep -q "$id" docs/superpowers/plans/2026-12-24-p5-records-and-identity.md || echo "missing $id"; done`
Expected: no output.

- [ ] **Step 3: Commit**

```bash
git add docs/superpowers/plans/2026-12-24-p5-records-and-identity.md && git commit -m "docs: amend P5 with the gap ledger's rows"
```

---

### Task 6: P6, watching, puzzles and limited-time modes

**Files:**
- Modify: `docs/superpowers/plans/2026-12-24-p6-watch-puzzles-offline.md`

- [ ] **Step 1: Add amendment blocks**

Haptic kinds are P2 Task 15's `HapticKind`, played through P2 Task 17's `Haptics.play(_:)`.

| P6 task | Bullets to add |
|---|---|
| Task 4 | `- **WA-5** (I §13 item 13): Tutorial tables are left off the Watch list. Test: \`aTutorialTableIsNotListed\`.` |
| Task 6 | `- **TR-19** (C1 §8.1): a spectator's prompt names the turn's player, which is \`game.current\` during a guess, not the decision player. Test: \`aSpectatorSeesWhoseTurnItIsDuringAGuess\`.` |
| Task 11 | `- **PZ-7** (F §10, E §2): ticking a puzzle add-on plays \`snap\`. Test: \`anAddOnTicks\`.` and `- **PZ-8** (F §11.7, E §2): each point landing in the level bar plays \`point\`, and a level going up plays \`win\`; with Reduce Motion the bar stands at its end and one tick per point earned is played 190 ms apart, starting after 620 ms. Test: \`threePointsPlayThreeTicks\`, \`reducedMotionPlaysTheFlurry\`.` |
| Task 13 | `- **LT-4** (G §13, E §2): a draft pick plays \`snap\`. Test: \`aDraftPickTicks\`.` |
| Task 14 | `- **PZ-11** (F §14, E §2): each second of the race countdown plays \`tap\`; the start plays \`win\` unless motion is reduced; a puzzle that earns points plays \`snap\` and one that earns none \`tap\`; taking first place plays \`win\`. Test: \`aRacePlaysItsHaptics\`, as a list of kinds over a scripted race.` |

- [ ] **Step 2: Verify**

Run: `for id in WA-5 TR-19 PZ-7 PZ-8 LT-4 PZ-11; do grep -q "$id" docs/superpowers/plans/2026-12-24-p6-watch-puzzles-offline.md || echo "missing $id"; done`
Expected: no output.

- [ ] **Step 3: Commit**

```bash
git add docs/superpowers/plans/2026-12-24-p6-watch-puzzles-offline.md && git commit -m "docs: amend P6 with the gap ledger's rows"
```

---

### Task 7: P7 and P8, tournaments and platform

**Files:**
- Modify: `docs/superpowers/plans/2026-12-24-p7-tournaments.md`, `docs/superpowers/plans/2026-12-24-p8-platform.md`

- [ ] **Step 1: Add amendment blocks**

| Task | Bullets to add |
|---|---|
| P7 Task 13 | `- **RC-4** (D2 §6.2): when history holds both, finished tournaments come first and the matches follow under the title \`Tournament Matches\`. Test: \`historyTitlesTheMatchesUnderTournaments\`.` |
| P8 Task 10 | `- **SV-13** (D2 §12.1): \`AppLink\` also reads \`flags\`, \`you\`, \`watch\`, \`aces\`, \`aces/{view}\`, and the old \`account\`, \`stats\`, \`leaderboard\` and \`spectate\`. Test: \`anOldAddressOpensItsTab\`.` |
| P8 Task 14 | `- **TP-13** (C2 §5.7): a background task holds the table's socket and its 1800 ms retry for as long as iOS allows. Test: \`theSocketIsRetriedWhileTheBackgroundTaskLasts\`.`; `- **TP-14** (C2 §5.7): a refused handshake is retried like any other failure; only a 403 or 404 from \`GET …/state\` ends the table. Test: \`aRefusedHandshakeIsRetried\`.`; `- **SV-5** (DESIGN §9.3): coming to the front refreshes the session even when launch succeeded. Test: \`returningToTheFrontAsksForTheSession\`.` |
| P8 Task 20 | `- **SV-13**: the association file lists \`/golf/flags\`, \`/golf/you\`, \`/golf/watch\`, \`/golf/aces\`, \`/golf/aces/*\`, \`/golf/account\`, \`/golf/stats\`, \`/golf/leaderboard\` and \`/golf/spectate\` beside the four it has. Test: the task's own JSON check.` |
| P8 Task 24 | `- **LT-9** (ROADMAP §3, M9): the push for a Fog of War or Rule Bonanza release or queue uses the server's own title and body for that mode. Read them from \`limited_modes.py\` and the push sender at \`5b0f48f\`; do not write them. Test: the task's payload test, one case per mode.` |
| P8 Task 27 | `- **SV-7** (A §3, D2 §17 item 13): a live test opens the table socket and asserts the upgrade request carries no \`Origin\` header and is accepted. Test: \`theSocketUpgradeHasNoOrigin\` in \`LiveServerTests\`.` |

- [ ] **Step 2: Verify**

Run: `grep -q "RC-4" docs/superpowers/plans/2026-12-24-p7-tournaments.md || echo "missing RC-4"; for id in SV-13 TP-13 TP-14 SV-5 LT-9 SV-7; do grep -q "$id" docs/superpowers/plans/2026-12-24-p8-platform.md || echo "missing $id"; done`
Expected: no output.

- [ ] **Step 3: Commit**

```bash
git add docs/superpowers/plans/2026-12-24-p7-tournaments.md docs/superpowers/plans/2026-12-24-p8-platform.md && git commit -m "docs: amend P7 and P8 with the gap ledger's rows"
```

---

### Task 8: Correct the documents that are out of date

**Files:**
- Modify: `docs/ios-port/HANDOFF.md`, `docs/ios-port/ROADMAP.md`, `PARITY.md`

- [ ] **Step 1: `HANDOFF.md`**

Replace the "Not started" bullet under "Where things stand" with:

```markdown
- **Built:** P1, the first playable (Play Solo by tapping, the table, results, Home), on `alex-qwen`. It differs from the web in about 80 places: see the [gap ledger](../superpowers/specs/2026-12-25-web-parity-gaps-design.md).
- **Not started:** P2 to P8. Read the ledger and the [amendments plan](../superpowers/plans/2026-12-25-web-parity-amendments.md) first: each plan task now ends with an Amendments block that is part of the task.
```

Change "**Your first job is P1, the first playable.**" to "**P1 is built. Your next job is P2.**" and, in the prompt to start with, "Build P1, the first playable" to "Build P2, the table". Leave the rest.

- [ ] **Step 2: `ROADMAP.md`**

In the table row `Server routes covered in Swift, of 86` change `86` to `94`, and in the paragraph under it change "A few of the 86 routes serve only the browser, so the real target is slightly lower." to "Ten of the 94 routes serve only the browser or operations, so the target is 84 (appendix A §2.2; gap ledger 6.18)."

- [ ] **Step 3: `PARITY.md` checklist**

In section 1's table, change the status of these rows from `verified` to `built`, and append to each row's third cell `Incomplete against B: see gap ledger <IDs>.` with the IDs shown:

| Row | IDs |
|---|---|
| `B §5.2` Page head | SH-3, DS-2 |
| `B §5.3` Buttons | DS-1 |
| `B §5.15` Scrim, modal, sheet | DS-3, DS-4, DS-5 |
| `B §7.3–7.6` Motion & reduced motion | SH-2, DS-11, PL-12 |

In section 2, in the row that begins "The sheet's shade blurs what is behind it", replace the iOS cell's reason with: "No blur yet. Owned by P3 Task 6 (gap ledger DS-4)." In the row that begins "The page top bar's right slot carries the logo", replace "until M4's home pager and the real page chrome land" with "until P3 Tasks 5 and 9 (gap ledger SH-3)".

In the "Engine bundle pin" section, add one line: "The bundle is at `4b87c8f` (30 modules, without `limited_modes.py`); P6 Task 1 rebuilds it at `5b0f48f` (gap ledger OF-5)." Skip this if the section already says so.

- [ ] **Step 4: Verify**

Run: `grep -c "No task in P1–P8 has been begun" docs/ios-port/HANDOFF.md; grep -c "of 86" docs/ios-port/ROADMAP.md; grep -c "^| \`B §5.3\` Buttons | verified" PARITY.md; grep -c "gap ledger" PARITY.md docs/ios-port/HANDOFF.md docs/ios-port/ROADMAP.md`
Expected: `0`, `0`, `0`, then a count of at least 1 for each of the three files.

- [ ] **Step 5: Commit**

```bash
git add docs/ios-port/HANDOFF.md docs/ios-port/ROADMAP.md PARITY.md && git commit -m "docs: bring HANDOFF, ROADMAP and PARITY up to date with what is built"
```

---

### Task 9: Three reversals (only on Spencer's word)

Do not start this task until Spencer has answered ledger 8.1 items 1, 3 and 9. For each item he keeps as the plan has it, add a **Proposed** row to `PARITY.md` in Task 1's form instead of making the edit. This is the only task that changes an existing step.

**Files:**
- Modify: `docs/superpowers/plans/2026-12-24-p2-table.md` (Task 15), `2026-12-24-p3-home-and-solo.md` (Task 16), `2026-12-24-p5-records-and-identity.md` (Task 11); or `PARITY.md`

- [ ] **Step 1: Item 1, TP-27.** In P2 Task 15 Step 3, the sentence "Destinations are asked for again at the drop, never remembered from the lift." (`grep -n "at the drop" docs/superpowers/plans/2026-12-24-p2-table.md`) is replaced with: "[TP-27] The moves a drag may make are fixed when the drag begins (C2 §13.7–8): `.lift` carries them and `.drop` uses that list. A drop that has gone stale is sent with the current version, and the server's refusal is toasted." In the task's test list, replace whichever test asserts a re-ask at the drop with `aStaleDropIsSentAndItsRefusalToasted()`.

- [ ] **Step 2: Item 3, RS-14.** In P3, everywhere the stand-in copy `You are playing as a guest, so your streak will be lost.` appears (`grep -n "streak will be lost"`: the table near the top of the plan, and Task 16), replace it with the web's own leave prompt for a guest in Practice, copied from `web/app.js` at `5b0f48f` (D1 §11.6), shown without its sign-in button until P5 Task 15 adds it. Mark the changed line `[RS-14]`.

- [ ] **Step 3: Item 9, FL-4.** In P5 Task 11, the test `anUnknownFlagIsLeftAlone()` (unclaimed `["Later flag"]` is not due and never claimed) is replaced with `claimSendsEveryUnclaimedNameEvenUnknownOnes()` (unclaimed `["Later flag"]` is due, and `Claim` posts it), and the implement step gains: "[FL-4] `Claim` posts every unclaimed name the server sent, known to this version or not (H §8). An unknown flag is drawn as a plain card with the server's name."

- [ ] **Step 4: Verify**

Run: `for id in TP-27 RS-14 FL-4; do grep -lw -- "$id" docs/superpowers/plans/2026-12-24-p[235]-*.md PARITY.md | wc -l | tr -d ' '; done`
Expected: three lines, each `1`: every item is settled in exactly one file.

- [ ] **Step 5: Commit**

```bash
git add -A docs/superpowers/plans PARITY.md && git commit -m "docs: settle the gap ledger's three plan reversals"
```

---

### Task 10: Prove every gap has a home

**Files:**
- Modify: `docs/superpowers/specs/2026-12-25-web-parity-gaps-design.md` (status line and section 7 only)

- [ ] **Step 1: Every ID from ledger section 7 is in a plan or in `PARITY.md`**

Run:

```bash
for id in SH-11 SH-12 SH-13 HM-5 HM-6 HM-13 HM-17 HM-18 HM-19 HM-20 HM-24 HM-30 HM-32 MS-8 WA-5 TR-15 TR-19 TR-50 TR-51 TR-55 TP-4 TP-5 TP-6 TP-7 TP-8 TP-10 TP-13 TP-14 TP-16 TP-36 RS-11 RS-12 DS-1 DS-2 DS-3 DS-4 DS-10 DS-13 DS-15 DS-16 DS-17 AC-8 RC-8 SV-3 SV-4 SV-5 SV-7 SV-8 SV-9 SV-12 SV-13 SV-14 TU-7 LT-8 LT-9 PL-12 PZ-7 PZ-8 PZ-11 LT-4; do grep -qw -- "$id" docs/superpowers/plans/2026-12-24-p[2-8]-*.md PARITY.md || echo "no home: $id"; done
```

Expected: no output. For any ID printed, add its bullet to the task ledger 7 proposes, in this plan's form, and run again.

- [ ] **Step 2: Every task this plan cites exists**

Run:

```bash
grep -oE 'P[2-8] Task [0-9]+a?' docs/superpowers/plans/2026-12-25-web-parity-amendments.md | sort -u | while read p t n; do d=$(echo "$p" | tr -d P); grep -qE "^### Task ${n}[: (]" docs/superpowers/plans/2026-12-24-p$d-*.md || echo "no such task: $p Task $n"; done
```

Expected: no output.

- [ ] **Step 3: No existing step was removed** (skip the files Task 9 changed)

Run: `git diff 62a8b40 --stat -- docs/superpowers/plans/2026-12-24-p4-other-people.md docs/superpowers/plans/2026-12-24-p6-watch-puzzles-offline.md docs/superpowers/plans/2026-12-24-p7-tournaments.md docs/superpowers/plans/2026-12-24-p8-platform.md | tail -1`
Expected: insertions only, `0 deletions` or no deletions figure.

- [ ] **Step 4: Mark the ledger**

In the ledger, change the status line to "**Status:** Approved by Spencer on 25 December 2026. Section 7 is folded into P2 to P8 by the [amendments plan](../plans/2026-12-25-web-parity-amendments.md)." Under the heading of section 7 add: "Done: each row below now has an Amendments bullet in the task named, or a row in `PARITY.md`."

- [ ] **Step 5: Commit**

```bash
git add docs/superpowers/specs/2026-12-25-web-parity-gaps-design.md && git commit -m "docs: mark the gap ledger approved and folded into the plans"
```

## Corrections after the final review

Where P2 to P8, `PARITY.md` and the ledger now differ from the tables above, after the whole-branch review. The plans and `PARITY.md` are what to build from.

- P2 Task 13a: `VersionedMove` carries `origin` (not encoded); `MoveSender` resends from `move.origin`; `VersionedMove.init`, `versioned(_:origin:)` and `TableStore.send(_:origin:)` take `origin: MoveOrigin? = nil`, and with no origin a `.flip` is `.flipGesture` and any other move `.button` (so `play(_:)`, the queued flip and VoiceOver's `Flip` are resent); the Flip button and a queued flip are `.flipGesture`; new tests `aFlipFromTheFlipButtonIsResent`, `aQueuedFlipIsStillResent`, `aFlipSentWithNoOriginIsResent`; the `MoveSenderTests` path is `APIClientTests.swift`.
- P2 Task 15: a TP-6 bullet added: the `.flip` effect is sent as `.flipGesture`, `.dropDraw` as `.drag`; tests `aDragToDrawIsNotResentAfterA409`, `aDoubleTapFlipIsResentAfterA409`.
- P2 Task 9: TR-15 also moves the gear's placement out of `TagViews.swift` into `TableLayout`.
- P2 Task 11: TP-10 says `StickerButton`, which wraps the internal `StickerPress`.
- P3 Task 2: SH-11, TR-50 put the caustics above every page, sheet, banner and toast, under `ModalHost`'s dialogs only; picture `sheet-pool` added.
- P3 Task 5: DS-7 bullet added (`PageScaffold` and `SheetHost` stop hiding the scroll indicator); HM-20, PL-12 name `PARITY.md`'s row.
- P3 Task 6: SH-17 says every display-name field passes 12.
- P3 Task 6a: the tests about the saved choice are in `GolfAPITests/GuessSaveTests.swift`, with `TableStore.swift` and `AppModel.swift` in its Files; new sentence and test `theSaveChoiceGoesOffOnceAGuessIsAccepted` (C2 §1.8).
- P3 Task 9: SV-4 removed (withdrawn: D1 §5.2, §17); HM-17 reworded to `HomeStore.reselect(_:)`, which tells the tab in front to reset.
- P3 Task 19: SV-8 moved here from P4 Task 5 (`LiveAPIClient` records the `Date` header's offset as `clockOffset`; the caller of `voidSeconds(until:now:)` passes the corrected `now`; test in `APIClientTests.swift`); RS-13 bullet added (`Solo table` removed).
- P3 Task 22: RC-8 removed; P5 Task 6 has it.
- P4 Task 5: no block (SV-8 moved to P3 Task 19).
- P4 Task 8: ST-9 bullet added.
- P5 Task 3: LT-8 also covers profiles; SV-10 bullet added, naming A §4.8's keys.
- P5 Task 6: RC-8 bullet added: `AppModel.swift` calls `BoardsStore.refresh()` at launch; Task 10, which adds `FlagsStore`, completes the order after `FlagsStore.refresh()` and its test.
- P6 Task 6: HM-17 bullet added for Watch's refetch.
- P6 Task 14: PZ-11 adds the second `snap` when race points land.
- P8 Task 10: SV-13 names `Router.link(_:server:)` and adds `Router.Link`'s `case aces(AcesView)`, with P5 Task 4's `AcesView`.
- P8 Task 16: DB-4 and DB-5 bullets added; DB-5 carries the picker's text line and the ✕'s label `Cancel` (D1 §10).
- P8 Task 20: SV-13 adds `/golf/puzzle`, and the step's component list becomes fourteen.
- `PARITY.md`: an SV-4 row in section 2 (as designed, not Proposed); the TU-7 reason; a WA-5 line; heading `(gap ledger 7.2, 7.3)`; item 7's "link"; the engine-pin line moved under "Engine bundle pin".
- `ROADMAP.md`: the routes sentence says `GET /api/practice` is recorded in PARITY.md as not ported and `GET /api/account/display-names` has no caller on the web.
- Ledger: SV-4 marked withdrawn in sections 6 and 7 and on the status line; section 7's "Done:" sentence.

## Task 9, as run

- Item 1 (TP-27): done as Step 1 says. P2 Task 15 Step 3 now fixes a drag's moves when it begins, and `aCardDroppedOnAStateThatNoLongerAllowsItGoesHome()` is replaced by `aDropUsesTheMovesFromTheLift()` in `PointerStateMachineTests`; the `TableInputTests` sentence gains `aStaleDropIsSentAndItsRefusalToasted` (version, toast, spring back).
- Item 3 (RS-14): P3's "until then" row and Task 16 (the test `aGuestIsToldTheirStreakGoes` and the Implement step) now use the web's title and text, with `offersSignIn` false until P5 Task 15. In P5 Task 15's Draw step the sentence now reads "The leave dialog gets its `Sign in` button (`LeaveQuestion` with `canSignIn: true`; P3 Task 16 already shows the web's words)."
- Item 9 (FL-4): Spencer kept the plan, so Step 3 was not applied and P5 Task 11 is unchanged. `PARITY.md` has a decided row in section 2, not a Proposed one.
- `HANDOFF.md` and the ledger no longer say the three are open.
