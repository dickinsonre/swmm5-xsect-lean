/-
  Finding 40 (EPA SWMM 5.2.4, dwflow.c, dynwave.c, routing.c).

  dwflow_execute books every conduit's water as the mean of its end areas times its
  length,
        aMid = (a1 + a2) / 2.0;
        Link[j].newVolume = aMid * link_getLength(j) * barrels;
  and the mass balance counts that volume as storage. At an outfall the downstream end
  depth comes from the outfall's stage (node_setOutletDepth), not from any continuity
  equation, so when the stage moves the booked volume moves by L/2 times the change in the
  end area with no booked flow. A steep conduit with no flow at all, under a falling
  stage, loses all of it.
-/
namespace SwmmDynwave.OutfallEnd

/-- Booked conduit volume: mean of end areas times length. -/
def booked (a1 a2 len : Rat) : Rat := (a1 + a2) / 2 * len

/-- Continuity residual of a step: storage change minus net booked inflow. -/
def residual (vOld vNew netIn : Rat) : Rat := (vNew - vOld) - netIn

/-- With no flow and the upstream end unchanged, the residual is L/2 times the change
    in the outfall end's area: water created or lost. -/
theorem stage_moves_water (a1 a2 a2' len : Rat) :
    residual (booked a1 a2 len) (booked a1 a2' len) 0 = (a2' - a2) / 2 * len := by
  unfold residual booked; grind

/-- Booking that change as flow through the outfall closes the step exactly. -/
theorem booking_closes (a1 a2 a2' len : Rat) :
    residual (booked a1 a2 len) (booked a1 a2' len) ((a2' - a2) / 2 * len) = 0 := by
  unfold residual booked; grind

/-- The SI deck in round numbers: 1000 m of conduit, dry upstream end, outfall end area
    falling from 1.52 to 0.14 m² as the stage falls 1.2 m → 0.2 m: 690 m³ booked as lost
    (the engine reports 660 → 70 m³ stored with no flow). -/
theorem deck : residual (booked 0 (152/100) 1000) (booked 0 (14/100) 1000) 0 = -690 := by
  unfold residual booked; decide +kernel

end SwmmDynwave.OutfallEnd
