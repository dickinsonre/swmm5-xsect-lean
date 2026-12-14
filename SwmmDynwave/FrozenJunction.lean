/-
  Finding 39 (EPA SWMM 5.2.4, dynwave.c dynwave_init and setNodeDepth) — the fault
  Caleb Buahin's code review lists as NUM-09, found again here.

  An outlet has a DUMMY cross-section with yFull = TINY (1e-6 ft), and dynwave_init
  raises each node's crown to the top of its links, so a junction drained only by
  outlets has yCrown = 1e-6 ft and, under EXTRAN, is surcharged whenever it holds water:
        else isSurcharged = (yCrown > 0.0 && yLast > yCrown);
  The surcharged branch divides the net inflow by the links' dq/dh, and outlets set none:
        denom = Xnode[i].sumdqdh;
        if ( denom == 0.0 ) dy = 0.0;
        else dy = corr * dQ / denom;
        yNew = yLast + dy;
  So the depth never moves and the net inflow is lost. The fix (NUM-09, ported) sends a
  surcharged node with sumdqdh = 0 to the surface-area update, dy = dV / surfArea.
-/
namespace SwmmDynwave.FrozenJunction

/-- Stock surcharged update: dQ / sumdqdh, or no change when sumdqdh = 0. -/
def stockSurcharged (yLast dQ sumdqdh : Rat) : Rat :=
  if sumdqdh = 0 then yLast else yLast + dQ / sumdqdh

/-- Surface-area update (what the fix uses when sumdqdh = 0). -/
def areaUpdate (yOld dV surfArea : Rat) : Rat := yOld + dV / surfArea

/-- With no dq/dh the stock depth is unchanged, whatever flows in. -/
theorem stock_frozen (yLast dQ : Rat) : stockSurcharged yLast dQ 0 = yLast := by
  simp [stockSurcharged]

/-- The stored water then misses the net inflow volume dV entirely. -/
theorem stock_loses (yLast dQ dV area : Rat) :
    area * (stockSurcharged yLast dQ 0 - yLast) - dV = -dV := by
  simp [stockSurcharged]; grind

/-- The surface-area update stores exactly the net inflow volume. -/
theorem area_conserves (yOld dV area : Rat) (h : area ≠ 0) :
    area * (areaUpdate yOld dV area - yOld) = dV := by
  unfold areaUpdate
  have : area * (dV / area) = dV := by
    rw [Rat.div_def, ← Rat.mul_assoc, Rat.mul_comm area dV, Rat.mul_assoc,
        Rat.mul_inv_cancel _ h, Rat.mul_one]
  grind

/-- SI deck step: 12.566 ft² minimum area is 1.1674 m²; 0.05 m³/s in, an outlet taking
    3/200 m³/s, 10 s: stock keeps J1 at 0.5 m, the fix raises it by 0.35 / 1.1674 m. -/
theorem deck_step :
    stockSurcharged (1/2) ((5/100) - (3/200)) 0 = 1/2 ∧
    areaUpdate (1/2) (((5/100) - (3/200)) * 10) (11674/10000) = 1/2 + (7/20) / (11674/10000) := by
  constructor
  · simp [stockSurcharged]
  · unfold areaUpdate; grind

end SwmmDynwave.FrozenJunction
