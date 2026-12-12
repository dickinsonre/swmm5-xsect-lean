/-
  Finding 34 (EPA SWMM 5.2.4, gwater.c gwater_setState and gwater_getGroundwater;
  unchanged on develop 07c371f).

  A hotstart file holds each aquifer's groundwater flow. gwater_setState puts it in
        gw->oldFlow = x[2];
  and leaves gw->newFlow at 0. The first groundwater step after the restart then does
        GW->oldFlow = GW->newFlow;
        GW->newFlow = GWFlow;
  so the restored flow is overwritten by 0, and routing.c interpolates the node's
  groundwater inflow (1 - f)·oldFlow + f·newFlow from 0 up to the flow over the
  first runoff step. The aquifer drains at the full rate; the node gets half of it.

  The test fix also sets gw->newFlow = x[2].
-/
namespace SwmmDynwave.HotstartGw

/-- Volume a node receives over one runoff step when the inflow is interpolated
    linearly from qOld to qNew. -/
def stepVol (qOld qNew dt : Rat) : Rat := (qOld + qNew) / 2 * dt

/-- With the flow restored on both ends a steady groundwater flow delivers q·dt;
    with oldFlow overwritten by 0 the node is short exactly q·dt/2, whatever q and dt. -/
theorem restart_deficit (q dt : Rat) : stepVol q q dt - stepVol 0 q dt = q * dt / 2 := by
  unfold stepVol; rw [Rat.div_def, Rat.div_def, Rat.div_def]; grind

/-- The fixed restart delivers the continuous run's volume. -/
theorem fixed_restart (q dt : Rat) : stepVol q q dt = q * dt := by
  unfold stepVol; rw [Rat.div_def]
  have h : (2 : Rat) * 2⁻¹ = 1 := by decide +kernel
  grind

/-- The SI test deck: 0.0968 m3/s of groundwater into J3, 15-minute wet step:
    43.56 m3 short per restart (the engine run shows 43.29 m3 at the outfall). -/
theorem deck_example : stepVol (968/10000) (968/10000) 900 - stepVol 0 (968/10000) 900 = 4356/100 := by
  decide +kernel

end SwmmDynwave.HotstartGw
