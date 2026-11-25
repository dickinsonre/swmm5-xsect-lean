import SwmmXsect.Tables
/-! Definitions: table predicates and a faithful model of `lookup()` from xsect.c. -/
namespace SwmmXsect

/-- Every entry is strictly less than the next one. -/
def StrictInc (t : Array Rat) : Prop := ∀ i : Fin t.size, ∀ h : i.val + 1 < t.size, t[i] < t[i.val+1]
instance (t : Array Rat) : Decidable (StrictInc t) := by unfold StrictInc; infer_instance

/-- Strictly increasing up to index `p`, strictly decreasing after it (a single peak at `p`). -/
def PeakAt (t : Array Rat) (p : Nat) : Prop :=
  (∀ i : Fin t.size, ∀ h : i.val + 1 < t.size, i.val < p → t[i] < t[i.val+1]) ∧
  (∀ i : Fin t.size, ∀ h : i.val + 1 < t.size, p ≤ i.val → t[i.val+1] < t[i])
instance (t : Array Rat) (p : Nat) : Decidable (PeakAt t p) := by unfold PeakAt; infer_instance

/-- `lookup()` from xsect.c (lines 1474-1506), transcribed in exact rational arithmetic.
    `(int)(x / delta)` truncates; for the `x ≥ 0` SWMM uses it equals `floor`. -/
def lookup (t : Array Rat) (x : Rat) : Rat :=
  let n := t.size
  let δ : Rat := 1 / ((n : Rat) - 1)
  let i := (x / δ).floor.toNat
  if i ≥ n - 1 then t[n-1]! else
  let x0 : Rat := i * δ
  let x1 : Rat := (i + 1 : Rat) * δ
  let y := t[i]! + (x - x0) * (t[i+1]! - t[i]!) / δ
  let y := if i < 2 then
      let y2 := y + (x - x0) * (x - x1) / (δ * δ) * (t[i]! / 2 - t[i+1]! + t[i+2]! / 2)
      if y2 > 0 then y2 else y
    else y
  if y < 0 then 0 else y

/-- Slope test for the low-end quadratic on segment `i` (scaled by δ):
    the quadratic's derivative at the left and right ends of the segment.
    Both must be ≥ 0 for the segment to be monotone. -/
def quadEndSlopes (t : Array Rat) (i : Nat) : Rat × Rat :=
  let d := t[i+1]! - t[i]!
  let c := t[i]! / 2 - t[i+1]! + t[i+2]! / 2
  (d - c, d + c)

def LowEndOK (t : Array Rat) : Prop :=
  0 ≤ (quadEndSlopes t 0).1 ∧ 0 ≤ (quadEndSlopes t 0).2 ∧
  0 ≤ (quadEndSlopes t 1).1 ∧ 0 ≤ (quadEndSlopes t 1).2
instance (t : Array Rat) : Decidable (LowEndOK t) := by unfold LowEndOK; infer_instance

end SwmmXsect
