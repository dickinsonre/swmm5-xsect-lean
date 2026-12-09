/-
  Finding 32 (EPA SWMM 5.2.4, link.c 1595-1607, and dynwave.c updateNodeFlows).

  A Type 3 pump's dq/dh is the pump curve's slope with its sign reversed,
        // --- compute dQ/dh (slope of pump curve) and
        //     reverse sign since flow decreases with increasing head
        Link[j].dqdh = -table_getSlope(&Curve[m], head) * ...
  and it is added to the sum of dq/dh at both end nodes. Nothing checks
  that the curve falls with head. When it rises, the pump's dq/dh is
  negative and can make a surcharged node's sum negative, which turns the
  node's Newton step (dy = net inflow / sumdqdh) around.
-/
namespace SwmmDynwave.Pump3Slope

/-- The surcharged-node depth step setNodeDepth takes (no relaxation). -/
def surchargeStep (netInflow sumdqdh : Rat) : Rat := netInflow / sumdqdh

/-- With a positive sum the step moves the head the way the net inflow says. -/
theorem step_times (net s : Rat) (hs : s ≠ 0) : surchargeStep net s * s = net := by
  unfold surchargeStep
  have hi : s * s⁻¹ = 1 := Rat.mul_inv_cancel _ hs
  rw [Rat.div_def]; grind

theorem step_follows_inflow (net s : Rat) (hs : 0 < s) (hn : 0 < net) : 0 < surchargeStep net s := by
  have e := step_times net s (by grind)
  by_cases h : 0 < surchargeStep net s
  · exact h
  · have h1 : 0 ≤ -surchargeStep net s := by grind
    have h2 := Rat.mul_nonneg h1 (Rat.le_of_lt hs)
    rw [Rat.neg_mul, e] at h2
    grind

/-- With a negative sum it moves the other way: more water in, lower head. -/
theorem step_reverses (net s : Rat) (hs : s < 0) (hn : 0 < net) : surchargeStep net s < 0 := by
  have e := step_times net s (by grind)
  by_cases h : surchargeStep net s < 0
  · exact h
  · have h1 : 0 ≤ surchargeStep net s := by grind
    have h2 := Rat.mul_nonneg h1 (show (0:Rat) ≤ -s by grind)
    rw [Rat.mul_neg, e] at h2
    grind

/-- OWA extran7_type3_high_pump_rate at node 15009, step 300 (ft2/s): two conduits
    give 2.116 and 2.497; the pump curve rises 200 cfs over 17 ft, so the pump gives
    -200/17. The sum is negative. -/
theorem owa_example : (2116/1000 : Rat) + 2497/1000 + (-(200/17)) < 0 := by decide +kernel

/-- Clamping the pump's term at 0, as the test fix does, keeps the sum positive. -/
theorem clamp_keeps_positive (c pump : Rat) (hc : 0 < c) :
    0 < c + (if pump < 0 then 0 else pump) := by
  split <;> grind

end SwmmDynwave.Pump3Slope
