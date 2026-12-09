import SwmmDynwave.Rdii
/-!
# Stage 4c: groundwater (gwater.c)

Transcribed over exact rationals: the flux routines `getFluxes`,
`getUpperPerc`, `getGWFlow`, `getEvapRates` (no monthly pattern), and the
booking in `updateMassBal`. `exp`, `pow` and the ODE solver
(`odesolve_integrate`) are parameters; the user-supplied flow expressions
are left out. `UCF(LENGTH)` and `UCF(GWFLOW)` are parameters `ucfL`, `ucfQ`.

The point of this file is where the volumes booked to the groundwater mass
balance come from: `gwater_getGroundwater` integrates the two state variables
with the ODE solver, then calls `getFluxes` once more **at the end state** and
books those rates times the step (and, for the lateral flow, the average of
the previous and the new end-of-step rate). The booking never sees what the
ODE solver moved.
-/
namespace SwmmDynwave

structure Aquifer where
  porosity : Rat
  wiltingPoint : Rat
  fieldCapacity : Rat
  conductivity : Rat
  conductSlope : Rat
  tensionSlope : Rat
  upperEvapFrac : Rat
  lowerEvapDepth : Rat
  lowerLossCoeff : Rat

structure GWCtx where
  A : Aquifer
  a1 : Rat
  b1 : Rat
  a2 : Rat
  b2 : Rat
  a3 : Rat
  totalDepth : Rat
  hstar : Rat
  hsw : Rat
  infil : Rat
  maxEvap : Rat
  availEvap : Rat
  maxUpperPerc : Rat
  maxGWFlowPos : Rat
  maxGWFlowNeg : Rat
  tstep : Rat
  ucfL : Rat
  ucfQ : Rat

structure Fluxes where
  upperEvap : Rat
  lowerEvap : Rat
  upperPerc : Rat
  lowerLoss : Rat
  gwFlow : Rat

/-- `getGWFlow`. `pow` is C's `pow`. -/
def gwFlow (pow : Rat → Rat → Rat) (c : GWCtx) (lowerDepth : Rat) : Rat :=
  if lowerDepth ≤ c.hstar then 0
  else
    let t1 := if c.b1 = 0 then c.a1 else c.a1 * pow ((lowerDepth - c.hstar) * c.ucfL) c.b1
    let t2 := if c.b2 = 0 then c.a2
      else if c.hsw > c.hstar then c.a2 * pow ((c.hsw - c.hstar) * c.ucfL) c.b2 else 0
    let t3 := c.a3 * lowerDepth * c.hsw * c.ucfL * c.ucfL
    let q := (t1 - t2 + t3) / c.ucfQ
    if q < 0 ∧ c.a3 ≠ 0 then 0 else q

/-- `getUpperPerc`. `exp` is C's `exp`. -/
def upperPerc (exp : Rat → Rat) (A : Aquifer) (theta upperDepth : Rat) : Rat :=
  if upperDepth ≤ 0 ∨ theta ≤ A.fieldCapacity then 0
  else
    let hydcon := A.conductivity * exp ((theta - A.porosity) * A.conductSlope)
    let dhdz := 1 + A.tensionSlope * 2 * (theta - A.fieldCapacity) / upperDepth
    hydcon * dhdz

/-- `getEvapRates` (no monthly pattern): (upper, lower). -/
def evapRates (c : GWCtx) (theta upperDepth : Rat) : Rat × Rat :=
  if c.infil > 0 then (0, 0)
  else
    let ue := if theta > c.A.wiltingPoint then rmin (c.A.upperEvapFrac * c.maxEvap) c.availEvap else 0
    let le := if c.A.lowerEvapDepth > 0 then
        let lf := rmin (rmax ((c.A.lowerEvapDepth - upperDepth) / c.A.lowerEvapDepth) 0) 1
        rmin (lf * (1 - c.A.upperEvapFrac) * c.maxEvap) (c.availEvap - ue)
      else 0
    (ue, le)

/-- `getFluxes` (no user flow expressions). -/
def getFluxes (exp : Rat → Rat) (pow : Rat → Rat → Rat) (c : GWCtx) (theta lowerDepth0 : Rat) : Fluxes :=
  let lowerDepth := rmin (rmax lowerDepth0 0) c.totalDepth
  let upperDepth := c.totalDepth - lowerDepth
  let ev := evapRates c theta upperDepth
  let up := rmin (upperPerc exp c.A theta upperDepth) c.maxUpperPerc
  let ll := rmin (c.A.lowerLossCoeff * lowerDepth / c.totalDepth) (lowerDepth / c.tstep)
  let q0 := gwFlow pow c lowerDepth
  let q := if q0 ≥ 0 then rmin q0 c.maxGWFlowPos else rmax q0 c.maxGWFlowNeg
  { upperEvap := ev.1, lowerEvap := ev.2, upperPerc := up, lowerLoss := ll, gwFlow := q }

