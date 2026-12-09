import SwmmDynwave.Rdii
/-!
Runs the Lean `rdiiRun` (the whole `createRdiiFile` loop) on a deck from
`rdii_model.py` and compares node 0's RDII flow at every RDII step, and the
two totals behind the report's RDII Ratio, with the compiled EPA SWMM 5.2.4
engine (`rdii_p.c`). The engine saves flows as REAL4, so those are compared
to 1e-6; the totals are kept in double and compared to 1e-12.

  lake env lean --run engine/rdii/rdii_check.lean probe.txt storm_steps intensity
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

def relDiff (a b : Rat) : Rat :=
  let d := if a - b < 0 then b - a else a - b
  let m := if b < 0 then -b else b
  if m = 0 then d else d / m

def main (args : List String) : IO Unit := do
  let lines ← IO.FS.lines args[0]!
  let storm := args[1]!.toNat!
  let inten : Rat := (args[2]!.toNat! : Rat)
  let ws := lines.map (fun l => (l.splitOn " ").toArray)
  let p := (ws.find? (fun w => w[0]! == "P")).get!
  let tl := (ws.find? (fun w => w[0]! == "T")).get!
  let steps := ws.filter (fun w => w[0]! == "S")
  let P : RdiiParams :=
    { R := hexToRat p[5]!, tPeak := p[3]!.toNat!, tBase := p[4]!.toNat!, iaMax := hexToRat p[7]!,
      iaRecov := hexToRat p[8]!, ri := p[1]!.toNat!, rdiiStep := p[2]!.toNat!, gi := p[10]!.toNat!,
      rain := fun k => if k < storm then inten else 0, areaOverUcf := hexToRat p[6]! }
  let r := rdiiRun P (hexToRat p[9]!) steps.size
  let mut bad := 0
  let mut maxRel : Rat := 0
  for (q, w) in r.2.zip steps.toList do
    let e := hexToRat w[3]!
    let rel := relDiff q e
    if rel > maxRel then maxRel := rel
    if rel > 1/1000000 ∧ (if q - e < 0 then e - q else q - e) > 1/1000000000000 then bad := bad + 1
  let rainVol := r.1.rainTotal * P.areaOverUcf * 3600
  let rr := relDiff rainVol (hexToRat tl[1]!)
  let rq := relDiff r.1.rdiiTotal (hexToRat tl[2]!)
  let toF := fun (x : Rat) => Float.ofInt (x * 1000000000000000000).floor / 1e18
  let gage : Rat := inten * storm * P.gi
  IO.println s!"rdiiRun: {steps.size} RDII steps (ri {P.ri} s, RdiiStep {P.rdiiStep} s), flow max rel diff {toF (maxRel * 1000000000000000)}e-15, steps beyond 1e-6: {bad}; totals rel diff rain {toF (rr * 1000000000000000)}e-15, RDII {toF (rq * 1000000000000000)}e-15; Lean RDII / (R x gage rain) = {toF (r.1.rdiiTotal / (P.R * gage * P.areaOverUcf))}"
