/-!
# Analytic shapes: area is strictly increasing in depth

Each `getAofY` is transcribed from xsect.c. The hypotheses are exactly the input
checks `xsect_setParams` performs for that shape, so each theorem says
"whatever SWMM accepts is monotone". Proved for all rationals.
-/
namespace SwmmXsect

/-! ## Rectangular (open and closed): `A = y * wMax`, setParams requires `wMax > 0`. -/
def rectA (wMax y : Rat) : Rat := y * wMax

theorem rect_strictMono (wMax y1 y2 : Rat) (hw : 0 < wMax) (h : y1 < y2) :
    rectA wMax y1 < rectA wMax y2 := by
  unfold rectA
  have : 0 < (y2 - y1) * wMax := Rat.mul_pos (by grind) hw
  grind

/-! ## Triangular: `A = y² sBot` (xsect.c `triang_getAofY`); setParams requires `wMax > 0`,
so `sBot = wMax / yFull / 2 > 0`. -/
def triA (sBot y : Rat) : Rat := y * y * sBot

theorem tri_strictMono (sBot y1 y2 : Rat) (hs : 0 < sBot) (h0 : 0 ≤ y1) (h : y1 < y2) :
    triA sBot y1 < triA sBot y2 := by
  unfold triA
  have : 0 < ((y2 - y1) * (y2 + y1)) * sBot := Rat.mul_pos (Rat.mul_pos (by grind) (by grind)) hs
  grind

/-! ## Trapezoidal: `A = (yBot + sBot*y) * y` with bottom width `yBot` and mean side
slope `sBot = (p2 + p3)/2`. setParams rejects `p1 < 0`, `p2 < 0`, `p3 < 0`, and
`yBot = 0 ∧ sBot = 0`. -/
def trapA (yBot sBot y : Rat) : Rat := (yBot + sBot * y) * y

theorem trap_strictMono (yBot sBot y1 y2 : Rat) (hb : 0 ≤ yBot) (hs : 0 ≤ sBot)
    (hnz : ¬ (yBot = 0 ∧ sBot = 0)) (h0 : 0 ≤ y1) (h : y1 < y2) :
    trapA yBot sBot y1 < trapA yBot sBot y2 := by
  unfold trapA
  -- A(y2) - A(y1) = (y2 - y1) * (yBot + sBot*(y1 + y2))
  have hk : 0 < yBot + sBot * (y1 + y2) := by
    by_cases hb0 : yBot = 0
    · have : 0 < sBot := by grind
      have : 0 < sBot * (y1 + y2) := Rat.mul_pos this (by grind)
      grind
    · have : 0 ≤ sBot * (y1 + y2) := Rat.mul_nonneg hs (by grind)
      grind
  have : 0 < (y2 - y1) * (yBot + sBot * (y1 + y2)) := Rat.mul_pos (by grind) hk
  grind

/-- Why SWMM rejects `yBot = 0 ∧ sBot = 0`: the area is then 0 at every depth. -/
theorem trap_degenerate (y : Rat) : trapA 0 0 y = 0 := by unfold trapA; grind

/-! ## Rectangular-triangular (RECT_TRIANG)

xsect.c sets, from top width `wMax > 0` and triangle height `yBot > 0`:
  `sBot = wMax / yBot / 2`, `aBot = yBot * wMax / 2`,
  `aFull = wMax * (yFull - yBot / 2)`,
and `rect_triang_getAofY` returns `y² sBot` for `y ≤ yBot`, else `aBot + (y - yBot) wMax`. -/

def rtSBot (wMax yBot : Rat) : Rat := wMax / yBot / 2
def rtA (wMax yBot y : Rat) : Rat :=
  if y ≤ yBot then y * y * rtSBot wMax yBot else yBot * wMax / 2 + (y - yBot) * wMax
def rtAFullFormula (wMax yBot yFull : Rat) : Rat := wMax * (yFull - yBot / 2)

/-- Key identity: `2 · sBot · yBot = wMax`. -/
theorem rt_sBot_spec (wMax yBot : Rat) (hy : 0 < yBot) :
    2 * rtSBot wMax yBot * yBot = wMax := by
  unfold rtSBot
  have h1 : wMax / yBot / 2 * 2 = wMax / yBot := Rat.div_mul_cancel (by decide)
  have h2 : wMax / yBot * yBot = wMax := Rat.div_mul_cancel (by grind)
  grind

theorem rt_sBot_pos (wMax yBot : Rat) (hw : 0 < wMax) (hy : 0 < yBot) : 0 < rtSBot wMax yBot := by
  have h := rt_sBot_spec wMax yBot hy
  by_cases hs : 0 < rtSBot wMax yBot
  · exact hs
  · have : 2 * rtSBot wMax yBot * yBot ≤ 0 := by
      have : 0 ≤ (-(rtSBot wMax yBot)) * yBot := Rat.mul_nonneg (by grind) (by grind)
      grind
    grind

