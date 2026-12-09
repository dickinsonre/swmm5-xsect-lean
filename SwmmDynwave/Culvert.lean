import SwmmDynwave.Regulators
/-!
# Stage 6b: culvert inlet control (culvert.c)

Transcribed over exact rationals: the slope term `scf` set in
`culvert_getInflow` and the submerged equation `getSubmergedFlow`. `sqrt` is a
parameter. FHWA HDS-5 writes the submerged equation as
`HW/D = c (Q / A D^0.5)^2 + Y - 0.5 S`, with `+0.7 S` in place of `-0.5 S` for
mitered inlets; SWMM moves the term to the other side as `scf`, so HDS-5's
mitered value is `scf = -0.7 S`.
-/
namespace SwmmDynwave

/-- `culvert_getInflow`'s slope term; `mitered` is codes 5, 37 and 46. -/
def culvertScf (mitered : Bool) (slope : Rat) : Rat :=
  if mitered then -7 * slope else slope / 2

/-- HDS-5's slope term in the same convention. -/
def hds5Scf (mitered : Bool) (slope : Rat) : Rat :=
  if mitered then -(7/10) * slope else slope / 2

/-- `getSubmergedFlow`: `ad = A * sqrt(D)`. -/
def submergedFlow (sqrt : Rat → Rat) (ad yFull c y scf h : Rat) : Rat :=
  let arg := (h / yFull - y + scf) / c
  if arg ≤ 0 then 10000000000 else sqrt arg * ad

/-- **For mitered inlets SWMM's slope term is ten times HDS-5's.** -/
theorem culvertScf_mitered (slope : Rat) :
    culvertScf true slope = 10 * hds5Scf true slope := by
  unfold culvertScf hds5Scf; simp only [if_true]; grind

/-- **So a mitered culvert needs `6.3 S D` more headwater for the same flow.**
    The submerged flow at headwater `h + 6.3 S D` with SWMM's term equals the
    flow at `h` with HDS-5's, for any `sqrt`. -/
theorem submerged_mitered_shift (sqrt : Rat → Rat) (ad yFull c y slope h : Rat) (hD : yFull ≠ 0) :
    submergedFlow sqrt ad yFull c y (culvertScf true slope) (h + 63/10 * slope * yFull) =
    submergedFlow sqrt ad yFull c y (hds5Scf true slope) h := by
  unfold submergedFlow culvertScf hds5Scf; simp only [if_true]
  have e : (h + 63/10 * slope * yFull) / yFull = h / yFull + 63/10 * slope := by
    have hi : yFull * yFull⁻¹ = 1 := Rat.mul_inv_cancel _ hD
    rw [Rat.div_def, Rat.div_def, Rat.add_mul]; grind
  rw [e]
  have e2 : h / yFull + 63/10 * slope - y + -7 * slope = h / yFull - y + -(7/10) * slope := by grind
  rw [e2]

end SwmmDynwave
