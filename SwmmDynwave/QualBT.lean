/-
  Buildup (landuse.c) and concentration-type treatment (treatmnt.c).

  Buildup: each step SWMM converts the current buildup back to the days it
  would take to grow (landuse_getBuildupDays), adds the step, and converts
  forward again (landuse_getBuildupMass). For saturation buildup
  B(t) = c0 t / (c2 + t) and its inverse t(B) = B c2 / (c0 - B), the round
  trip is exact (`sat_roundtrip`), so the buildup never depends on the dry
  step (`sat_two_steps`).

  Finding 30: a concentration-type expression (C = ...) is applied to the
  node's mixed concentration at every routing step (treatmnt.c):
        cOut = (1.0 - R[p]) * Node[j].newQual[p];
  At a storage unit the mixed concentration is (c V + cin Q dt)/(V + Q dt),
  so a steady state solves c (V + Q dt - r V) = r cin Q dt (`concen_steady`):
  it depends on Q dt, and goes to 0 as the step shrinks, instead of r cin.
-/
namespace SwmmDynwave.QualBT

def satMass (c0 c2 t : Rat) : Rat := c0 * t / (c2 + t)
def satDays (c0 c2 b : Rat) : Rat := b * c2 / (c0 - b)

theorem sat_roundtrip (c0 c2 t : Rat) (h0 : 0 < c0) (h2 : 0 < c2) (ht : 0 ≤ t) :
    satDays c0 c2 (satMass c0 c2 t) = t := by
  unfold satDays satMass
  have hs : c2 + t ≠ 0 := by grind
  have hd : c0 - c0 * t / (c2 + t) = c0 * c2 / (c2 + t) := by
    rw [Rat.div_def, Rat.div_def]
    have : (c2 + t) * (c2 + t)⁻¹ = 1 := Rat.mul_inv_cancel _ hs
    grind
  rw [hd]
  have hc : c0 * c2 ≠ 0 := by
    have := Rat.mul_pos h0 h2; grind
  have hi : (c2 + t) * (c2 + t)⁻¹ = 1 := Rat.mul_inv_cancel _ hs
  have hj : (c0 * c2) * (c0 * c2)⁻¹ = 1 := Rat.mul_inv_cancel _ hc
  simp only [Rat.div_def]
  rw [Rat.inv_mul_rev, Rat.inv_mul_rev, Rat.inv_inv]
  have h0' : c0 * c0⁻¹ = 1 := Rat.mul_inv_cancel _ (by grind)
  have h2' : c2 * c2⁻¹ = 1 := Rat.mul_inv_cancel _ (by grind)
  grind

/-- Two half steps give the same buildup as one whole step. -/
theorem sat_two_steps (c0 c2 t1 t2 : Rat) (h0 : 0 < c0) (h2 : 0 < c2) (h1 : 0 ≤ t1) :
    satMass c0 c2 (satDays c0 c2 (satMass c0 c2 t1) + t2) = satMass c0 c2 (t1 + t2) := by
  rw [sat_roundtrip c0 c2 t1 h0 h2 h1]

/-- One routing step of concentration-type treatment at a storage unit. -/
def concenStep (r vol qdt cin c : Rat) : Rat := r * (c * vol + cin * qdt) / (vol + qdt)

theorem concen_steady (r vol qdt cin c : Rat) (hv : vol + qdt ≠ 0) (h : concenStep r vol qdt cin c = c) :
    c * (vol + qdt - r * vol) = r * cin * qdt := by
  unfold concenStep at h
  have hi : (vol + qdt) * (vol + qdt)⁻¹ = 1 := Rat.mul_inv_cancel _ hv
  rw [Rat.div_def] at h
  have e : r * (c * vol + cin * qdt) * (vol + qdt)⁻¹ * (vol + qdt) = c * (vol + qdt) := by rw [h]
  grind

/-- The test deck at its end state: C = 0.25 TSS, 100 mg/L in at 0.2 m3/s, 456 m3 in the
    pond, 5 s step (Q dt = 1 m3). The steady concentration is 25/343 = 0.0729 mg/L (engine
    0.073); at a 30 s step (Q dt = 6 m3) it is 25/58 = 0.431 mg/L (engine 0.431);
    25 mg/L is what the expression asks for. -/
theorem concen_example :
    concenStep (1/4) 456 1 100 (25/343) = 25/343 ∧ concenStep (1/4) 456 6 100 (25/58) = 25/58 := by
  decide +kernel

end SwmmDynwave.QualBT
