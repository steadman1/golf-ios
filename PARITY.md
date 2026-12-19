# PARITY.md — the parity ledger

The parity ledger for the iOS port (DESIGN §2.3; owner decisions D16/O16 —
it lives at the root of the app's repository and is kept current: every
milestone ends on an updated `PARITY.md`, §14.19). Fixtures, reference shots
and the engine bundle are generated from GolfBot at the commit pinned in
`WEB_COMMIT` (currently `4b87c8f3a74876b534863e534a609a321012e80f`, patch
1.7.0). A feature is not done until its checklist rows are `verified`.

## 1. Checklist

One row per appendix section in M0 scope (DESIGN §2.3: status `todo / built /
verified`, and how it was verified — test name, fixture, or side-by-side
review). The M0 rows are moved as the foundation tasks land; Task 15 verifies
the gallery against web reference shots in all five themes.

| Area (appendix section) | Status | How verified (test / fixture / side-by-side review) |
|---|---|---|
| `B §1` Units & scaling | todo | — |
| `B §2` Design tokens | todo | — |
| `B §3` Typography | todo | — |
| `B §4` Sticker primitive | todo | — |
| `B §5.2` Page head | todo | — |
| `B §5.3` Buttons | todo | — |
| `B §5.15` Scrim, modal, sheet | todo | — |
| `B §5.17` Toast | todo | — |
| `B §6` Backdrops | todo | — |
| `B §7.3–7.6` Motion & reduced motion | todo | — |
| `B §8` Theming mechanics | todo | — |
| `B §9` Icons | todo | — |
| `B §10` Asset inventory | todo | — |

## 2. Intentional differences

Every place the iOS app knowingly differs from the web, with the reason.
Nothing may differ silently (DESIGN §2.3). The platform table below is copied
verbatim from DESIGN §2.3 — its rows are taken as agreed when the owner
accepted the document; anything not on this list that must differ is a row
marked **proposed**, pending the owner.

| Web behavior | iOS behavior | Why |
|---|---|---|
| Service worker, web push, the `Add to Home Screen` and `On Android` panels on the Notifications page (E §6.6) | APNs; the panels are omitted | Native replaces what they enable |
| Google Identity Services button | Native Google Sign-In, plus Sign in with Apple | Platform SDK; App Review guideline 4.8 |
| URL routes and browser history | A typed router; the same paths as universal links | No address bar |
| Hover tooltips ("?" help, card hover lift) | Pointer hover on iPad; tap on iPhone, where the web already supports tap | No hover on touch |
| Keyboard shortcuts | Same bindings on a hardware keyboard | Parity where a keyboard exists |
| Trackpad sideways scroll turns the table | Same on iPad with a trackpad | Parity where a trackpad exists |
| `navigator.vibrate` patterns and the hidden-switch tick trick | Core Haptics equivalents of the named patterns | Real haptics exist |
| Web Gamepad API | `GameController` framework | Platform API |
| Safari-specific backdrop/toolbar hacks, `theme-color` | Backdrop drawn edge to edge under the status bar | Not needed natively |
| Debug tools on a debug server (D1 §10) | The same, compiled only into Debug builds and shown only against a debug server | Never ship debug UI |
| `document.title` changes | None | No title bar |
| No account deletion in the web UI | Account deletion in Settings | App Review guideline 5.1.1(v) |
| A turn that starts while the page is in front fires a self-dismissing 4-second local notification so the phone buzzes (E §6.7) | The `turn` haptic only | The notification exists because a web page cannot vibrate an iPhone |
| The offline engine and the page's files are fetched from the site, kept by version and run under Pyodide (J §1) | The engine ships inside the app and runs on embedded CPython; nothing is fetched to be run (D13–D14) | App Review guideline 2.5.2 |
| Sign-in is refused, with a reason, inside another app's browser (D2 §5.2) | Not applicable | The app is never an in-app browser |
| The page measures its frame rate and, when a phone is saving its battery, stops sticker drift and row pop-ins (`low-fps`, B §7.6) | **Proposed:** the same two effects while `ProcessInfo.isLowPowerModeEnabled` is true | The measurement exists because a page cannot ask; the observable rule is B §7.6's |
| The page waits for web fonts before drawing | Nothing to wait for | Fonts are bundled |
| Screen wake lock while a controller is connected (E §10) | `isIdleTimerDisabled` under the same condition | Platform API |
| Web derives idle-drift `nth` from per-render occurrence counts (ui.js:26-31) | iOS passes `nth` explicitly at duplicate call sites — same seeded generator and parameter function | SwiftUI has no render pass; explicit `nth` keeps duplicate stickers decorrelated across redraws (M0 Task 6) |

### Owner defaults in force (DESIGN §3.2)

None of these block starting; each default is in force until the owner says
otherwise, and is recorded here as §3.2 requires.

