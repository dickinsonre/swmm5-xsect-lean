import SwmmDynwave.Quality
/-!
Runs the Lean `mixedQual` and `reactedQual` on every call recorded from the
compiled EPA SWMM 5.2.4 engine (`qualrout_p.c`) and compares the results.

  lake env lean --run engine/quality/q_check.lean probe.txt
-/
open SwmmDynwave

def hexToRat (s : String) : Rat :=
  let neg := s.startsWith "-"
  let s := if neg then s.drop 1 else s
  let s := s.drop 2
  let parts := s.splitOn "p"
  let mant := parts[0]!
  let e := (parts[1]!.replace "+" "").toInt!
  let mp := mant.splitOn "."
  let hexv := fun (c : Char) => if c.isDigit then c.toNat - '0'.toNat else c.toLower.toNat - 'a'.toNat + 10
  let ip := mp[0]!.foldl (fun a c => a * 16 + hexv c) 0
  let fs := if mp.length > 1 then mp[1]! else ""
  let fp := fs.foldl (fun a c => a * 16 + hexv c) 0
  let m : Rat := (ip : Rat) + (fp : Rat) / ((16 : Rat) ^ fs.length)
  let v : Rat := if e ≥ 0 then m * (2 : Rat) ^ e.toNat else m / (2 : Rat) ^ (-e).toNat
  if neg then -v else v

def main (args : List String) : IO Unit := do
  let lines ← IO.FS.lines args.head!
  let mut nm := 0
  let mut nr := 0
  let mut bad := 0
  let mut maxRel : Rat := 0
  for line in lines do
    let w := (line.splitOn " ").toArray
    let x := fun (i : Nat) => hexToRat w[i]!
    let (lean, eng) :=
      if w[0]! == "M" then (mixedQual (x 1) (x 2) (x 3) (x 4) (x 5), x 6)
      else ((reactedQual (x 1) (x 2) (x 3) (x 4)).1, x 5)
    if w[0]! == "M" then nm := nm + 1 else nr := nr + 1
    let d := if lean - eng < 0 then eng - lean else lean - eng
    let m := if eng < 0 then -eng else eng
    let rel := if m = 0 then d else d / m
    if rel > maxRel then maxRel := rel
    if d > 1/1000000000000 ∧ rel > 1/1000000000 then bad := bad + 1
  let toF := fun (r : Rat) => Float.ofInt (r * 1000000000000000000).floor / 1e18
  IO.println s!"mixedQual: {nm} calls, reactedQual: {nr} calls; max relative difference {toF (maxRel * 1000000000000000)}e-15, beyond tolerance {bad}"
