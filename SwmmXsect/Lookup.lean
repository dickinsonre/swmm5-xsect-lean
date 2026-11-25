import SwmmXsect.Data
/-!
# The low-end quadratic in `lookup()`

For the first two table segments (`i < 2`) `lookup()` adds a quadratic
correction to the linear interpolation. Written in the segment's local
coordinate `s = (x - x0)/δ ∈ [0,1]` the interpolant is

  q(s) = t_i + s·d + s(s-1)·c,  d = t_{i+1} - t_i,  c = t_i/2 - t_{i+1} + t_{i+2}/2.

## General lemma (proved for all rationals)
If both end slopes `d - c` and `d + c` are ≥ 0, then `q` is monotone on the segment.
-/
namespace SwmmXsect

/-- Local form of the segment interpolant. -/
def segQ (a d c s : Rat) : Rat := a + s * d + s * (s - 1) * c

theorem segQ_mono (a d c s r : Rat) (h1 : 0 ≤ d - c) (h2 : 0 ≤ d + c)
    (hs : 0 ≤ s) (hsr : s ≤ r) (hr : r ≤ 1) : segQ a d c s ≤ segQ a d c r := by
  unfold segQ
  -- 2(q(r) - q(s)) = (r - s) * ((2 - r - s)(d - c) + (r + s)(d + c))
  have hl  : 0 ≤ (2 - r - s) * (d - c) := Rat.mul_nonneg (by grind) h1
  have hl' : 0 ≤ (r + s) * (d + c) := Rat.mul_nonneg (by grind) h2
  have hp  : 0 ≤ (r - s) * ((2 - r - s) * (d - c) + (r + s) * (d + c)) :=
    Rat.mul_nonneg (by grind) (by grind)
  grind

/-- The left-end condition is also necessary: if `d - c < 0`, every `s > 0` with
    `s·c < c - d` (a nonempty interval starting at 0) gives a value below `q(0)`. -/
theorem segQ_dips (a d c s : Rat) (hs : 0 < s) (hsc : s * c < c - d) :
    segQ a d c s < segQ a d c 0 := by
  unfold segQ
  have hp : 0 < s * (c - d - s * c) := Rat.mul_pos hs (by grind)
  grind

/-! ## Data: which tables satisfy the slope conditions on segments 0 and 1 -/

theorem lowEnd_A_Circ : LowEndOK A_Circ := by decide +kernel
theorem lowEnd_Y_Circ : LowEndOK Y_Circ := by decide +kernel
theorem lowEnd_S_Circ : LowEndOK S_Circ := by decide +kernel
theorem lowEnd_R_Circ : LowEndOK R_Circ := by decide +kernel
theorem lowEnd_A_Egg : LowEndOK A_Egg := by decide +kernel
theorem lowEnd_Y_Egg : LowEndOK Y_Egg := by decide +kernel
theorem lowEnd_R_Egg : LowEndOK R_Egg := by decide +kernel
theorem lowEnd_A_Horseshoe : LowEndOK A_Horseshoe := by decide +kernel
theorem lowEnd_Y_Horseshoe : LowEndOK Y_Horseshoe := by decide +kernel
theorem lowEnd_S_Horseshoe : LowEndOK S_Horseshoe := by decide +kernel
theorem lowEnd_R_Horseshoe : LowEndOK R_Horseshoe := by decide +kernel
theorem lowEnd_Y_Gothic : LowEndOK Y_Gothic := by decide +kernel
theorem lowEnd_S_Gothic : LowEndOK S_Gothic := by decide +kernel
theorem lowEnd_Y_Catenary : LowEndOK Y_Catenary := by decide +kernel
theorem lowEnd_S_Catenary : LowEndOK S_Catenary := by decide +kernel
theorem lowEnd_Y_SemiEllip : LowEndOK Y_SemiEllip := by decide +kernel
theorem lowEnd_S_SemiEllip : LowEndOK S_SemiEllip := by decide +kernel
theorem lowEnd_A_Baskethandle : LowEndOK A_Baskethandle := by decide +kernel
theorem lowEnd_Y_BasketHandle : LowEndOK Y_BasketHandle := by decide +kernel
theorem lowEnd_S_BasketHandle : LowEndOK S_BasketHandle := by decide +kernel
theorem lowEnd_R_Baskethandle : LowEndOK R_Baskethandle := by decide +kernel
theorem lowEnd_Y_SemiCirc : LowEndOK Y_SemiCirc := by decide +kernel
theorem lowEnd_S_SemiCirc : LowEndOK S_SemiCirc := by decide +kernel
theorem lowEnd_A_HorizEllipse : LowEndOK A_HorizEllipse := by decide +kernel
theorem lowEnd_R_HorizEllipse : LowEndOK R_HorizEllipse := by decide +kernel
theorem lowEnd_A_VertEllipse : LowEndOK A_VertEllipse := by decide +kernel
theorem lowEnd_R_VertEllipse : LowEndOK R_VertEllipse := by decide +kernel
theorem lowEnd_A_Arch : LowEndOK A_Arch := by decide +kernel
theorem lowEnd_R_Arch : LowEndOK R_Arch := by decide +kernel

/-- The one failure: egg-shaped section factor, segment 0, left slope = -0.000755. -/
theorem lowEnd_S_Egg_fails : (quadEndSlopes S_Egg 0).1 = -151/200000 := by decide +kernel
theorem not_lowEnd_S_Egg : ¬ LowEndOK S_Egg := by decide +kernel

/-! ## Consequence in the code itself

On the transcribed `lookup` (Defs.lean), `xsect_getSofA` for EGGSHAPED goes *down*
as area goes up, and jumps at `A/Afull = 151/37050 ≈ 0.004076`: below it the code
uses the linear value (the quadratic is ≤ 0 there); just above it, the quadratic. -/

/-- Monotonicity fails: more area, less section factor. -/
theorem egg_getSofA_not_monotone :
    lookup S_Egg (4/1000) > lookup S_Egg (5/1000) := by decide +kernel

/-- The jump: just left of 151/37050 the value is 8909/14820000 ≈ 0.000601;
    at a point just right of it the value is below 10^-9. -/
theorem egg_getSofA_jump :
    lookup S_Egg (151/37050) = 8909/14820000 ∧
    lookup S_Egg (151/37050 + 1/1000000000) < 1/1000000000 := by decide +kernel

end SwmmXsect