| # | Question | Default in force |
|---|---|---|
| O1 | **Font license.** `FOT-Seurat Pro B` is a commercial Fontworks face; embedding it needs an app-embedding license. | Bundle it (converted to OTF/TTF) in Debug and internal builds; **do not submit to the App Store until the owner confirms the license.** Keep the font behind one `Typography` type so a substitute is a one-line change. |
| O2 | **Sign in with Apple and account linking.** Guideline 4.8 requires an equivalent privacy-preserving login beside Google. | Build Sign in with Apple (§13 S2). No linking in v1; Google sign-in remains available on iOS so existing players keep their account. |
| O3 | **Hosting.** The public address is a Cloudflare Tunnel to a Raspberry Pi; deploys end the tables in play (A §24.3). | Proceed against it; flag before submission. |
| O4 | **Bundle identifier, team, app name, icon.** | `dev.sleptsov.golf`, display name `Golf`, icon from `web/assets/icon.png` (re-export at 1024 px from the Figma source). |
| O5 | **iPhone landscape.** A phone on its side is wide enough for the wide table but far too small to play (B §1.3). | Portrait only on iPhone. |
| O6 | **APNs credentials** (a `.p8` key) **and the Google iOS OAuth client.** | Build against the sandbox; the keys are configuration (§16.3). |
| O7 | **Backgrounding during Ranked.** A suspended app loses its socket; a seat with no socket for 180 s forfeits, a queue entry drops after 30 s (A §6, A §13.1). | Parity: the same rules already apply to a backgrounded mobile browser tab. Hold the connection for as long as iOS allows with a background task, reconnect immediately on return, and rely on turn notifications. |
| O8 | **Haptics.** On Android the web plays distinct patterns per event; iOS Safari collapses every event to one system tick. | Implement the distinct patterns (the designed intent), §11.5. |
| O9 | **Settings footnote.** The web reads "This website has been programmed by Claude Fable 5.2. Front-end design was handmade in Figma by Spencer." (`app.js:2304`; D1 §18.15). | Keep the sentence with `website` → `app`; owner to supply final wording. |
| O10 | **iPad upright.** On an iPad held upright (820 pt wide) the wide table's action column is cut off by the screen's left edge by about 4.1rem (C1 §1.11; C1 §14 item 6). | Port it as it is and list it under *Suspected web issues* with the fix proposed (fit the column). |
| O11 | **Suspected web issues** collected under §2.4. | Match the web; list them. |
| O12 | **Offline rules drift.** The web's offline engine is fetched from the server, so it is always current; iOS must bundle it (2.5.2), so on-device play lags server rule changes until the next app release. | Accept: offline play is solo and puzzle content, online remains the source of truth, and TestFlight lets app updates ship quickly. Serving the engine for execution risks a 2.5.2 rejection. A saved game from another bundle is dropped, as on the web (J §5); an older bundle still plays offline. |
| O13 | **Plain faults in the web client** (§2.4): text reading `undefined`, screens stuck on their loading line, raw Python errors shown to the player. | Do not reproduce them; do what the appendix recommends and list each as a difference. |
| O14 | **Limited-time modes.** Puzzle Rush closes as 2026-12-20 ends Eastern (F §13); Rule Draft is in the code but unreleased, week set for 21–28 December 2026 (G §10). Both will have come and gone before the app ships. | Build both. Each appears only while the server's `race_window` / `draft_window` says it is open, so the app carries them dormant and a later return needs no update. |
| O15 | **Auto-accept and the background.** Auto-accept hides the offer entirely (D1 §5.8); a backgrounded app stops polling, and after 30 s the server takes the player out of the queue; there is no push for a match found (D1 §20 item 5). | Parity: the same already holds for a backgrounded browser tab. Raise a push for "match found" with the owner as a server change, outside this port. |
| O16 | **Two repositories** (D16). Which holds the fixture tools, the generated fixtures, this document set and `PARITY.md`, and how the app's CI sees the web source. | Tools that must read the web source or run the server stay in GolfBot (`tools/ios/`). This document set (D17), what the tools generate (fixtures, reference shots, the icon resource, synced assets, the engine bundle) and `PARITY.md` are committed in golf-ios, stamped with the GolfBot commit they were made from. The app's CI checks GolfBot out at that pinned commit to regenerate and compare (§16). |
| O17 | **The appendices' own questions.** Guests' flags on signing up, a way out of Rule Draft's overlay, whether the Tutorial plays offline, remembering the last tab, the dated `NEW` pills, and others. | The web's behavior, recorded in `PARITY.md`, until the owner answers. None blocks starting. |

## 3. Suspected web issues

The rules this table follows, quoted from DESIGN §2.4:

> The appendices record places where the web behaves in a way that looks
> accidental. Each appendix gathers its own in its **Open items** section
> (A27, B §14, C1 §14, C2 §14, D1 §18 and §20, D2 §17, E §11 and §13, F §23,
> G §17, H §20, I §13, J §11). The rule:
>
> - **What a player can observe is ported as it is**, quirk or not — for
>   example, Pass & Play appears without the page slide when opened from a
>   menu page (D1 §18.1), the rules sheet subtitle reads `1 rules in play`
>   (C2 §14), and "Join Ranked on open" fires only at launch (D1 §18.13).
>   "Exactly" means exactly.
> - **Dead code is not ported** — CSS with no element (B §12.2 lists it),
>   unreachable strings, vestigial queue-dialog paths (D1 §18.4–5), and
>   everything an appendix marks **Dead**.
> - **Suspected bugs are ported and listed.** Add each to a third `PARITY.md`
>   table, *Suspected web issues*, with the web behavior, what you
>   implemented (the web behavior), and a proposed fix. The owner decides; if
>   a fix is approved it should land on the web too, so the clients stay
>   identical.
> - **Proposed exception, pending the owner (O13): plain faults are not
>   reproduced.** Three kinds were found: text that reads `undefined` or
>   `null` (I §13 item 1; C1 §14 item 11), a screen that never leaves its
>   loading line (I §13 items 2–3; D2 §17 item 1), and raw Python error text
>   shown to the player (J §11). Until the owner answers, do what the
>   appendix recommends for each and list it in *Suspected web issues* as a
>   difference.
> - **Race-condition guards the web lacks** (a Start button not disabled
>   during its request, D1 §18.12) may be added when the only observable
>   effect is the absence of an error toast.

| Web behavior | What iOS implemented (the web behavior) | Proposed fix |
|---|---|---|

*No entries yet — the table opens at M0 Task 1 and fills as the port reaches
each appendix's Open items (§2.4).*
