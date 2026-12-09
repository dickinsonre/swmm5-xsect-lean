/-
  Finding 28 (EPA SWMM 5.2.4, kinwave.c 106-153).

  kinwave_execute solves the normalised continuity equation with the
  inflow qin as it arrives, and only afterwards caps the inflow it books:
        112  if ( qin >= 1.0 ) ain = 1.0;
        153  if ( qin > 1.0 ) qin = 1.0;
  flowrout.c floods the excess at the upstream node, so above full flow
  the excess is both flooded and passed down the conduit.

  At a steady state (areas unchanged from the last step) the solved
  equation reduces to  q2 + (1 - WX)/WX (q2 - q1) - qin + q3/WX = 0,
  with q1 the inflow booked last step.  `kw_steady_outflow` solves it;
  `kw_steady_excess` shows that with q1 capped at 1 the conduit puts out
  WX (qin - 1) more than it books in.  With WX = 0.6 and qin = 1.0575
  that is 1.0345, the engine's 1.0344 at the egg conduit of the test deck.
-/
namespace SwmmDynwave.KwCapacity

/-- The steady-state residual of the KW continuity equation, kinwave.c 128-136 with a = a1 = a2, ain = a1. -/
def steadyRes (wx q1 q2 qin q3 : Rat) : Rat := q2 + (1 - wx) / wx * (q2 - q1) - qin + q3 / wx

theorem kw_steady_outflow (wx q1 q2 qin q3 : Rat) (hw : wx ≠ 0) (h : steadyRes wx q1 q2 qin q3 = 0) :
    q2 = wx * qin + (1 - wx) * q1 - q3 := by
  unfold steadyRes at h
  have hi : wx * wx⁻¹ = 1 := Rat.mul_inv_cancel _ hw
  simp only [Rat.div_def] at h
  have e : wx * (q2 + (1 - wx) * wx⁻¹ * (q2 - q1) - qin + q3 * wx⁻¹) = 0 := by rw [h]; grind
  grind

/-- Booked inflow 1 (capped), actual inflow qin, no losses: the outflow is 1 + WX (qin - 1). -/
theorem kw_steady_excess (wx q2 qin : Rat) (hw : wx ≠ 0) (h : steadyRes wx 1 q2 qin 0 = 0) :
    q2 - 1 = wx * (qin - 1) := by
  have := kw_steady_outflow wx 1 q2 qin 0 hw h
  grind

/-- Capping qin before the solve, as the fix does, makes the steady outflow equal the booked inflow. -/
theorem kw_steady_capped (wx q2 : Rat) (hw : wx ≠ 0) (h : steadyRes wx 1 q2 1 0 = 0) : q2 = 1 := by
  have := kw_steady_excess wx q2 1 hw h
  grind

theorem kw_engine_example : 6/10 * (10575/10000) + (1 - 6/10) * 1 = 20689/20000 := by decide +kernel

end SwmmDynwave.KwCapacity
