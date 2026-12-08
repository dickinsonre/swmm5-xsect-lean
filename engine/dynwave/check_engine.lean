import SwmmDynwave.Nodes
/-!
Runs the Lean `momentum` and `junctionDepth` on inputs recorded from the
compiled EPA SWMM 5.2.4 engine and compares with what the engine computed.
Every double is read as the exact rational it stands for, so the only
difference left is the engine's floating-point rounding.

  lake env lean --run engine/dynwave/check_engine.lean probe.rat
-/
open SwmmDynwave

def fcOf (n : Int) : FlowClass :=
  match n with
  | 0 => .dry | 1 => .upDry | 2 => .dnDry | 3 => .subcritical
  | 4 => .supcritical | 5 => .upCritical | _ => .dnCritical

def dampOf (n : Int) : Damping :=
  match n with
  | 0 => .noDamping | 1 => .partialDamping | _ => .fullDamping

def absR (x : Rat) : Rat := if x < 0 then -x else x

/-- Rational to Float through a scaled integer, to avoid overflow in huge numerators. -/
def toF (r : Rat) : Float := Float.ofInt (r * 1000000000000000000000000000000).floor / 1e30

structure Tally where
  n : Nat := 0
  maxAbs : Rat := 0
  maxRel : Rat := 0
  flagMismatch : Nat := 0
  over : Nat := 0     -- values off by more than 1e-9 relative and 1e-12 absolute

def Tally.add (a : Tally) (lean c : Rat) : Tally :=
  let d := absR (lean - c)
  let rel := if c = 0 then 0 else d / absR c
  { a with n := a.n + 1, maxAbs := if d > a.maxAbs then d else a.maxAbs,
           maxRel := if rel > a.maxRel then rel else a.maxRel,
           over := if d > 1/1000000000000 ∧ rel > 1/1000000000 then a.over + 1 else a.over }

def Tally.flag (a : Tally) (ok : Bool) : Tally :=
  if ok then a else { a with flagMismatch := a.flagMismatch + 1 }

