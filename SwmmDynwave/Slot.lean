import SwmmDynwave.Bounds
/-!
# The Preissmann slot's area falls as the head rises (EPA SWMM 5.2.4)

With `SURCHARGE_METHOD SLOT`, a closed conduit's flow area above its crown is

```c
/* dwflow.c 575-590 */
double getSlotWidth(TXsect* xsect, double y)
{
    double yNorm = y / xsect->yFull;
    if (SurchargeMethod != SLOT || xsect_isOpen(xsect->type) ||
    yNorm < CrownCutoff) return 0.0;
    if (yNorm > 1.78) return 0.01 * xsect->wMax;
    return xsect->wMax * 0.5423 * exp(-pow(yNorm, 2.4));
}
/* dwflow.c 618-619 (getArea) */
    if ( y >= xsect->yFull ) return xsect->aFull + (y - xsect->yFull) * wSlot;
```

The slot's area is a rectangle of the slot's width at the current depth, not
the integral of the width. The Sjoberg width falls fast, so between about 1.29
and 1.78 full depths the area falls while the head rises. That area is what
the momentum equation uses (`aMid`, `aWtd`) and what `Link[j].newVolume`
stores (dwflow.c 177).

`sj x` stands for `exp(-pow(x, 2.4))`, which is not a rational function. The
theorem needs only two facts about it, both checked to 15 digits in
`engine/dynwave/slot_area.py`: `exp(-1.3^2.4) = 0.15305… ≥ 3/20` and
`exp(-1.7^2.4) = 0.02806… ≤ 3/100`.
-/
namespace SwmmDynwave

def CROWN_CUTOFF_SLOT : Rat := 985257/1000000    -- dynwave.c 65

/-- `getSlotWidth`, for a closed conduit with the slot method on. -/
def slotWidth (sj : Rat → Rat) (wMax yFull y : Rat) : Rat :=
  let yNorm := y / yFull
  if yNorm < CROWN_CUTOFF_SLOT then 0
  else if yNorm > 178/100 then (1/100) * wMax
  else wMax * (5423/10000) * sj yNorm

/-- `getArea` above the crown. -/
def slotArea (sj : Rat → Rat) (aFull wMax yFull y : Rat) : Rat :=
  aFull + (y - yFull) * slotWidth sj wMax yFull y

/-- **The slot area is not monotone in depth.** For every closed conduit
    (any `aFull`, any positive `wMax` and `yFull`), the flow area at 1.7 full
    depths is smaller than at 1.3 full depths. -/
theorem slotArea_falls (sj : Rat → Rat) (h13 : 3/20 ≤ sj (13/10)) (h17 : sj (17/10) ≤ 3/100)
    (aFull wMax yFull : Rat) (hw : 0 < wMax) (hy : 0 < yFull) :
    slotArea sj aFull wMax yFull (17/10 * yFull) < slotArea sj aFull wMax yFull (13/10 * yFull) := by
  have hne : yFull ≠ 0 := by grind
  have n13 : 13/10 * yFull / yFull = 13/10 := by
    rw [Rat.div_def, Rat.mul_assoc, Rat.mul_inv_cancel _ hne, Rat.mul_one]
  have n17 : 17/10 * yFull / yFull = 17/10 := by
    rw [Rat.div_def, Rat.mul_assoc, Rat.mul_inv_cancel _ hne, Rat.mul_one]
  unfold slotArea slotWidth
  simp only [n13, n17]
  have c1 : ¬ (13/10 : Rat) < CROWN_CUTOFF_SLOT := by unfold CROWN_CUTOFF_SLOT; decide +kernel
  have c2 : ¬ (17/10 : Rat) < CROWN_CUTOFF_SLOT := by unfold CROWN_CUTOFF_SLOT; decide +kernel
  have c3 : ¬ (13/10 : Rat) > 178/100 := by decide +kernel
  have c4 : ¬ (17/10 : Rat) > 178/100 := by decide +kernel
  simp only [c1, c2, c3, c4, if_false]
  -- area above crown: 0.3 yFull * 0.5423 wMax * sj(1.3)  vs  0.7 yFull * 0.5423 wMax * sj(1.7)
  have hwy : 0 < wMax * yFull := Rat.mul_pos hw hy
  have a : 3/20 * (wMax * yFull) ≤ sj (13/10) * (wMax * yFull) :=
    Rat.mul_le_mul_of_nonneg_right h13 (Rat.le_of_lt hwy)
  have b : sj (17/10) * (wMax * yFull) ≤ 3/100 * (wMax * yFull) :=
    Rat.mul_le_mul_of_nonneg_right h17 (Rat.le_of_lt hwy)
  -- 0.7 * 0.5423 * 0.03 = 0.0113883 < 0.3 * 0.5423 * 0.15 = 0.0244035
  have e1 : (17/10 * yFull - yFull) * (wMax * (5423/10000) * sj (17/10)) =
      (7/10 * 5423/10000) * (sj (17/10) * (wMax * yFull)) := by grind
  have e2 : (13/10 * yFull - yFull) * (wMax * (5423/10000) * sj (13/10)) =
      (3/10 * 5423/10000) * (sj (13/10) * (wMax * yFull)) := by grind
  rw [e1, e2]
  have k1 := Rat.mul_le_mul_of_nonneg_left b (show (0 : Rat) ≤ 7/10 * 5423/10000 by decide +kernel)
  have k2 := Rat.mul_le_mul_of_nonneg_left a (show (0 : Rat) ≤ 3/10 * 5423/10000 by decide +kernel)
  have : (7/10 * 5423/10000 : Rat) * (3/100 * (wMax * yFull)) <
      (3/10 * 5423/10000) * (3/20 * (wMax * yFull)) := by
    have : (0 : Rat) < (3/10 * 5423/10000 * (3/20) - 7/10 * 5423/10000 * (3/100)) := by decide +kernel
    have := Rat.mul_pos this hwy
    grind
  grind

end SwmmDynwave
