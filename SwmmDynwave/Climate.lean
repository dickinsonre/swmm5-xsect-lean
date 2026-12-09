import SwmmDynwave.Hydraulics2
/-!
# Stage 7a: climate (climate.c)

| Lean           | C (tag v5.2.4)                                            |
|----------------|-----------------------------------------------------------|
| `evapRate`     | climate.c `setEvap`: base rate plus the monthly adjustment |
| `surfEvap`     | subcatch.c `getSubareaRunoff`: `MIN(surfMoisture, evap)`  |
| `sunsetArg`    | the argument of `acos` in `getTempEvap` and in `updateTempTimes` |
| `clampedHourAngle` | `updateTempTimes`'s guard on that argument            |

`tan` values are inputs (`tanPhi` for latitude, `tanDel` for declination).
-/
namespace SwmmDynwave

/-- `setEvap`: the rate plus `Adjust.evap[mon-1]`, with no floor. -/
def evapRate (base adj : Rat) : Rat := base + adj

def surfEvap (surfMoisture evap : Rat) : Rat := rmin surfMoisture evap

/-- **A monthly evaporation adjustment larger than the base rate makes
    evaporation negative, and subcatchments then gain water from it**
    (finding 20). Storage units and conduits skip a rate that is not positive;
    subcatchments, LIDs and groundwater take it as it is. -/
theorem negative_evap_adds_water (surfMoisture base adj : Rat) (hm : 0 ≤ surfMoisture)
    (hneg : base + adj < 0) :
    surfEvap surfMoisture (evapRate base adj) = base + adj ∧ surfEvap surfMoisture (evapRate base adj) < 0 := by
  unfold surfEvap evapRate rmin; split <;> grind

/-- The argument of `acos(-tan(phi)*tan(del))` for the sunset hour angle. -/
def sunsetArg (tanPhi tanDel : Rat) : Rat := -(tanPhi * tanDel)

/-- `updateTempTimes` replaces an argument outside [-1, 1] before `acos`:
    `PI` for `≤ -1` (sun never sets), `0` for `≥ 1`; `none` here means
    `acos` is called on the argument itself. -/
def clampedHourAngle (arg : Rat) : Option Rat := if arg ≤ -1 then some 0 else if arg ≥ 1 then some 1 else none

/-- **Above the Arctic Circle near the solstices the argument leaves acos's
    domain** (finding 21): at 70° latitude (`tan` about 2.747) and the June
    solstice declination (23.45°, `tan` about 0.4337) it is about -1.19.
    `updateTempTimes` guards it; `getTempEvap` passes it straight to `acos`,
    which returns NaN, and the evaporation rate is NaN. -/
theorem sunset_arg_out_of_domain :
    sunsetArg (2747/1000) (4337/10000) < -1 ∧ clampedHourAngle (sunsetArg (2747/1000) (4337/10000)) = some 0 := by
  unfold sunsetArg clampedHourAngle; decide +kernel

/-- At 60° (`tan` about 1.732) the same declination keeps it inside [-1, 1]. -/
theorem sunset_arg_60 : -1 < sunsetArg (1732/1000) (4337/10000) := by
  unfold sunsetArg; decide +kernel

end SwmmDynwave