/-- Water held per unit area: upper zone depth times theta, plus the lower
    zone depth times porosity. -/
def gwWater (c : GWCtx) (theta lowerDepth : Rat) : Rat :=
  (c.totalDepth - lowerDepth) * theta + lowerDepth * c.A.porosity

/-- One groundwater step of `gwater_getGroundwater` (no clamping needed when
    the solver stays in bounds): the ODE solver `ode` moves the state, then
    the end-state fluxes are booked as in `updateMassBal`. Returns
    (new theta, new lower depth, new flow, net volume booked per unit area:
    infiltration in, evaporation, deep loss and lateral flow out). -/
def gwStep (exp : Rat → Rat) (pow : Rat → Rat → Rat) (ode : Rat × Rat → Rat × Rat)
    (c : GWCtx) (oldFlow theta lowerDepth : Rat) : Rat × Rat × Rat × Rat :=
  let x := ode (theta, lowerDepth)
  let f := getFluxes exp pow c x.1 x.2
  let booked := (c.infil - f.upperEvap - f.lowerEvap - f.lowerLoss) * c.tstep
    - (oldFlow + f.gwFlow) / 2 * c.tstep
  (x.1, x.2, f.gwFlow, booked)

/-- **The booked volume depends only on where the step ends.** Two steps from
    different starting states that the solver brings to the same end state,
    with the same previous flow, book exactly the same volume. -/
theorem gwStep_booked_end_state (exp : Rat → Rat) (pow : Rat → Rat → Rat)
    (ode ode' : Rat × Rat → Rat × Rat) (c : GWCtx) (oldFlow t0 d0 t0' d0' : Rat)
    (h : ode (t0, d0) = ode' (t0', d0')) :
    (gwStep exp pow ode c oldFlow t0 d0).2.2.2 = (gwStep exp pow ode' c oldFlow t0' d0').2.2.2 := by
  unfold gwStep; rw [h]

/-- **So the groundwater mass balance cannot close in general.** If two steps
    end in the same state from different amounts of stored water, at least one
    of them books a volume different from the change in storage. -/
theorem gwStep_residual (exp : Rat → Rat) (pow : Rat → Rat → Rat)
    (ode ode' : Rat × Rat → Rat × Rat) (c : GWCtx) (oldFlow t0 d0 t0' d0' : Rat)
    (h : ode (t0, d0) = ode' (t0', d0'))
    (hw : gwWater c t0 d0 ≠ gwWater c t0' d0') :
    let s := gwStep exp pow ode c oldFlow t0 d0
    let s' := gwStep exp pow ode' c oldFlow t0' d0'
    s.2.2.2 ≠ gwWater c s.1 s.2.1 - gwWater c t0 d0 ∨
    s'.2.2.2 ≠ gwWater c s'.1 s'.2.1 - gwWater c t0' d0' := by
  intro s s'
  have hb := gwStep_booked_end_state exp pow ode ode' c oldFlow t0 d0 t0' d0' h
  have he1 : s.1 = s'.1 := by simp only [s, s', gwStep, h]
  have he2 : s.2.1 = s'.2.1 := by simp only [s, s', gwStep, h]
  by_cases h1 : s.2.2.2 = gwWater c s.1 s.2.1 - gwWater c t0 d0
  · right; intro h2; apply hw
    rw [he1, he2] at h1; grind
  · exact Or.inl h1

/-- `getFluxes` caps the deep loss at `lowerDepth / tstep`, a depth of water
    equal to the lower zone's full height. The lower zone holds `lowerDepth *
    porosity`, and lowering the water table by `lowerDepth` releases only
    `lowerDepth * (porosity - theta)` (the denominator in `getDxDt`). With
    porosity below 1 the cap is above what is there to lose. -/
theorem lowerLoss_cap_above_storage (lowerDepth porosity theta tstep : Rat)
    (hd : 0 < lowerDepth) (hp : porosity < 1) (ht : 0 ≤ theta) (hs : 0 < tstep) :
    lowerDepth * (porosity - theta) / tstep < lowerDepth / tstep := by
  have h1 : lowerDepth * (porosity - theta) < lowerDepth := by
    have : lowerDepth * (porosity - theta) < lowerDepth * 1 :=
      Rat.mul_lt_mul_of_pos_left (by grind) hd
    grind
  rw [Rat.div_def, Rat.div_def]
  exact Rat.mul_lt_mul_of_pos_right h1 (Rat.inv_pos.mpr hs)

end SwmmDynwave
