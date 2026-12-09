import SwmmDynwave.LidSnow
/-!
Runs the Lean `reduceCold` and `routeMelt` on every call recorded from the
compiled EPA SWMM 5.2.4 engine (`snow_p.c`) and compares every output.

  lake env lean --run engine/snow/sn_check.lean probe.txt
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
  let mut nc := 0
  let mut nr := 0
  let mut bad := 0
  let mut maxRel : Rat := 0
  for line in lines do
    let w := (line.splitOn " ").toArray
    let x := fun (i : Nat) => hexToRat w[i]!
    let pairs : List (Rat × Rat) :=
      if w[0]! == "C" then
        let o := reduceCold (x 1) (x 2) (x 3)
        [(o.1, x 4), (o.2, x 5)]
      else
        let o := routeMelt (x 1) (x 2) (x 3) (x 4) (x 5) (x 6) (x 7)
        [(o.1, x 8), (o.2.1, x 9), (o.2.2, x 10)]
    if w[0]! == "C" then nc := nc + 1 else nr := nr + 1
    let mut ok := true
    for (lean, eng) in pairs do
      let d := if lean - eng < 0 then eng - lean else lean - eng
      let m := if eng < 0 then -eng else eng
      let rel := if m = 0 then d else d / m
      if rel > maxRel then maxRel := rel
      if d > 1/1000000000000 ∧ rel > 1/1000000000 then ok := false
    if !ok then bad := bad + 1
  let toF := fun (r : Rat) => Float.ofInt (r * 1000000000000000000).floor / 1e18
  IO.println s!"reduceCold: {nc} calls, routeMelt: {nr} calls; max relative difference {toF (maxRel * 1000000000000000)}e-15, calls beyond tolerance {bad}"
