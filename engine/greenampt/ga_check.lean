import SwmmDynwave.GreenAmpt
/-!
Runs the Lean `gaInfil` on every call to `grnampt_getInfil` recorded from the
compiled EPA SWMM 5.2.4 engine (`infil_g.c`) and compares the rate and the five
state variables. `log` comes from Lean's `Float.log` (the same C library
function the engine calls), turned back into an exact rational.

  lake env lean --run engine/greenampt/ga_check.lean probe.txt [every]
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

/-- The exact rational value of a finite double. -/
def floatToRat (x : Float) : Rat :=
  let b : Nat := x.toBits.toNat
  let sign : Nat := b / 2^63
  let ex : Nat := (b / 2^52) % 2048
  let man : Nat := b % 2^52
  let full : Nat := man + 2^52
  let v : Rat := if ex = 0 then (man : Rat) / (2 : Rat) ^ 1074
    else if ex ≥ 1075 then (full : Rat) * (2 : Rat) ^ (ex - 1075)
    else (full : Rat) / (2 : Rat) ^ (1075 - ex)
  if sign = 1 then -v else v

/-- Nearest double (to within an ulp) of a rational of any size. -/
def ratToFloat (q : Rat) : Float :=
  if q.num = 0 then 0 else
  let a : Nat := q.num.natAbs
  let d : Nat := q.den
  let e : Int := (Nat.log2 a : Int) - (Nat.log2 d : Int)
  let sh : Int := 62 - e
  let m : Nat := if sh ≥ 0 then a * 2 ^ sh.toNat / d else a / (d * 2 ^ (-sh).toNat)
  let v := Float.scaleB m.toFloat (-sh)
  if q.num < 0 then -v else v

def flog (q : Rat) : Rat := floatToRat (Float.log (ratToFloat q))

def main (args : List String) : IO Unit := do
  let lines ← IO.FS.lines args.head!
  let every := (args.drop 1).head?.bind String.toNat? |>.getD 1
  let mut n := 0
  let mut bad := 0
  let mut exits := 0
  let mut maxRel : Rat := 0
  let mut k := 0
  for line in lines do
    k := k + 1
    if k % every != 0 then continue
    let w := (line.splitOn " ").toArray
    if w.size < 22 || w[0]! != "G" then continue
    let x := fun (i : Nat) => hexToRat w[i]!
    let st : GAState := { IMD := x 11, F := x 12, Fu := x 13, sat := w[14]! == "1", T := x 15 }
    let o := gaInfil (getF2 flog) (x 5) (x 1) (x 2) (x 3) (x 4) (x 6) (w[7]! == "1") st (x 8) (x 9) (x 10)
    -- the first Newton test exits on the sat branch (getF2_tolerance_exit's conditions)
    if st.sat then
      let ks := x 2; let ts := x 8; let f1 := st.F; let c1 := (x 5 + x 10) * st.IMD
      if c1 ≠ 0 ∧ ¬ (ts < 10 ∧ f1 > c1 / 100) ∧ f1 > 0 ∧ ks * ts * ((f1 + c1) / f1) < 1/100000 then
        exits := exits + 1
    let lean := [o.1, o.2.IMD, o.2.F, o.2.Fu, o.2.T]
    let eng := [x 16, x 17, x 18, x 19, x 21]
    n := n + 1
    let mut ok := o.2.sat == (w[20]! == "1")
    for (a, b) in lean.zip eng do
      let d := if a - b < 0 then b - a else a - b
      let m := if b < 0 then -b else b
      let rel := if m = 0 then d else d / m
      if rel > maxRel then maxRel := rel
      if d > 1/1000000000000 ∧ rel > 1/1000000000 then ok := false
    if !ok then
      bad := bad + 1
      if bad ≤ 3 then IO.println s!"bad line {k}: lean {lean.map (fun r => Float.ofInt (r * 10^15).floor / 1e15)} sat {o.2.sat} eng {eng.map (fun r => Float.ofInt (r * 10^15).floor / 1e15)} {w[20]!}"
  let toF := fun (r : Rat) => Float.ofInt (r * 1000000000000000000).floor / 1e18
  IO.println s!"gaInfil: {n} calls, rate + 5 state values each, max relative difference {toF (maxRel * 1000000000000000)}e-15, calls beyond tolerance {bad}; saturated calls where getF2 exits on its first test: {exits}"
