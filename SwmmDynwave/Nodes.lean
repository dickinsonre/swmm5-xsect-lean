import SwmmDynwave.Routing
/-!
# Every node type: `setNodeDepth` in full and `outfall_setOutletDepth`

`junctionDepth` (Stage1) is `setNodeDepth` for a junction that cannot pond.
This file transcribes all of `setNodeDepth` and `getFloodedDepth`
(dynwave.c 636-806): storage units, ponding, both surcharge methods. Both
functions are checked against the compiled engine (`check_engine.lean`); a
Lean proof that they agree on junctions is not done.
It also transcribes `outfall_setOutletDepth` (node.c) for free, normal, fixed,
tidal and time-series outfalls, with the stage passed in.
-/
namespace SwmmDynwave

structure NodeIn extends DepthIn where
  isStorage : Bool       -- Node[i].type == STORAGE
  canPond : Bool         -- AllowPonding && Node[i].pondedArea > 0
  oldVolume : Rat
  fullVolume : Rat

structure NodeOut where
  yNew : Rat
  overflow : Rat
  oldSurfArea : Rat
  newVolume : Rat
  surcharged : Bool
  converged : Bool

/-- Depth cannot be negative, dynwave.c 744. -/
def clamp0 (y : Rat) : Rat := if y < 0 then 0 else y

theorem clamp0_nonneg (y : Rat) : 0 ≤ clamp0 y := by unfold clamp0; split <;> grind

/-- The flooded-node rule, dynwave.c 750-755 and `getFloodedDepth` 776-797:
    returns (depth, overflow, volume). -/
def floodStep (canPond : Bool) (y yMax dV dt oldVolume fullVolume : Rat)
    (getVolume : Rat → Rat) : Rat × Rat × Rat :=
  if y > yMax then
    if !canPond then
      let ovf := dV / dt
      (yMax, (if ovf < FUDGE then 0 else ovf), fullVolume)
    else
      let v := rmax (oldVolume + dV) fullVolume
      let ovf := (v - rmax oldVolume fullVolume) / dt
      (y, (if ovf < FUDGE then 0 else ovf), v)
  else (y, 0, getVolume y)

theorem floodStep_y_nonneg (canPond : Bool) {y yMax : Rat} (hy : 0 ≤ y) (hm : 0 ≤ yMax)
    (dV dt oldVolume fullVolume : Rat) (getVolume : Rat → Rat) :
    0 ≤ (floodStep canPond y yMax dV dt oldVolume fullVolume getVolume).1 := by
  unfold floodStep; split
  · split
    · exact hm
    · exact hy
  · exact hy

theorem floodStep_overflow_nonneg (canPond : Bool) (y yMax dV dt oldVolume fullVolume : Rat)
    (getVolume : Rat → Rat) :
    0 ≤ (floodStep canPond y yMax dV dt oldVolume fullVolume getVolume).2.1 := by
  have hF : (0 : Rat) < FUDGE := by unfold FUDGE; decide +kernel
  unfold floodStep; split
  · split
    · simp only []; split
      · exact Rat.le_refl
      · grind
    · simp only []; split
      · exact Rat.le_refl
      · grind
  · exact Rat.le_refl

/-- `setNodeDepth` and `getFloodedDepth`, dynwave.c 636-806, plus the
    convergence flag of 615-621. `expm f` is `exp(-15.0 * f)`; `getVolume y` is
    `node_getVolume(i, y)`. -/
