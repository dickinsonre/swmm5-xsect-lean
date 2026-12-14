/-
  Finding 38 (EPA SWMM 5.2.4, flowrout.c initLinkDepths / initLinks, dwflow.c).

  At start-up a conduit's depth is the mean of its end depths, capped at the crown,
        y = 0.5 * (y1 + y2);                         (initLinkDepths)
  and its volume is the area at that depth times its length,
        Link[i].newVolume = Conduit[k].a1 * link_getLength(i) * ...;   (initLinks)
  but from the first routing step dwflow_execute books the mean of the end areas,
        aMid = (a1 + a2) / 2.0;
        Link[j].newVolume = aMid * link_getLength(j) * barrels;
  For any cross-section whose area grows faster than its depth (a circle's lower half,
  a triangle), the mean of the areas exceeds the area of the mean, so the first step
  finds water that was never booked; above the crown the slot adds more.
-/
namespace SwmmDynwave.StartVolume

/-- Area of a triangular channel whose top width is 6 × depth (EXAM2's 9 ft by 54 ft). -/
def triArea (y : Rat) : Rat := 3 * y * y

/-- Stock start-up volume: area at the mean depth times the length. -/
def startStock (y1 y2 len : Rat) : Rat := triArea ((y1 + y2) / 2) * len

/-- What dwflow_execute books: the mean of the end areas times the length. -/
def dwBooked (y1 y2 len : Rat) : Rat := (triArea y1 + triArea y2) / 2 * len

/-- The water the first step finds unbooked is 3/4 · (y1 − y2)² · length. -/
theorem gap (y1 y2 len : Rat) :
    dwBooked y1 y2 len - startStock y1 y2 len = 3 / 4 * (y1 - y2) * (y1 - y2) * len := by
  unfold dwBooked startStock triArea; grind

/-- So it is never negative, and positive whenever the ends differ. -/
theorem gap_pos (y1 y2 len : Rat) (h : y1 ≠ y2) (hl : 0 < len) :
    startStock y1 y2 len < dwBooked y1 y2 len := by
  have hsq : 0 < (y1 - y2) * (y1 - y2) := by
    by_cases hp : 0 < y1 - y2
    · exact Rat.mul_pos hp hp
    · have hn : 0 < y2 - y1 := by grind
      have := Rat.mul_pos hn hn
      grind
  have h34 : (0:Rat) < 3 / 4 := by decide +kernel
  have := Rat.mul_pos (Rat.mul_pos h34 hsq) hl
  have g := gap y1 y2 len
  grind

/-- EXAM2_WITH_TIDE conduit 1030: dry at the top, 8 ft of tide at the bottom,
    4,500 ft long. Stock books 216,000 ft3; the first step books 432,000 ft3 (the
    engine prints 216,000.0 and 431,995.0). -/
theorem exam2 : startStock 0 8 4500 = 216000 ∧ dwBooked 0 8 4500 = 432000 := by
  decide +kernel

end SwmmDynwave.StartVolume
