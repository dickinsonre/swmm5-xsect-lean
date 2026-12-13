/-
  Finding 37 (EPA SWMM 5.2.4, dynwave.c getModPumpFlow and node.c node_getMaxOutflow).

  Under dynamic wave a Type 1 pump on a junction is limited by
        return node_getMaxOutflow(j, q, dt);
  and node_getMaxOutflow limits only nodes with a full volume:
        if ( Node[j].fullVolume > 0.0 )
        {
            qMax = Node[j].inflow + Node[j].oldVolume / tStep;
            if ( q > qMax ) q = qMax;
        }
        return MAX(0.0, q);
  A junction with no full volume (maximum depth 0 and no conduit to set it) is never
  limited, so the pump draws its curve rate however little water comes in.

  The test fix limits the Type 1 pump to inflow + oldVolume / dt for every junction
  (dynwave.c only; node_getMaxOutflow also limits conduits under kinematic wave).
-/
namespace SwmmDynwave.Pump1Empty

/-  Flows in m3/s. w is the well's stored water as a rate, oldVolume / dt, so that
    the cap inflow + oldVolume / dt is inflow + w. -/

/-- The cap both limits use, kept at or above 0. -/
def cap (inflow w q : Rat) : Rat :=
  if q ≤ inflow + w then (if q < 0 then 0 else q)
  else (if inflow + w < 0 then 0 else inflow + w)

/-- Stock: the cap applies only when the node has a full volume. -/
def stockLimit (fullVol inflow w q : Rat) : Rat :=
  if 0 < fullVol then cap inflow w q else (if q < 0 then 0 else q)

/-- Fixed: the cap applies to every junction. -/
def fixLimit (inflow w q : Rat) : Rat := cap inflow w q

/-- Water left in the well after a step of dt seconds that pumps p. -/
def newVol (w inflow p dt : Rat) : Rat := w * dt + (inflow - p) * dt

/-- With a full volume the fix gives exactly the stock flow. -/
theorem fix_agrees (fullVol inflow w q : Rat) (h : 0 < fullVol) :
    stockLimit fullVol inflow w q = fixLimit inflow w q := by
  simp [stockLimit, fixLimit, h]

/-- The fixed limit never takes more than the well holds plus what flows in. -/
theorem fix_keeps_volume (inflow w q dt : Rat)
    (hdt : 0 < dt) (hi : 0 ≤ inflow) (hw : 0 ≤ w) :
    0 ≤ newVol w inflow (fixLimit inflow w q) dt := by
  have hp : fixLimit inflow w q ≤ inflow + w := by
    unfold fixLimit cap; split <;> split <;> grind
  have h := Rat.mul_nonneg (show 0 ≤ inflow + w - fixLimit inflow w q by grind)
    (Rat.le_of_lt hdt)
  unfold newVol; grind

/-- Stock with no full volume: an empty well (w = 0) with no inflow still pumps the
    curve rate, and the well would hold −q·dt after one step. -/
theorem stock_pumps_nothing (q dt : Rat) (hq : 0 < q) (hdt : 0 < dt) :
    stockLimit 0 0 0 q = q ∧ newVol 0 0 q dt < 0 := by
  constructor
  · simp [stockLimit]; grind
  · unfold newVol
    have h := Rat.mul_nonneg (Rat.le_of_lt hq) (Rat.le_of_lt hdt)
    have h2 : q * dt ≠ 0 := by
      intro h0; have := Rat.mul_eq_zero.mp h0; grind
    grind

/-- The SI test deck: no inflow, a 10 s routing step and the pump curve's 0.10 m3/s.
    Stock pumps 0.10 m3/s and the well would hold −1 m3 after one step; the fix
    pumps 0. Over 6 h the engine reports 2.160 ML pumped by stock, 0.000 by the fix. -/
theorem deck_example :
    stockLimit 0 0 0 (1/10) = 1/10 ∧ newVol 0 0 (1/10) 10 = -1 ∧
    fixLimit 0 0 (1/10) = 0 := by
  decide +kernel

end SwmmDynwave.Pump1Empty
