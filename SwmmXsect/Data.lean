import SwmmXsect.Defs
/-!
# Facts about the xsect.dat tables, checked by the Lean kernel

Every theorem here is closed by `decide +kernel`: the kernel evaluates the
exact rational table entries itself. No `native_decide`, no compiler trust.
-/
namespace SwmmXsect

/-! ## 1. Area and depth tables are strictly increasing

`invLookup()` and `locate()` (xsect.c 1511-1600) assume this. It is what makes
`xsect_getYofA` and `xsect_getAofY` well defined for the tabulated shapes. -/

theorem A_Circ_inc         : StrictInc A_Circ         := by decide +kernel
theorem Y_Circ_inc         : StrictInc Y_Circ         := by decide +kernel
theorem A_Egg_inc          : StrictInc A_Egg          := by decide +kernel
theorem Y_Egg_inc          : StrictInc Y_Egg          := by decide +kernel
theorem A_Horseshoe_inc    : StrictInc A_Horseshoe    := by decide +kernel
theorem Y_Horseshoe_inc    : StrictInc Y_Horseshoe    := by decide +kernel
theorem Y_Gothic_inc       : StrictInc Y_Gothic       := by decide +kernel
theorem Y_Catenary_inc     : StrictInc Y_Catenary     := by decide +kernel
theorem Y_SemiEllip_inc    : StrictInc Y_SemiEllip    := by decide +kernel
theorem A_Baskethandle_inc : StrictInc A_Baskethandle := by decide +kernel
theorem Y_BasketHandle_inc : StrictInc Y_BasketHandle := by decide +kernel
theorem Y_SemiCirc_inc     : StrictInc Y_SemiCirc     := by decide +kernel
theorem A_HorizEllipse_inc : StrictInc A_HorizEllipse := by decide +kernel
theorem A_VertEllipse_inc  : StrictInc A_VertEllipse  := by decide +kernel
theorem A_Arch_inc         : StrictInc A_Arch         := by decide +kernel

/-! ## 2. Section-factor tables have one peak, and where it is

The comment on `invLookup()` says: "the maximum entry is always third from the
last (which is true for all section factor tables)". Third from last in a
51-entry table is index 48. -/

theorem S_Circ_peak        : PeakAt S_Circ 48        := by decide +kernel
theorem S_Egg_peak         : PeakAt S_Egg 48         := by decide +kernel
theorem S_Horseshoe_peak   : PeakAt S_Horseshoe 48   := by decide +kernel
theorem S_Gothic_peak      : PeakAt S_Gothic 48      := by decide +kernel
theorem S_BasketHandle_peak: PeakAt S_BasketHandle 48 := by decide +kernel
theorem S_SemiCirc_peak    : PeakAt S_SemiCirc 48    := by decide +kernel

/-- Semi-elliptical breaks the stated rule: its single peak is at index 49
    (second from last), not 48. -/
theorem S_SemiEllip_peak     : PeakAt S_SemiEllip 49   := by decide +kernel
theorem S_SemiEllip_not_48   : ¬ PeakAt S_SemiEllip 48 := by decide +kernel
theorem S_SemiEllip_48_lt_49 : S_SemiEllip[48]! < S_SemiEllip[49]! := by decide +kernel

/-- Catenary has a flat top: entries 48 and 49 are both 1.05, so it has
    no strict single peak; the maximum is attained at 48 and 49. -/
theorem S_Catenary_flat_top :
    S_Catenary[48]! = S_Catenary[49]! ∧ S_Catenary[48]! = 105/100 ∧
    (∀ i : Fin S_Catenary.size, ∀ h : i.val + 1 < S_Catenary.size,
        i.val < 48 → S_Catenary[i] < S_Catenary[i.val+1]) ∧
    S_Catenary[50]! < S_Catenary[49]! := by decide +kernel
theorem S_Catenary_no_strict_peak : ∀ p, p < 51 → ¬ PeakAt S_Catenary p := by decide +kernel

/-- What `invLookup()` actually tests (`table[n-3] > table[n-1]`) is true for every
    section-factor table, so the "decreasing tail" branch is always taken. -/
theorem S_tables_tail_test :
    S_Circ[48]! > S_Circ[50]! ∧ S_Egg[48]! > S_Egg[50]! ∧ S_Horseshoe[48]! > S_Horseshoe[50]! ∧
    S_Gothic[48]! > S_Gothic[50]! ∧ S_Catenary[48]! > S_Catenary[50]! ∧
    S_SemiEllip[48]! > S_SemiEllip[50]! ∧ S_BasketHandle[48]! > S_BasketHandle[50]! ∧
    S_SemiCirc[48]! > S_SemiCirc[50]! := by decide +kernel

/-! ## 3. The hard-coded `sMax` multipliers (xsect.c 290-360) against the table peaks

`xsect_getAofS` clips `s` to `sMax`, so `sMax/sFull` should equal the table maximum. -/

theorem sMax_equal :
    S_Gothic[48]! = 1065/1000 ∧ S_Catenary[48]! = 105/100 ∧
    S_BasketHandle[48]! = 106078/100000 ∧ S_SemiCirc[48]! = 106637/100000 := by decide +kernel

/-- Egg: `sMax = 1.065 sFull` but the table peak is 1.06517. -/
theorem sMax_egg_low : (1065/1000 : Rat) < S_Egg[48]! := by decide +kernel
/-- Horseshoe: `sMax = 1.077 sFull` is above the table peak 1.07694. -/
theorem sMax_horseshoe_high : S_Horseshoe[48]! < (1077/1000 : Rat) := by decide +kernel
/-- Semi-elliptical: `sMax = 1.045 sFull` is below the peak 1.05 and even below
    entry 48 (1.04543), so `invLookup`'s `y ≥ table[nItems-3]` branch can never fire. -/
theorem sMax_semiellip_low :
    (1045/1000 : Rat) < S_SemiEllip[48]! ∧ S_SemiEllip[48]! < S_SemiEllip[49]! := by decide +kernel

end SwmmXsect