def setNodeDepth (expm getVolume : Rat → Rat) (d : NodeIn) : NodeOut :=
  let isPonded : Bool := d.canPond ∧ d.yLast > d.fullDepth                      -- 662
  let surfArea := rmax d.newSurfArea d.minSurfArea                               -- 669-670
  let dQ := d.inflow - d.outflow                                                 -- 673
  let dV := (1/2) * (d.oldNetInflow + dQ) * d.dt                                 -- 674
  let isSurcharged : Bool :=                                                     -- 677-691
    if d.slot then false
    else if isPonded then false
    else if d.isStorage then decide (d.surDepth > 0 ∧ d.yLast > d.fullDepth)
    else decide (d.yCrown > 0 ∧ d.yLast > d.yCrown)
  let r : Rat × Rat :=
    if !isSurcharged then
      let yN := d.yOld + dV / surfArea                                           -- 696-697
      let osa := if !isPonded then surfArea else d.oldSurfArea                   -- 700
      let y1 := if d.steps > 0 then (1 - OMEGA) * d.yLast + OMEGA * yN else yN   -- 703-706
      ((if isPonded ∧ y1 < d.fullDepth then d.fullDepth - FUDGE else y1), osa)   -- 709-710
    else
      let corr : Rat := if d.upTerminal then 3/5 else 1                          -- 719-720
      let e := expm ((d.yLast - d.yCrown) / d.yCrown)
      let yS := d.yLast + surchargedDy corr dQ d.sumdqdh d.oldSurfArea d.dt d.yLast d.yCrown e
      let y1 := if yS < d.yCrown then d.yCrown - FUDGE else yS                   -- 735-736
      ((if d.canPond ∧ y1 > d.fullDepth then d.fullDepth + FUDGE else y1), d.oldSurfArea)  -- 739-740
  let yMax := if d.canPond then d.fullDepth else d.fullDepth + d.surDepth        -- 747-748
  let out := floodStep d.canPond (clamp0 r.1) yMax dV d.dt d.oldVolume d.fullVolume getVolume
  { yNew := out.1, overflow := out.2.1, oldSurfArea := r.2, newVolume := out.2.2,
    surcharged := isSurcharged, converged := !(rabs (d.yLast - out.1) > d.headTol) }

/-! ## Outfalls -/

inductive OutfallKind where
  | free | normal | staged   -- staged: FIXED, TIDAL and TIMESERIES, with the stage given
  deriving DecidableEq

/-- `outfall_setOutletDepth`, node.c: `z` is the connecting link's offset at
    the outfall, `stage` the outfall water elevation. -/
def outfallDepth (kind : OutfallKind) (yNorm yCrit z stage invert : Rat) : Rat :=
  match kind with
  | .free => if z > 0 then 0 else rmin yNorm yCrit
  | .normal => if z > 0 then 0 else yNorm
  | .staged =>
    let yc := rmin yCrit yNorm
    if yc + z + invert < stage then stage - invert
    else if z > 0 then
      (if stage < invert + z then rmax 0 (stage - invert) else z + yc)
    else yc

/-- An outfall's depth is never negative when normal and critical depth are
    not and the link offset is not. -/
theorem outfallDepth_nonneg (kind : OutfallKind) (yNorm yCrit z stage invert : Rat)
    (hn : 0 ≤ yNorm) (hc : 0 ≤ yCrit) (hz : 0 ≤ z) :
    0 ≤ outfallDepth kind yNorm yCrit z stage invert := by
  cases kind <;> simp only [outfallDepth, rmin, rmax] <;> (repeat' split) <;> grind

/-! ## Node signs for every node type -/

/-- **No node's depth is ever negative** after `setNodeDepth`, for every node
    type, surcharge method and ponding setting, as long as the full and
    surcharge depths are not negative. -/
theorem setNodeDepth_nonneg (expm getVolume : Rat → Rat) (d : NodeIn) (hf : 0 ≤ d.fullDepth)
    (hs : 0 ≤ d.surDepth) : 0 ≤ (setNodeDepth expm getVolume d).yNew := by
  simp only [setNodeDepth]
  apply floodStep_y_nonneg _ (clamp0_nonneg _)
  split <;> grind

/-- **A node's overflow is never negative**, for every node type. -/
theorem setNodeDepth_overflow_nonneg (expm getVolume : Rat → Rat) (d : NodeIn) :
    0 ≤ (setNodeDepth expm getVolume d).overflow := by
  simp only [setNodeDepth]
  exact floodStep_overflow_nonneg _ _ _ _ _ _ _ _

end SwmmDynwave
