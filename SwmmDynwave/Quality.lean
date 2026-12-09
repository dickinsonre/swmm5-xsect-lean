import SwmmDynwave.GWater
/-!
# Stage 5a: water quality routing and washoff (qualrout.c, landuse.c)

Transcribed over exact rationals:

| Lean            | C (tag v5.2.4)                                   |
|-----------------|--------------------------------------------------|
| `mixedQual`     | qualrout.c `getMixedQual`                        |
| `reactedQual`   | qualrout.c `getReactedQual`: (new conc, mass rate booked as reacted) |
| `washoffCap`    | landuse.c `landuse_getWashoffLoad`, the cap and buildup update |
-/
namespace SwmmDynwave

/-- `getMixedQual`. `ZERO` is consts.h `ZERO` (1e-10). -/
def mixedQual (c v1 wIn qIn tStep : Rat) : Rat :=
  if qIn ≤ ZERO_R then c
  else
    let vIn := qIn * tStep
    let cIn := wIn * tStep / vIn
    let cMax := rmax c cIn
    let c1 := (c * v1 + wIn * tStep) / (v1 + vIn)
    rmax (rmin c1 cMax) 0

/-- `getReactedQual`: (new concentration, mass rate booked to `massbal_addReactedMass`). -/
def reactedQual (kDecay c v1 tStep : Rat) : Rat × Rat :=
  if kDecay = 0 then (c, 0)
  else
    let c2 := rmax (c * (1 - kDecay * tStep)) 0
    (c2, (c - c2) * v1 / tStep)

theorem rat_le_of_mul_le {a c b : Rat} (hb : 0 < b) (h : a * b ≤ c * b) : a ≤ c := by
  by_cases hca : c < a
  · have := Rat.mul_lt_mul_of_pos_right hca hb; grind
  · grind

theorem rat_div_mul_cancel {a b : Rat} (hb : b ≠ 0) : a / b * b = a := by
  rw [Rat.div_def, Rat.mul_assoc, Rat.inv_mul_cancel b hb, Rat.mul_one]

/-- **Mixing is a weighted average.** With a non-negative starting volume the
    mixed concentration lies between the old concentration and the inflow's,
    so `getMixedQual`'s `MIN(c, cMax)` and `MAX(c, 0)` never change it (for
    non-negative concentrations), and the mass of old water plus inflow is
    exactly carried by the volume `v1 + qIn*tStep`. -/
theorem mixedQual_average (c v1 wIn qIn tStep : Rat)
    (hq : ZERO_R < qIn) (ht : 0 < tStep) (hv : 0 ≤ v1) (hc : 0 ≤ c) (hw : 0 ≤ wIn) :
    mixedQual c v1 wIn qIn tStep = (c * v1 + wIn * tStep) / (v1 + qIn * tStep) ∧
    mixedQual c v1 wIn qIn tStep * (v1 + qIn * tStep) = c * v1 + wIn * tStep := by
  have hq0 : 0 < qIn := by unfold ZERO_R at hq; grind
  have hvin : 0 < qIn * tStep := Rat.mul_pos hq0 ht
  have hden : 0 < v1 + qIn * tStep := by grind
  have hcin : wIn * tStep / (qIn * tStep) * (qIn * tStep) = wIn * tStep :=
    rat_div_mul_cancel (by grind)
  generalize hcI : wIn * tStep / (qIn * tStep) = cIn at hcin
  have hcin0 : 0 ≤ cIn := by rw [← hcI]; exact rat_div_nonneg (Rat.mul_nonneg hw (Rat.le_of_lt ht)) (Rat.le_of_lt hvin)
  have hmix : (c * v1 + wIn * tStep) / (v1 + qIn * tStep) * (v1 + qIn * tStep) = c * v1 + wIn * tStep :=
    rat_div_mul_cancel (by grind)
  generalize hm : (c * v1 + wIn * tStep) / (v1 + qIn * tStep) = m at hmix
  -- m is a weighted average of c and cIn
  have hle : m ≤ rmax c cIn := by
    have : m * (v1 + qIn * tStep) ≤ rmax c cIn * (v1 + qIn * tStep) := by
      have h1 : c * v1 ≤ rmax c cIn * v1 := Rat.mul_le_mul_of_nonneg_right (by unfold rmax; split <;> grind) hv
      have h2 : cIn * (qIn * tStep) ≤ rmax c cIn * (qIn * tStep) :=
        Rat.mul_le_mul_of_nonneg_right (by unfold rmax; split <;> grind) (Rat.le_of_lt hvin)
      grind
    exact rat_le_of_mul_le hden this
  have hge : 0 ≤ m := by
    have : 0 * (v1 + qIn * tStep) ≤ m * (v1 + qIn * tStep) := by
      have := Rat.mul_nonneg hc hv; have := Rat.mul_nonneg hcin0 (Rat.le_of_lt hvin); grind
    exact rat_le_of_mul_le hden this
  have hval : mixedQual c v1 wIn qIn tStep = m := by
    unfold mixedQual; rw [if_neg (by grind)]; dsimp only
    rw [hcI, hm]; unfold rmax at hle; unfold rmin rmax; (repeat' split) <;> grind
  refine ⟨by rw [hval], by rw [hval]; exact hmix⟩

/-- **Decay books exactly what it removes**: the concentration lost times the
    starting volume equals the reacted mass booked over the step. -/
theorem reactedQual_books (kDecay c v1 tStep : Rat) (ht : 0 < tStep) :
    let o := reactedQual kDecay c v1 tStep
    o.2 * tStep = (c - o.1) * v1 := by
  intro o; simp only [o, reactedQual]
  split
  · grind
  · dsimp only; exact rat_div_mul_cancel (by grind)

/-- `landuse_getWashoffLoad`'s cap: (load, buildup left, load booked as
    buildup loading). `hasBuildup` is `buildupFunc.funcType != NO_BUILDUP`. -/
def washoffCap (hasBuildup : Bool) (buildup load : Rat) : Rat × Rat × Rat :=
  if hasBuildup ∨ buildup > load then
    let w := rmin load buildup
    (w, buildup - w, 0)
  else (load, 0, load)

/-- **Washoff never takes more than the buildup when there is a buildup
    function**, the buildup never goes negative, and nothing is lost: what
    leaves plus what stays is what was there. -/
theorem washoffCap_conserves (buildup load : Rat) (hb : 0 ≤ buildup) (hl : 0 ≤ load) :
    let o := washoffCap true buildup load
    o.1 ≤ buildup ∧ 0 ≤ o.2.1 ∧ o.1 + o.2.1 = buildup ∧ 0 ≤ o.1 := by
  intro o; simp only [o, washoffCap]
  unfold rmin; split <;> grind

end SwmmDynwave
