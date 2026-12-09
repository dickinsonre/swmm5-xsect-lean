import SwmmXsect.V6.Tables
import SwmmXsect.V6.Fast
/-!
# OpenSWMM 6 tables: the facts the lookup theorems need, checked on the data

All 41 tables of `xsect.dat` / `xsect_tables.hpp` at commit `03becde`. Twenty-two of them
(the seven masonry shapes) were regenerated in OpenSWMM issue #27 and differ from
EPA SWMM 5.2.4, so the 5.2.4 certificates in `Data.lean` / `Lookup.lean` do not carry over;
these are the 6.0 ones. Every theorem here is closed by `decide +kernel`.
-/
namespace SwmmXsect.V6

/-- Every table has at least four entries (the low-end quadratic reads `t[i+2]`). -/
theorem all_size : ∀ p ∈ allTables, 4 ≤ p.2.size := by decide +kernel

/-- **Every one of the 41 tables is jump-free**: low-end slope test passed, first two
    entries non-negative. In 5.2.4 the egg section-factor table failed this
    (`SwmmXsect.not_lowEnd_S_Egg`); the regenerated 6.0 table passes. -/
theorem all_jumpFree : ∀ p ∈ allTables, JumpFree p.2 := by decide +kernel

/-- The 5.2.4 egg table, for contrast, is not jump-free. -/
theorem v5_S_Egg_not_jumpFree : ¬ JumpFree SwmmXsect.S_Egg := by decide +kernel

/-- The tables that `lookup`/`invLookup`/`locate` invert as monotone functions. -/
def areaDepthTables : List (String × Array Rat) :=
  [("A_Circ", A_Circ), ("Y_Circ", Y_Circ), ("A_Egg", A_Egg), ("Y_Egg", Y_Egg),
   ("A_Horseshoe", A_Horseshoe), ("Y_Horseshoe", Y_Horseshoe), ("Y_Gothic", Y_Gothic),
   ("Y_Catenary", Y_Catenary), ("Y_SemiEllip", Y_SemiEllip), ("A_Baskethandle", A_Baskethandle),
   ("Y_BasketHandle", Y_BasketHandle), ("Y_SemiCirc", Y_SemiCirc),
   ("A_HorizEllipse", A_HorizEllipse), ("A_VertEllipse", A_VertEllipse), ("A_Arch", A_Arch)]

/-- All 15 area and depth tables are strictly increasing. -/
theorem areaDepth_strictInc : ∀ p ∈ areaDepthTables, StrictInc p.2 := by decide +kernel

/-! ## Section-factor tables: where the peak sits

`invLookup()` drops the last two rows when `table[n-3] > table[n-1]` and returns
`(n-3)/(n-1)` for every value above the last entry. Its comment says the maximum is
always third from the last. In 6.0 that holds for the circle only. -/

theorem S_Circ_peak : PeakAt S_Circ 48 := by decide +kernel

/-- The seven regenerated masonry section-factor tables. -/
def masonrySTables : List (String × Array Rat) :=
  [("S_Egg", S_Egg), ("S_Horseshoe", S_Horseshoe), ("S_Gothic", S_Gothic),
   ("S_Catenary", S_Catenary), ("S_SemiEllip", S_SemiEllip),
   ("S_BasketHandle", S_BasketHandle), ("S_SemiCirc", S_SemiCirc)]

/-- All seven peak at index 49 (second from last), with a single strict peak. -/
theorem masonryS_peak_49 : ∀ p ∈ masonrySTables, PeakAt p.2 49 := by decide +kernel

/-- The test `invLookup` actually performs still fires for all of them, so it truncates
    each table at index 48, one row below its peak. -/
theorem masonryS_tail_test : ∀ p ∈ masonrySTables, p.2[48]! > p.2[50]! ∧ p.2[48]! < p.2[49]! := by
  decide +kernel

/-! ## What the lookup theorems give for the shipped tables -/

/-- **For every OpenSWMM 6 table and every `x ≥ 0`: the exact lookup, the fast lookup and
    the local-coordinate candidate all equal one plain piecewise polynomial.** -/
theorem v6_lookups_agree : ∀ p ∈ allTables, ∀ x : Rat, 0 ≤ x →
    lookupExact p.2 x = lookupSmooth p.2 x ∧
    lookupFast p.2 x = lookupSmooth p.2 x ∧
    lookupLocal p.2 x = lookupSmooth p.2 x := by
  intro p hp x hx
  have hn : 2 ≤ p.2.size := by have := all_size p hp; omega
  have hj := all_jumpFree p hp
  have h1 := lookupExact_eq_smooth p.2 x hn hj hx
  refine ⟨h1, ?_, ?_⟩
  · rw [lookupFast_eq_exact p.2 x hn hx, h1]
  · rw [lookupLocal_eq_exact p.2 x hn hx, h1]

end SwmmXsect.V6
