import SwmmDynwave.Runoff
/-!
Runs the Lean `curveNumber` on every call to `curvenum_getInfil` recorded from
the compiled EPA SWMM 5.2.4 engine (`infil_p.c`) and compares the rate and all
six state variables. No parameters: the curve number method is all rational.

  python3 engine/dynwave/to_rat.py ... is not needed; this reads hex floats directly.
  lake env lean --run engine/runoff/cn_check.lean cn.txt
-/
open SwmmDynwave

/-- Parses a C `%a` hex float into the exact rational it stands for. -/
def hexToRat (s : String) : Rat :=
  let neg := s.startsWith "-"
  let s := if neg then s.drop 1 else s
  let s := s.drop 2                                  -- "0x"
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
  let mut n := 0
  let mut bad := 0
  let mut maxRel : Rat := 0
  for line in lines do
    let w := (line.splitOn " ").toArray
    if w.size < 21 || w[0]! != "C" then continue
    let x := fun (k : Nat) => hexToRat w[k]!
    let st : CNState := { P := x 5, F := x 6, f := x 7, Se := x 8, S := x 9, T := x 10 }
    let o := curveNumber (x 1) (x 2) (x 3) (x 4) st (x 11) (x 12) (x 13)
    let lean := [o.1, o.2.P, o.2.F, o.2.f, o.2.Se, o.2.S, o.2.T]
    let eng := [x 14, x 15, x 16, x 17, x 18, x 19, x 20]
    n := n + 1
    let mut ok := true
    for (a, b) in lean.zip eng do
      let d := if a - b < 0 then b - a else a - b
      let m := if b < 0 then -b else b
      let rel := if m = 0 then d else d / m
      if rel > maxRel then maxRel := rel
      if d > 1/1000000000000 ∧ rel > 1/1000000000 then ok := false
    if !ok then bad := bad + 1
  let toF := fun (r : Rat) => Float.ofInt (r * 1000000000000000000).floor / 1e18
  IO.println s!"curveNumber: {n} calls, 7 values each, max relative difference {toF (maxRel * 1000000000000000)}e-15, calls beyond tolerance {bad}"
