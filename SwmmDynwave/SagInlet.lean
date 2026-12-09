/-
  Finding 31 (EPA SWMM 5.2.4, inlet.c 633-638, inlet_findCapturedFlows).

  An on-sag inlet's capture comes from the water depth at the bypass node
  alone. The limit to the water actually there is applied only when the
  routing is not dynamic wave:
        if (RouteModel != DW && getInletPlacement(inlet, j) == ON_SAG)
  Under dynamic wave the capture is taken off the bypass node as negative
  lateral flow and added to the capture node whatever the node holds; when
  it takes more than is there, the bypass node's depth is clamped at zero
  and the difference is created.
-/
namespace SwmmDynwave.SagInlet

/-- Captured flow: the depth-based capture c, scaled down to what is available
    (inflow + stored / dt) when the limit applies. -/
def sagCapture (limited : Bool) (c avail : Rat) : Rat :=
  if limited ∧ c > avail then avail else c

/-- With the limit, the inlet never takes more than the bypass node has. -/
theorem limited_le (c avail : Rat) : sagCapture true c avail ≤ avail := by
  unfold sagCapture
  by_cases h : c > avail
  · simp [h, Rat.le_refl]
  · simp [h]; grind

/-- Dynamic wave (no limit): a capture of 2 m3/s at a node that holds 1 m3/s of
    inflow and nothing stored creates 1 m3/s. -/
theorem dw_creates : sagCapture false 2 1 - 1 = 1 := by decide +kernel

end SwmmDynwave.SagInlet
