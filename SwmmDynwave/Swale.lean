/-
  Finding 33 (EPA SWMM 5.2.4, lidproc.c swaleFluxRates and lidproc_getOutflow).

  A vegetative swale's surface outflow is the Manning flow of the last flux
  evaluation inside modpuls_solve:
        SurfaceOutflow = theLidProc->surface.alpha * flowArea *
                         pow(hydRadius, 2./3.);
  and lidproc_getOutflow returns it as the step's outflow. The solver's
  depth, though, is clipped at 0 and at the swale's height, so the outflow
  need not match the change in storage. Over one step, outflow·dt can be far
  more than the water the swale held plus what came in.

  The test fix sets the outflow to what closes the balance.
-/
namespace SwmmDynwave.Swale

/-- Volume at the end of a step with inflow, losses and outflow rates over dt. -/
def endVol (v0 inflow loss outflow dt : Rat) : Rat := v0 + (inflow - loss - outflow) * dt

/-- The balancing outflow. -/
def closingOutflow (v0 v1 inflow loss dt : Rat) : Rat := inflow - loss + (v0 - v1) / dt

theorem closing_balances (v0 v1 inflow loss dt : Rat) (hdt : dt ≠ 0) :
    endVol v0 inflow loss (closingOutflow v0 v1 inflow loss dt) dt = v1 := by
  unfold endVol closingOutflow
  have hi : dt * dt⁻¹ = 1 := Rat.mul_inv_cancel _ hdt
  rw [Rat.div_def]; grind

/-- The steep swale deck at one 30-minute step: it holds 3 in, takes in 14.3 in/h and
    reports 2,316.2 in/h out, so the step's balance needs a negative end volume; the
    model clips it to 0 and the difference is created. -/
theorem steep_example : endVol 3 (14257/1000) 0 (23162/10) (1/2) < 0 := by decide +kernel

end SwmmDynwave.Swale