def main (args : List String) : IO Unit := do
  let lines ← IO.FS.lines args.head!
  let mut am : Tally := {}
  let mut ad : Tally := {}
  let mut nm := 0
  let mut nd := 0
  let mut nDry := 0
  let mut nNormal := 0
  let mut nLoss := 0
  let mut nSur := 0
  let mut nFlood := 0
  for line in lines do
    let w := (line.splitOn " ").toArray
    if w.size < 3 then continue
    let fld := fun (k : Nat) => mkRat (w[2*k-1]!.toInt!) (w[2*k]!.toInt!).toNat
    let int := fun (k : Nat) => w[2*k-1]!.toInt!
    if w[0]! == "M" then
      nm := nm + 1
      let napp := int 27 != 0
      let m : MomentumIn :=
        { steps := (int 1).toNat, dt := fld 2, length := fld 3, barrels := fld 4, qOld := fld 5,
          qLast := fld 6, aOld := fld 7, h1 := fld 8, h2 := fld 9, y1 := fld 10, yFull := fld 11,
          a1 := fld 12, a2 := fld 13, aMid := fld 14, r1 := fld 15, rMid := fld 16,
          flowClass := fcOf (int 17), isFull := int 18 != 0, closedShape := int 19 != 0,
          damping := dampOf (int 20), roughFactor := fld 21, normalFlowLtd := int 22 != 0,
          depth1 := fld 23, depth2 := fld 24,
          hasLosses := int 34 != 0, cLossInlet := fld 35, cLossOutlet := fld 36, cLossAvg := fld 37 }
      -- if Lean calls checkNormalFlow where the engine did not, the sentinel shows up as an error
      let o := momentum (fun _ => fld 26) (fun _ => fld 25)
                 (fun _ => if napp then fld 28 else 123456789) m
      am := ((((am.add o.q (fld 29)).add o.dqdh (fld 30)).add o.a1 (fld 31)).add o.newFlow (fld 32)).flag
              (decide (o.flowClass = fcOf (int 33)))
      if o.q = 0 ∧ o.newFlow = 0 then nDry := nDry + 1
      if napp then nNormal := nNormal + 1
      if int 34 != 0 then nLoss := nLoss + 1
    else if w[0]! == "D" then
      nd := nd + 1
      let d : DepthIn :=
        { steps := (int 1).toNat, dt := fld 2, yOld := fld 3, yLast := fld 4, inflow := fld 5,
          outflow := fld 6, oldNetInflow := fld 7, newSurfArea := fld 8, minSurfArea := fld 9,
          yCrown := fld 10, fullDepth := fld 11, surDepth := fld 12, headTol := fld 13,
          sumdqdh := fld 20, oldSurfArea := fld 21, upTerminal := int 22 != 0,
          slot := int 23 != 0 }
      -- exp(-15 f) is taken from the engine; everything else in the surcharged branch is Lean's
      let o := junctionDepth (fun _ => fld 15) d
      ad := (((ad.add o.yNew (fld 16)).add o.overflow (fld 17)).flag
              (o.surcharged == (int 14 != 0))).flag (o.converged == (int 19 != 0))
      if !o.surcharged then ad := ad.add o.surfArea (fld 18)
      if o.surcharged then nSur := nSur + 1
      if o.overflow > 0 then nFlood := nFlood + 1
  let mut as : Tally := {}
  let mut ao : Tally := {}
  let mut ns := 0
  let mut nsSto := 0
  let mut nsPond := 0
  let mut nsSur := 0
  let mut nsFlood := 0
  let mut no := 0
  for line in lines do
    let w := (line.splitOn " ").toArray
    if w.size < 3 then continue
    let fld := fun (k : Nat) => mkRat (w[2*k-1]!.toInt!) (w[2*k]!.toInt!).toNat
    let int := fun (k : Nat) => w[2*k-1]!.toInt!
    if w[0]! == "S" then
      ns := ns + 1
      let d : NodeIn :=
        { steps := (int 1).toNat, dt := fld 2, yOld := fld 3, yLast := fld 4, inflow := fld 5,
          outflow := fld 6, oldNetInflow := fld 7, newSurfArea := fld 8, minSurfArea := fld 9,
          yCrown := fld 10, fullDepth := fld 11, surDepth := fld 12, headTol := fld 13,
          sumdqdh := fld 14, oldSurfArea := fld 15, upTerminal := int 16 != 0, slot := int 17 != 0,
          isStorage := int 18 != 0, canPond := int 19 != 0, oldVolume := fld 20, fullVolume := fld 21 }
      -- exp(-15 f) and node_getVolume(i, y) are taken from the engine
      let o := setNodeDepth (fun _ => fld 22) (fun _ => fld 26) d
      as := ((((as.add o.yNew (fld 23)).add o.overflow (fld 24)).add o.oldSurfArea (fld 25)).add
              o.newVolume (fld 26)).flag (o.surcharged == (int 27 != 0)) |>.flag (o.converged == (int 28 != 0))
      if int 18 != 0 then nsSto := nsSto + 1
      if int 19 != 0 then nsPond := nsPond + 1
      if int 27 != 0 then nsSur := nsSur + 1
      if o.overflow > 0 then nsFlood := nsFlood + 1
    else if w[0]! == "O" then
      no := no + 1
      let kind : OutfallKind := if int 1 == 0 then .free else if int 1 == 1 then .normal else .staged
      ao := ao.add (outfallDepth kind (fld 2) (fld 3) (fld 4) (fld 5) (fld 6)) (fld 7)
  IO.println s!"momentum:      {nm} calls ({nDry} zero-flow, {nNormal} with checkNormalFlow, {nLoss} with local losses), {am.n} values, max abs diff {toF (am.maxAbs * 1000000000000000)}e-15, max rel diff {toF (am.maxRel * 1000000000000000)}e-15, beyond tolerance {am.over}, flag mismatches {am.flagMismatch}"
  IO.println s!"junctionDepth: {nd} calls ({nSur} surcharged, {nFlood} flooding), {ad.n} values, max abs diff {toF (ad.maxAbs * 1000000000000000)}e-15, max rel diff {toF (ad.maxRel * 1000000000000000)}e-15, beyond tolerance {ad.over}, flag mismatches {ad.flagMismatch}"
  if ns > 0 then
    IO.println s!"setNodeDepth:  {ns} calls ({nsSto} storage, {nsPond} can pond, {nsSur} surcharged, {nsFlood} overflowing), {as.n} values, max abs diff {toF (as.maxAbs * 1000000000000000)}e-15, max rel diff {toF (as.maxRel * 1000000000000000)}e-15, beyond tolerance {as.over}, flag mismatches {as.flagMismatch}"
  if no > 0 then
    IO.println s!"outfallDepth:  {no} calls, max abs diff {toF (ao.maxAbs * 1000000000000000)}e-15, beyond tolerance {ao.over}"
