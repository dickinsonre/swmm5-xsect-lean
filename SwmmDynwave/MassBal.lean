import SwmmDynwave.Climate
/-!
# Stage 7b: the continuity error itself (massbal.c)

| Lean         | C (tag v5.2.4)                                                   |
|--------------|------------------------------------------------------------------|
| `pctError`   | massbal.c `massbal_getFlowError` (and the same test in `massbal_getRunoffError` and `massbal_getGwaterError`), volumes in ft³ |
-/
namespace SwmmDynwave

def TINY_R : Rat := 1/1000000   -- consts.h TINY = 1.e-6, printed as 0.000

/-- The percent error the report prints, from total inflow and outflow (ft³). -/
def pctError (totalIn totalOut : Rat) : Rat :=
  if (if totalIn - totalOut < 0 then totalOut - totalIn else totalIn - totalOut) < 1 then TINY_R
  else if totalIn ≠ 0 then 100 * (1 - totalOut / totalIn)
  else if totalOut ≠ 0 then 100 * (totalIn / totalOut - 1) else 0

/-- **Any imbalance under 1 ft³ reports as zero, whatever the totals**
    (finding 22). The lab flume in `engine/massbal`: 5.297 ft³ in, 4.917 ft³
    out and stored, a 7.2% imbalance, reported as 0.000%. -/
theorem pctError_small_model : pctError (5297/1000) (4917/1000) = TINY_R ∧
    100 * (1 - (4917/1000) / (5297/1000)) > 7 := by
  unfold pctError; decide +kernel

/-- The same 7.2% at a hundred times the volume is reported. -/
theorem pctError_scaled : pctError (5297/10) (4917/10) ≠ TINY_R := by
  unfold pctError; decide +kernel

end SwmmDynwave
