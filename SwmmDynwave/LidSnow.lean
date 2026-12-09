import SwmmDynwave.Quality
/-!
# Stage 5b: LID rooftop disconnection (lidproc.c) and snowmelt (snow.c)

Transcribed over exact rationals:

| Lean               | C (tag v5.2.4)                                      |
|--------------------|-----------------------------------------------------|
| `overflowRate`     | lidproc.c `getSurfaceOverflowRate`                  |
| `roofFlux`         | lidproc.c `roofFluxRates`                           |
| `reduceCold`       | snow.c `reduceColdContent`                          |
| `routeMelt`        | snow.c `routeSnowmelt`                              |

`getSurfaceOutflowRate` (Manning flow off the surface) is a parameter `outflowRate`.
`SurfaceOutflow` is a file-level variable in lidproc.c that `roofFluxRates`
reads and writes; it is an input and an output here. `lidproc_getOutflow`
sets it to 0 before the solver calls `roofFluxRates`.
-/
namespace SwmmDynwave

/-- `getSurfaceOverflowRate`: (rate, depth after). -/
def overflowRate (thickness voidFrac tstep depth : Rat) : Rat × Rat :=
  let delta := depth - thickness
  if delta ≤ 0 then (0, depth) else (delta * voidFrac / tstep, thickness)

structure RoofOut where
  surfaceOutflow : Rat
  storageDrain : Rat
  fSurf : Rat

/-- `roofFluxRates` (evaporation given). `drainCap` is `drain.coeff / UCF(RAINFALL)`. -/
def roofFlux (outflowRate : Rat → Rat) (alpha thickness voidFrac tstep drainCap : Rat)
    (surfaceOutflowIn inflow evap depth : Rat) : RoofOut :=
  let so0 :=
    if alpha > 0 then outflowRate depth
    else
      let _discarded := overflowRate thickness voidFrac tstep depth   -- result not used, as in the C
      surfaceOutflowIn
  let drain := rmin drainCap so0
  let so := so0 - drain
  { surfaceOutflow := so, storageDrain := drain, fSurf := inflow - evap - drain - so }

