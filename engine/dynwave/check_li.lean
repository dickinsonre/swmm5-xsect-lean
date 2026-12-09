import SwmmDynwave.Stage1
/-!
Runs the Lean `linkFlow` (its head-and-depth part, dwflow.c 107-128) and
`initNode` on records from the compiled engine and counts exact matches.
For linkFlow, `findSurfArea` is replaced by a stub that hands back y1 and y2
as the two surface areas, so the LinkSt that linkFlow returns carries the
depths Lean computed; they are compared with the y1, y2 the C code passed on.

  lake env lean --run engine/dynwave/check_li.lean probe.rat
-/
open SwmmDynwave

def absQ (x : Rat) : Rat := if x < 0 then -x else x

def nd (d : Rat) : NodeSt :=
  { oldDepth := d, newDepth := d, oldNetInflow := 0, newLatFlow := 0, losses := 0,
    inflow := 0, outflow := 0, newSurfArea := 0, oldSurfArea := 0, sumdqdh := 0, overflow := 0,
    converged := false }

def l0 : LinkSt :=
  { oldFlow := 0, q1 := 0, a1 := 0, a2 := 0, newFlow := 0, dqdh := 0, surfArea1 := 0,
    surfArea2 := 0, lossRate := 0, flowClass := .dry, bypassed := false }

def main (args : List String) : IO Unit := do
  let lines ← IO.FS.lines args.head!
  let mut nL := 0
  let mut okL := 0
  let mut nN := 0
  let mut okN := 0
  let mut nSlot := 0
  let mut maxL : Rat := 0
  let mut nCap := 0
  for line in lines do
    let w := (line.splitOn " ").toArray
    if w.size < 3 then continue
    let fld := fun (k : Nat) => mkRat (w[2*k-1]!.toInt!) (w[2*k]!.toInt!).toNat
    if w[0]! == "L" then
      nL := nL + 1
      let slot := w[15]!.toInt! != 0
      if slot then nSlot := nSlot + 1
      let W : Net Unit Bool :=
        { n1 := fun _ => false, n2 := fun _ => true, length := fun _ => 1, barrels := fun _ => 1,
          yFull := fun _ => fld 7, offset1 := fun _ => fld 3, offset2 := fun _ => fld 6,
          roughFactor := fun _ => 0, closedShape := fun _ => true,
          cLossInlet := fun _ => 0, cLossOutlet := fun _ => 0, cLossAvg := fun _ => 0,
          invert := fun b => if b then fld 5 else fld 2, yCrown := fun _ => 0, fullDepth := fun _ => 0,
          surDepth := fun _ => 0, upTerminal := fun _ => false, dt := 1, minSurfArea := 0, headTol := 0,
          damping := .partialDamping, normalFlowLtd := false, slot := slot }
      let P : Prims Unit Bool :=
        { pow133 := fun x => x, area := fun _ y => y, hydRad := fun _ y => y, froude := fun _ _ _ => 0,
          surf := fun _ _ _ h1 h2 y1 y2 => { h1 := h1, h2 := h2, y1 := y1, y2 := y2, flowClass := .dry,
                                              surfArea1 := y1, surfArea2 := y2 },
          normalFlow := fun _ q _ _ _ _ => q, nodeSurf := fun _ _ => 0, expm := fun _ => 0 }
      let l := linkFlow W P () 1 l0 (nd (fld 1)) (nd (fld 4))
      if l.surfArea1 = fld 9 ∧ l.surfArea2 = fld 10 then okL := okL + 1
      let d := max (absQ (l.surfArea1 - fld 9)) (absQ (l.surfArea2 - fld 10))
      if d > maxL then maxL := d
      if !slot ∧ (fld 9 = fld 7 ∨ fld 10 = fld 7) then nCap := nCap + 1
    else if w[0]! == "N" then
      nN := nN + 1
      let n : NodeSt := { nd 0 with newLatFlow := fld 1, losses := fld 2, inflow := 7, outflow := 7, sumdqdh := 7 }
      let P : Prims Unit Unit :=
        { pow133 := id, area := fun _ y => y, hydRad := fun _ y => y, froude := fun _ _ _ => 0,
          surf := fun _ _ _ h1 h2 y1 y2 => { h1 := h1, h2 := h2, y1 := y1, y2 := y2, flowClass := .dry,
                                              surfArea1 := 0, surfArea2 := 0 },
          normalFlow := fun _ q _ _ _ _ => q, nodeSurf := fun _ _ => 0, expm := fun _ => 0 }
      let o := initNode P () n
      if o.inflow = fld 3 ∧ o.outflow = fld 4 ∧ o.sumdqdh = fld 5 then okN := okN + 1
  IO.println s!"linkFlow depths: {okL} of {nL} calls match exactly, the rest within {(maxL * 1000000000000000).ceil} x 1e-15 m (the C rounds h = depth + invert before subtracting z; {nSlot} with the slot, {nCap} capped at full depth)"
  IO.println s!"initNode: {okN} of {nN} calls match exactly (inflow, outflow, sumdqdh)"