/-- The two pieces meet: at `y = yBot` the triangle formula equals `aBot`. -/
theorem rt_continuous_at_yBot (wMax yBot : Rat) (hy : 0 < yBot) :
    yBot * yBot * rtSBot wMax yBot = yBot * wMax / 2 := by
  have h := rt_sBot_spec wMax yBot hy
  have e : yBot * wMax / 2 * 2 = yBot * wMax := Rat.div_mul_cancel (by decide)
  grind

theorem rt_strictMono (wMax yBot y1 y2 : Rat) (hw : 0 < wMax) (hy : 0 < yBot)
    (h0 : 0 ≤ y1) (h : y1 < y2) : rtA wMax yBot y1 < rtA wMax yBot y2 := by
  have hs := rt_sBot_pos wMax yBot hw hy
  have hc := rt_continuous_at_yBot wMax yBot hy
  unfold rtA
  by_cases h1 : y1 ≤ yBot <;> by_cases h2 : y2 ≤ yBot <;> simp only [h1, h2, if_true, if_false]
  · exact tri_strictMono _ y1 y2 hs h0 h
  · -- y1 ≤ yBot < y2
    have a : y1 * y1 * rtSBot wMax yBot ≤ yBot * yBot * rtSBot wMax yBot := by
      have : 0 ≤ ((yBot - y1) * (yBot + y1)) * rtSBot wMax yBot :=
        Rat.mul_nonneg (Rat.mul_nonneg (by grind) (by grind)) (by grind)
      grind
    have b : 0 < (y2 - yBot) * wMax := Rat.mul_pos (by grind) hw
    grind
  · grind
  · have : 0 < (y2 - y1) * wMax := Rat.mul_pos (by grind) hw
    grind

/-- **Finding.** `aFull` from the closed-form formula equals the area the code itself
computes at full depth only when the triangle fits inside the section. -/
theorem rt_aFull_consistent (wMax yBot yFull : Rat) (hy : 0 < yBot) (hf : yBot ≤ yFull) :
    rtAFullFormula wMax yBot yFull = rtA wMax yBot yFull := by
  unfold rtAFullFormula rtA
  by_cases h : yFull ≤ yBot
  · have : yFull = yBot := by grind
    subst this
    simp only [h, if_true]
    have hc := rt_continuous_at_yBot wMax yFull hy
    have e : yFull / 2 * 2 = yFull := Rat.div_mul_cancel (by decide)
    have e2 : yFull * wMax / 2 * 2 = yFull * wMax := Rat.div_mul_cancel (by decide)
    grind
  · simp only [h, if_false]
    have e : yBot / 2 * 2 = yBot := Rat.div_mul_cancel (by decide)
    have e2 : yBot * wMax / 2 * 2 = yBot * wMax := Rat.div_mul_cancel (by decide)
    grind

/-- **Finding.** When the triangle is taller than the section (`yFull < yBot`), which
setParams does not reject, the formula gives too small an `aFull`:
`A(yFull) - aFull = sBot · (yBot - yFull)²  > 0`. -/
theorem rt_aFull_too_small (wMax yBot yFull : Rat) (hw : 0 < wMax) (hy : 0 < yBot)
    (hlt : yFull < yBot) :
    rtA wMax yBot yFull - rtAFullFormula wMax yBot yFull
      = rtSBot wMax yBot * ((yBot - yFull) * (yBot - yFull)) ∧
    rtAFullFormula wMax yBot yFull < rtA wMax yBot yFull := by
  have hs := rt_sBot_pos wMax yBot hw hy
  have hk := rt_sBot_spec wMax yBot hy
  have e : yBot / 2 * 2 = yBot := Rat.div_mul_cancel (by decide)
  have hle : yFull ≤ yBot := by grind
  unfold rtAFullFormula rtA
  simp only [hle, if_true]
  have eq : yFull * yFull * rtSBot wMax yBot - wMax * (yFull - yBot / 2)
      = rtSBot wMax yBot * ((yBot - yFull) * (yBot - yFull)) := by
    have : wMax = 2 * rtSBot wMax yBot * yBot := hk.symm
    rw [this]; grind
  refine ⟨eq, ?_⟩
  have : 0 < rtSBot wMax yBot * ((yBot - yFull) * (yBot - yFull)) :=
    Rat.mul_pos hs (Rat.mul_pos (by grind) (by grind))
  grind

/-- The engine run that matches: `yFull = 1 ft, wMax = 2 ft, yBot = 1.5 ft`.
SWMM 5.2.4 reports Full Area 0.50 ft²; the code's own area at full depth is 2/3 ft². -/
theorem rt_engine_case :
    rtAFullFormula 2 (3/2) 1 = 1/2 ∧ rtA 2 (3/2) 1 = 2/3 := by
  unfold rtAFullFormula rtA rtSBot; decide +kernel

/-- And ERROR 119 only appears once the formula reaches zero, at `yBot = 2·yFull`. -/
theorem rt_aFull_zero_at_twice (wMax yFull : Rat) : rtAFullFormula wMax (2 * yFull) yFull = 0 := by
  unfold rtAFullFormula
  have e : 2 * yFull / 2 * 2 = 2 * yFull := Rat.div_mul_cancel (by decide)
  grind

end SwmmXsect