/-- **With surface roughness 0 the roof keeps every drop.** `alpha` is 0 when
    the roughness is 0 (lid.c 1053); `roofFluxRates` then computes the overflow
    rate and throws it away, so the drain and the surface outflow stay at the 0
    `lidproc_getOutflow` starts them at, and the roof's storage rate is inflow
    less evaporation, at any depth. `canOverflow` is FALSE for rooftop
    disconnection (lid.c 1084), so `lidproc_getOutflow` does not add the
    overflow afterwards either (unless the LID's width is 0). -/
theorem roofFlux_no_roughness (outflowRate : Rat → Rat) (thickness voidFrac tstep drainCap inflow evap depth : Rat)
    (hcap : 0 ≤ drainCap) :
    let o := roofFlux outflowRate 0 thickness voidFrac tstep drainCap 0 inflow evap depth
    o.storageDrain = 0 ∧ o.surfaceOutflow = 0 ∧ o.fSurf = inflow - evap := by
  intro o; simp only [o, roofFlux]
  rw [if_neg (by decide)]
  unfold rmin; split <;> grind

/-- With roughness above 0 the drain takes up to its capacity of the surface
    outflow, never more, and drain plus outflow is the outflow it started from. -/
theorem roofFlux_drain_split (outflowRate : Rat → Rat) (alpha thickness voidFrac tstep drainCap s inflow evap depth : Rat)
    (ha : alpha > 0) :
    let o := roofFlux outflowRate alpha thickness voidFrac tstep drainCap s inflow evap depth
    o.storageDrain ≤ drainCap ∧ o.storageDrain + o.surfaceOutflow = outflowRate depth := by
  intro o; simp only [o, roofFlux, if_pos ha]
  unfold rmin; split <;> grind

/-! ## Bio-retention cell, both layers full -/

/-- The branch of `biocellFluxRates` taken when the soil is saturated and the
    storage layer full: (soil percolation, storage exfiltration, storage drain,
    surface infiltration). -/
def biocellFull (soilPerc exfil drain surfInfil : Rat) : Rat × Rat × Rat × Rat :=
  let maxRate := exfil + drain
  if soilPerc < maxRate then
    let m := soilPerc
    let p : Rat × Rat := if m > exfil then (exfil, m - exfil) else (m, 0)
    (soilPerc, p.1, p.2, rmin surfInfil m)
  else (maxRate, exfil, drain, rmin surfInfil maxRate)

/-- **With both layers full the cell passes on exactly what enters the
    storage layer**: soil percolation equals exfiltration plus drain flow, and
    surface infiltration is held to that rate. Non-negative rates stay so. -/
theorem biocellFull_balance (soilPerc exfil drain surfInfil : Rat)
    (hp : 0 ≤ soilPerc) (he : 0 ≤ exfil) (hd : 0 ≤ drain) :
    let o := biocellFull soilPerc exfil drain surfInfil
    o.1 = o.2.1 + o.2.2.1 ∧ o.2.2.2 ≤ o.1 ∧ 0 ≤ o.2.1 ∧ 0 ≤ o.2.2.1 := by
  intro o; simp only [o, biocellFull]
  unfold rmin
  (repeat' split) <;> grind

/-! ## Snowmelt -/

/-- `reduceColdContent`: (melt left, cold content left). -/
def reduceCold (cc smelt ccFactor : Rat) : Rat × Rat :=
  if smelt * ccFactor > cc then (smelt - cc / ccFactor, 0) else (0, cc - smelt * ccFactor)

/-- **Cold content is paid for exactly**: the melt that goes into warming the
    pack, `(melt in - melt out) * ccFactor`, is the cold content removed, and
    neither goes negative. -/
theorem reduceCold_balance (cc smelt ccFactor : Rat) (hf : 0 < ccFactor) :
    let o := reduceCold cc smelt ccFactor
    (smelt - o.1) * ccFactor = cc - o.2 ∧ 0 ≤ o.1 ∧ 0 ≤ o.2 := by
  intro o; simp only [o, reduceCold]
  split
  · rename_i h
    have e : cc / ccFactor * ccFactor = cc := rat_div_mul_cancel (by grind)
    refine ⟨by grind, ?_, Rat.le_refl⟩
    have : cc / ccFactor < smelt := by
      apply rat_div_lt hf; grind
    grind
  · refine ⟨by grind, Rat.le_refl, by grind⟩

/-- `routeSnowmelt` for one subarea: (released melt rate, snow left, free water left). -/
def routeMelt (fwfrac wsnow fw smelt asc rainfall tStep : Rat) : Rat × Rat × Rat :=
  let vmelt0 := rmin (smelt * tStep) wsnow
  let w := wsnow - vmelt0
  let f1 := fw + vmelt0 + rainfall * tStep * asc
  let vmelt := rmax (f1 - fwfrac * w) 0
  (vmelt / tStep, w, f1 - vmelt)

/-- **Snowmelt routing conserves water**: snow plus free water plus the rain
    caught equals snow plus free water left plus what is released; snow and
    free water stay non-negative and the release is never negative. -/
theorem routeMelt_conserves (fwfrac wsnow fw smelt asc rainfall tStep : Rat)
    (ht : 0 < tStep) (hw : 0 ≤ wsnow) (hfw : 0 ≤ fw) (hs : 0 ≤ smelt) (hr : 0 ≤ rainfall * tStep * asc)
    (hfr : 0 ≤ fwfrac) :
    let o := routeMelt fwfrac wsnow fw smelt asc rainfall tStep
    wsnow + fw + rainfall * tStep * asc = o.2.1 + o.2.2 + o.1 * tStep ∧
    0 ≤ o.2.1 ∧ 0 ≤ o.2.2 ∧ 0 ≤ o.1 := by
  intro o; simp only [o, routeMelt]
  have hst : 0 ≤ smelt * tStep := Rat.mul_nonneg hs (Rat.le_of_lt ht)
  have hv0 : 0 ≤ rmin (smelt * tStep) wsnow ∧ rmin (smelt * tStep) wsnow ≤ wsnow := by
    unfold rmin; split <;> grind
  generalize rmin (smelt * tStep) wsnow = v0 at hv0 ⊢
  have hw1 : 0 ≤ fwfrac * (wsnow - v0) := Rat.mul_nonneg hfr (by grind)
  have hv : 0 ≤ rmax (fw + v0 + rainfall * tStep * asc - fwfrac * (wsnow - v0)) 0 ∧
      rmax (fw + v0 + rainfall * tStep * asc - fwfrac * (wsnow - v0)) 0 ≤ fw + v0 + rainfall * tStep * asc := by
    unfold rmax; split <;> grind
  generalize rmax (fw + v0 + rainfall * tStep * asc - fwfrac * (wsnow - v0)) 0 = v at hv ⊢
  have e : v / tStep * tStep = v := rat_div_mul_cancel (by grind)
  refine ⟨by grind, by grind, by grind, rat_div_nonneg hv.1 (Rat.le_of_lt ht)⟩

end SwmmDynwave
