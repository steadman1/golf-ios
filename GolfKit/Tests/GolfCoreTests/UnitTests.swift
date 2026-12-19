import GolfCore
import Testing

/// M0 Task 3: `Unit` — the three `--u` definitions of style.css (B §1.1) and
/// the rem/px conversions (B §1.2). Expected values come from B §1.3's
/// worked-example table, which rounds its units to 5 decimal places; those
/// comparisons use a 1e-5 tolerance (half a unit in the fifth place, plus
/// the table's own rounding).
///
/// `Unit` lives in `GolfCore` (Foundation + CoreGraphics only, DESIGN §5.1),
/// so the SwiftUI `UnitKey` environment value cannot live here; it lands in
/// `GolfDesign` beside `ThemeKey` (M0 Task 7).

/// Menus: `min(1, W / 402)` — style.css:141. Menus never scale up.
@Test func testPageUnitShrinksBelow402() {
    #expect(Unit.page(width: 402) == 1)
    #expect(Unit.page(width: 375) == 375.0 / 402.0)
    #expect(Unit.page(width: 820) == 1)  // never scales up
}

/// The table: `min(W / 402, H / 880, 1.5)` — style.css:201. The table scales
/// both ways and may grow to 1.5×.
@Test func testTableUnit() {
    #expect(Unit.table(width: 402, height: 880) == 1)  // the design box itself
    // 390/402 = 0.97015 vs 700/880 = 0.79545: height binds.
    #expect(Unit.table(width: 390, height: 700) == 700.0 / 880.0)
    // Width-bound: 360/402 = 0.89552 < 880/880 = 1.
    #expect(Unit.table(width: 360, height: 880) == 360.0 / 402.0)
    // Height-bound on a tall screen: 1180/880 = 1.34091 < 820/402 = 2.03980.
    #expect(Unit.table(width: 820, height: 1180) == 1180.0 / 880.0)
    // The cap bites: 1366/880 = 1.55227 > 1.5.
    #expect(Unit.table(width: 1024, height: 1366) == 1.5)
}

/// The wide table applies by width alone, at 760 px and above —
/// style.css:6272-6274 (the media query) and 6282 (its `--u`).
@Test func testWideTableOnlyAt760AndAbove() {
    // min(W/620, H/860, 1.6) — style.css:6282; here height binds:
    // 760/620 = 1.22581 vs 1000/860 = 1.16279.
    #expect(Unit.wideTable(width: 760, height: 1000) == min(760.0 / 620.0, 1000.0 / 860.0, 1.6))
    // One pixel below the threshold, the phone-table formula applies instead.
    #expect(Unit.wideTable(width: 759, height: 1000) == Unit.table(width: 759, height: 1000))
    // The cap bites: 1200/620 = 1.93548 and 1600/860 = 1.86047, both > 1.6.
    #expect(Unit.wideTable(width: 1200, height: 1600) == 1.6)
}

/// One rem is ten units — style.css:142 (`font-size: calc(var(--u) * 10)`).
/// `Unit.rem(1.5)` must work with the default `unit: 1`.
@Test func testRemIsTenU() {
    #expect(Unit.rem(1.5) == 15)
    #expect(Unit.rem(2.0, unit: 0.9) == 18)
    // Figma-px conversion (B §1.2): points(p Figma px) = p · unit.
    #expect(Unit.px(32, unit: 1.5) == 48)
}

/// The nine worked examples of B §1.3, screen sizes in points, portrait and
/// landscape. Menu unit is `Unit.page`; table unit is `Unit.wideTable`
/// (the wide formula already falls back to the phone formula below 760 pt,
/// so one call covers every row).
@Test func testWorkedExamplesMatchBDesignSystemSection13() {
    // iPhone SE (375 × 667): menu 0.93284; table height-bound 0.75795.
    #expect(abs(Unit.page(width: 375) - 0.93284) < 1e-5)
    #expect(abs(Unit.wideTable(width: 375, height: 667) - 0.75795) < 1e-5)
    // iPhone 16 (393 × 852): menu 0.97761; table height-bound 0.96818.
    #expect(abs(Unit.page(width: 393) - 0.97761) < 1e-5)
    #expect(abs(Unit.wideTable(width: 393, height: 852) - 0.96818) < 1e-5)
    // iPhone 16 Pro Max (440 × 956): menu 1; table height-bound 1.08636.
    #expect(abs(Unit.page(width: 440) - 1.0) < 1e-5)
    #expect(abs(Unit.wideTable(width: 440, height: 956) - 1.08636) < 1e-5)
    // iPad mini (744 × 1133): menu 1; phone table (W < 760), height-bound 1.28750.
    #expect(abs(Unit.page(width: 744) - 1.0) < 1e-5)
    #expect(abs(Unit.wideTable(width: 744, height: 1133) - 1.28750) < 1e-5)
    // iPad 10.9"/11" (820 × 1180): menu 1; wide, width-bound 1.32258.
    #expect(abs(Unit.page(width: 820) - 1.0) < 1e-5)
    #expect(abs(Unit.wideTable(width: 820, height: 1180) - 1.32258) < 1e-5)
    // iPad Pro 13" (1024 × 1366): menu 1; wide, height-bound 1.58837.
    #expect(abs(Unit.page(width: 1024) - 1.0) < 1e-5)
    #expect(abs(Unit.wideTable(width: 1024, height: 1366) - 1.58837) < 1e-5)
    // iPad 10.9" landscape (1180 × 820): menu 1; wide, height-bound 0.95349.
    #expect(abs(Unit.page(width: 1180) - 1.0) < 1e-5)
    #expect(abs(Unit.wideTable(width: 1180, height: 820) - 0.95349) < 1e-5)
    // iPad mini landscape (1133 × 744): menu 1; wide, height-bound 0.86512.
    #expect(abs(Unit.page(width: 1133) - 1.0) < 1e-5)
    #expect(abs(Unit.wideTable(width: 1133, height: 744) - 0.86512) < 1e-5)
    // iPhone 16 landscape (852 × 393): menu 1; wide, height-bound 0.45698.
    #expect(abs(Unit.page(width: 852) - 1.0) < 1e-5)
    #expect(abs(Unit.wideTable(width: 852, height: 393) - 0.45698) < 1e-5)
}
