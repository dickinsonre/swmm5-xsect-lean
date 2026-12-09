import SwmmXsect.Defs
/-!
# OpenSWMM 6: the fast table lookup computes the same function as the exact one

Source transcribed: `src/engine/hydraulics/XSectLookup.hpp` of HydroCouple/openswmm.engine,
branch `swmm6_rel`, commit `03becde` (Apache-2.0, Copyright 2026 Caleb Buahin).

* `lookupExact` — `lookup_exact()` (lines 76-95), the shipped default. It divides by
  `delta = 1/(n-1)` three times.
* `lookupFast`  — `lookup_fast()` (lines 126-148), the opt-in `OPENSWMM_FAST_XSECT_LOOKUP`
  path. It multiplies by `inv_delta = n-1` instead.
* `lookupLocal` — a candidate proposed here (not upstream): the same interpolation written
  in the segment's local coordinate `f = x·(n-1) - i`.

Everything below is exact rational arithmetic. It says the three routines are the same
*function*; it says nothing about how their `double` results round (see the README).
`(int)(·)` truncates; for the `x ≥ 0` these routines are called with it equals `floor`.
-/
namespace SwmmXsect.V6

/-- `lookup_exact()` — XSectLookup.hpp 76-95. -/
def lookupExact (t : Array Rat) (x : Rat) : Rat :=
  let n := t.size
  let δ : Rat := 1 / ((n : Rat) - 1)
  let i := (x / δ).floor.toNat
  if i ≥ n - 1 then t[n-1]! else
  let x0 : Rat := i * δ
  let y := t[i]! + (x - x0) * (t[i+1]! - t[i]!) / δ
  let y := if i < 2 then
      let x1 : Rat := ((i : Rat) + 1) * δ
      let y2 := y + (x - x0) * (x - x1) / (δ * δ) * (t[i]! / 2 - t[i+1]! + t[i+2]! / 2)
      if y2 > 0 then y2 else y
    else y
  if y < 0 then 0 else y

/-- The pre-clamp `lookup_fast()` applies to `x` (lines 129-132). -/
def clamp01 (x : Rat) : Rat := if x < 0 then 0 else if x > 1 then 1 else x

/-- `lookup_fast()` — XSectLookup.hpp 126-148. -/
def lookupFast (t : Array Rat) (x : Rat) : Rat :=
  let n := t.size
  let inv : Rat := (n : Rat) - 1
  let δ : Rat := 1 / inv
  let x := clamp01 x
  let i := (x * inv).floor.toNat
  if i ≥ n - 1 then t[n-1]! else
  let x0 : Rat := i * δ
  let y := t[i]! + (x - x0) * (t[i+1]! - t[i]!) * inv
  let y := if i < 2 then
      let x1 : Rat := ((i : Rat) + 1) * δ
      let y2 := y + (x - x0) * (x - x1) * (inv * inv) * (t[i]! / 2 - t[i+1]! + t[i+2]! / 2)
      if y2 > 0 then y2 else y
    else y
  if y < 0 then 0 else y

/-- Candidate: local-coordinate form. `s = x·(n-1)` is the position in table units,
    `f = s - i` the position inside segment `i`. No division, no `delta`. -/
def lookupLocal (t : Array Rat) (x : Rat) : Rat :=
  let n := t.size
  let inv : Rat := (n : Rat) - 1
  let x := clamp01 x
  let s := x * inv
  let i := s.floor.toNat
  if i ≥ n - 1 then t[n-1]! else
  let f : Rat := s - i
  let y := t[i]! + f * (t[i+1]! - t[i]!)
  let y := if i < 2 then
      let y2 := y + f * (f - 1) * (t[i]! / 2 - t[i+1]! + t[i+2]! / 2)
      if y2 > 0 then y2 else y
    else y
  if y < 0 then 0 else y

/-! ## The 6.0 exact routine is the 5.2.4 routine -/

/-- `lookup_exact()` is `lookup()` of EPA SWMM 5.2.4 (Defs.lean), so every theorem proved
    about `SwmmXsect.lookup` holds for it. -/
theorem lookupExact_eq_v5 (t : Array Rat) (x : Rat) : lookupExact t x = SwmmXsect.lookup t x := by
  unfold lookupExact SwmmXsect.lookup
  grind

/-! ## Fast = exact on the documented domain `0 ≤ x ≤ 1` -/

theorem clamp01_id (x : Rat) (h0 : 0 ≤ x) (h1 : x ≤ 1) : clamp01 x = x := by
  unfold clamp01; grind

theorem lookupFast_eq_exact_unit (t : Array Rat) (x : Rat) (h0 : 0 ≤ x) (h1 : x ≤ 1) :
    lookupFast t x = lookupExact t x := by
  simp only [lookupFast, lookupExact, clamp01_id x h0 h1]
  have hx : x / (1 / ((t.size : Rat) - 1)) = x * ((t.size : Rat) - 1) := by grind
  rw [hx]
  generalize (x * ((t.size : Rat) - 1)).floor.toNat = i
  generalize ((t.size : Rat) - 1) = N
  have e1 : ∀ p : Rat, p / (1 / N) = p * N := by intro p; grind
  have e2 : ∀ p : Rat, p / (1 / N * (1 / N)) = p * (N * N) := by intro p; grind
  simp only [e1, e2]

/-- With at least two entries, `n - 1 ≥ 1` as a rational. -/
theorem one_le_size_sub_one (n : Nat) (hn : 2 ≤ n) : (1 : Rat) ≤ (n : Rat) - 1 := by
  have h : ((2 : Nat) : Rat) ≤ (n : Rat) := Rat.natCast_le_natCast.mpr hn
  have e : ((2 : Nat) : Rat) = 2 := rfl
  grind

/-- `(n - 1 : Int)` and `(n : Rat) - 1` are the same number. -/
theorem intCast_size_sub_one (n : Nat) : (((n : Int) - 1 : Int) : Rat) = (n : Rat) - 1 := by
  rw [Rat.intCast_sub]; rfl

/-! ## Local = fast for every `x` (they share the pre-clamp) -/

theorem lookupLocal_eq_fast (t : Array Rat) (x : Rat) (hn : 2 ≤ t.size) :
    lookupLocal t x = lookupFast t x := by
  simp only [lookupLocal, lookupFast]
  generalize clamp01 x = z
  generalize hi : (z * ((t.size : Rat) - 1)).floor.toNat = i
  have hN : ((t.size : Rat) - 1) ≠ 0 := by
    have := one_le_size_sub_one t.size hn
    grind
  generalize ((t.size : Rat) - 1) = N at hN ⊢
  have hNN : 1 / N * N = 1 := Rat.div_mul_cancel hN
  have e1 : ∀ d : Rat, (z - ↑i * (1 / N)) * d * N = (z * N - ↑i) * d := by intro d; grind
  have e2 : ∀ c : Rat, (z - ↑i * (1 / N)) * (z - (↑i + 1) * (1 / N)) * (N * N) * c
      = (z * N - ↑i) * (z * N - ↑i - 1) * c := by intro c; grind
  simp only [e1, e2]

/-! ## At and above `x = 1` every routine returns the last entry -/

theorem index_ge_last (n : Nat) (hn : 2 ≤ n) (s : Rat) (hs : (n : Rat) - 1 ≤ s) :
    n - 1 ≤ s.floor.toNat := by
  have h : ((n : Int) - 1) ≤ s.floor := Rat.le_floor_iff.mpr (by rw [intCast_size_sub_one]; exact hs)
  omega

theorem lookupExact_of_one_le (t : Array Rat) (x : Rat) (hn : 2 ≤ t.size) (h1 : 1 ≤ x) :
    lookupExact t x = t[t.size - 1]! := by
  simp only [lookupExact]
  have hx : x / (1 / ((t.size : Rat) - 1)) = x * ((t.size : Rat) - 1) := by grind
  rw [hx]
  have hN := one_le_size_sub_one t.size hn
  have hp : 0 ≤ (x - 1) * ((t.size : Rat) - 1) := Rat.mul_nonneg (by grind) (by grind)
  have hi := index_ge_last t.size hn (x * ((t.size : Rat) - 1)) (by grind)
  simp only [ge_iff_le, hi, if_true]

theorem clamp01_of_one_le (x : Rat) (h1 : 1 ≤ x) : clamp01 x = 1 := by
  unfold clamp01; grind

theorem lookupFast_of_one_le (t : Array Rat) (x : Rat) (hn : 2 ≤ t.size) (h1 : 1 ≤ x) :
    lookupFast t x = t[t.size - 1]! := by
  simp only [lookupFast, clamp01_of_one_le x h1]
  have hi := index_ge_last t.size hn (1 * ((t.size : Rat) - 1)) (by grind)
  simp only [ge_iff_le, hi, if_true]

/-! ## Main theorem -/

/-- **`lookup_fast` and `lookup_exact` are the same function for every `x ≥ 0`**, on any
    table with at least two entries. (For `x < 0` they are not: fast clamps to 0, exact
    extrapolates. Callers guard that case, as the header says.) -/
theorem lookupFast_eq_exact (t : Array Rat) (x : Rat) (hn : 2 ≤ t.size) (h0 : 0 ≤ x) :
    lookupFast t x = lookupExact t x := by
  by_cases h1 : x ≤ 1
  · exact lookupFast_eq_exact_unit t x h0 h1
  · rw [lookupFast_of_one_le t x hn (by grind), lookupExact_of_one_le t x hn (by grind)]

/-- The local-coordinate candidate is the same function too. -/
theorem lookupLocal_eq_exact (t : Array Rat) (x : Rat) (hn : 2 ≤ t.size) (h0 : 0 ≤ x) :
    lookupLocal t x = lookupExact t x := by
  rw [lookupLocal_eq_fast t x hn, lookupFast_eq_exact t x hn h0]

/-! ## The whole normalize-then-lookup path (`norm_x`, `norm_lookup`, lines 166-195)

The default build passes the full depth `y_full` and divides; the fast build passes the
precomputed reciprocal `1/y_full`, multiplies and clamps. -/

/-- `norm_x()` in the default build: `param` is `y_full`. -/
def normExact (depth yFull : Rat) : Rat := if yFull > 0 ∧ depth > 0 then depth / yFull else 0

/-- `norm_x()` under `SWMM_XSECT_FAST_LOOKUP`: `param` is `1/y_full`. -/
def normFast (depth invYFull : Rat) : Rat := clamp01 (depth * invYFull)

theorem clamp01_nonneg (x : Rat) : 0 ≤ clamp01 x := by
  unfold clamp01
  by_cases h : x < 0
  · simp only [h, if_true]; grind
  · by_cases h1 : x > 1
    · simp only [h, h1, if_true, if_false]; grind
    · simp only [h, h1, if_false]; grind

theorem clamp01_le_one (x : Rat) : clamp01 x ≤ 1 := by
  unfold clamp01
  by_cases h : x < 0
  · simp only [h, if_true]; grind
  · by_cases h1 : x > 1
    · simp only [h, h1, if_true, if_false]; grind
    · simp only [h, h1, if_false]; grind

theorem clamp01_idem (x : Rat) : clamp01 (clamp01 x) = clamp01 x :=
  clamp01_id _ (clamp01_nonneg x) (clamp01_le_one x)

theorem lookupFast_clamp (t : Array Rat) (x : Rat) : lookupFast t (clamp01 x) = lookupFast t x := by
  simp only [lookupFast, clamp01_idem]

/-- **`norm_lookup` gives the same value in both builds**, for every depth (negative,
    zero, partly full, surcharged) and every positive full depth. -/
theorem normLookup_fast_eq_exact (t : Array Rat) (depth yFull : Rat) (hn : 2 ≤ t.size)
    (hy : 0 < yFull) :
    lookupFast t (normFast depth (1 / yFull)) = lookupExact t (normExact depth yFull) := by
  unfold normFast normExact
  rw [lookupFast_clamp]
  have hq : depth * (1 / yFull) = depth / yFull := by grind
  have hm : depth / yFull * yFull = depth := Rat.div_mul_cancel (by grind)
  rw [hq]
  by_cases hd : depth > 0
  · have hpos : 0 ≤ depth / yFull := by
      by_cases hneg : 0 ≤ depth / yFull
      · exact hneg
      · have : 0 < (-(depth / yFull)) * yFull := Rat.mul_pos (by grind) hy
        grind
    simp only [hy, hd, and_self, if_true]
    exact lookupFast_eq_exact t _ hn hpos
  · have hle : depth / yFull ≤ 0 := by
      by_cases hneg : depth / yFull ≤ 0
      · exact hneg
      · have : 0 < (depth / yFull) * yFull := Rat.mul_pos (by grind) hy
        grind
    simp only [hd, and_false, if_false]
    have hc : clamp01 (depth / yFull) = 0 := by unfold clamp01; grind
    rw [← lookupFast_clamp, hc]
    exact lookupFast_eq_exact t 0 hn (by grind)

/-! ## The `y2 > 0` guard, and when it can switch

`lookup` has one place where it can jump: `if (y2 > 0.0) y = y2;`. In the local coordinate
the quadratic is `q(f) = a + f·d + f(f-1)·c` and the linear fallback is `a + f·d`. -/

/-- If the segment's start value is not negative and both end slopes of the quadratic are
    not negative, the guard never changes the value: either `y2 > 0`, or `y2` and the
    linear value coincide. So the routine has no jump on that segment. -/
theorem quad_guard_redundant (a d c f : Rat) (ha : 0 ≤ a) (h1 : 0 ≤ d - c) (h2 : 0 ≤ d + c)
    (hf0 : 0 ≤ f) (hf1 : f ≤ 1) :
    (if a + f * d + f * (f - 1) * c > 0 then a + f * d + f * (f - 1) * c else a + f * d)
      = a + f * d + f * (f - 1) * c := by
  by_cases hpos : a + f * d + f * (f - 1) * c > 0
  · simp only [hpos, if_true]
  · simp only [hpos, if_false]
    -- 2·q(f) = 2a + f·(2-f)·(d-c) + f·f·(d+c), every term ≥ 0
    by_cases hz : f = 0
    · subst hz; grind
    · have hfp : 0 < f := by grind
      have hA : 0 ≤ f * (2 - f) * (d - c) := Rat.mul_nonneg (Rat.mul_nonneg hf0 (by grind)) h1
      have hB : 0 ≤ f * f * (d + c) := Rat.mul_nonneg (Rat.mul_nonneg hf0 hf0) h2
      have hdc : d - c = 0 := by
        by_cases hlt : 0 < d - c
        · have : 0 < f * (2 - f) * (d - c) := Rat.mul_pos (Rat.mul_pos hfp (by grind)) hlt
          grind
        · grind
      have hdc' : d + c = 0 := by
        by_cases hlt : 0 < d + c
        · have : 0 < f * f * (d + c) := Rat.mul_pos (Rat.mul_pos hfp hfp) hlt
          grind
        · grind
      have hc0 : c = 0 := by grind
      subst hc0; grind

/-- `lookupLocal` with the `y2 > 0` guard removed: a plain piecewise polynomial
    (quadratic on the first two segments, linear after), floored at 0. -/
def lookupSmooth (t : Array Rat) (x : Rat) : Rat :=
  let n := t.size
  let inv : Rat := (n : Rat) - 1
  let x := clamp01 x
  let s := x * inv
  let i := s.floor.toNat
  if i ≥ n - 1 then t[n-1]! else
  let f : Rat := s - i
  let y := t[i]! + f * (t[i+1]! - t[i]!)
  let y := if i < 2 then y + f * (f - 1) * (t[i]! / 2 - t[i+1]! + t[i+2]! / 2) else y
  if y < 0 then 0 else y

/-- What a table must satisfy for `lookup` to be jump-free: the low-end slope test of
    Defs.lean plus non-negative first two entries. Decidable, so it can be checked on data. -/
def JumpFree (t : Array Rat) : Prop := LowEndOK t ∧ 0 ≤ t[0]! ∧ 0 ≤ t[1]!
instance (t : Array Rat) : Decidable (JumpFree t) := by unfold JumpFree; infer_instance

/-- For `s ≥ 0`, the local coordinate `s - ⌊s⌋` lies in `[0, 1)`. -/
theorem frac_bounds (s : Rat) (hs : 0 ≤ s) :
    0 ≤ s - (s.floor.toNat : Rat) ∧ s - (s.floor.toNat : Rat) < 1 := by
  have hfl : 0 ≤ s.floor := Rat.le_floor_iff.mpr (by simpa using hs)
  have hc : ((s.floor.toNat : Int) : Rat) = (s.floor : Rat) := by
    rw [Int.toNat_of_nonneg hfl]
  have hc' : ((s.floor.toNat : Nat) : Rat) = (s.floor : Rat) := by
    rw [← hc]; rfl
  have h1 := Rat.floor_le s
  have h2 := Rat.lt_floor_add_one s
  rw [Rat.intCast_add] at h2
  have e1 : ((1 : Int) : Rat) = 1 := rfl
  rw [hc']
  grind

/-- **On a jump-free table the guard is dead code**: `lookupLocal` is the plain piecewise
    polynomial `lookupSmooth`, for every `x`. -/
theorem lookupLocal_eq_smooth (t : Array Rat) (x : Rat) (hn : 2 ≤ t.size) (hj : JumpFree t) :
    lookupLocal t x = lookupSmooth t x := by
  simp only [lookupLocal, lookupSmooth]
  have hz := clamp01_nonneg x
  generalize clamp01 x = z at hz
  have hN := one_le_size_sub_one t.size hn
  have hs : 0 ≤ z * ((t.size : Rat) - 1) := Rat.mul_nonneg hz (by grind)
  have hfb := frac_bounds (z * ((t.size : Rat) - 1)) hs
  generalize (z * ((t.size : Rat) - 1)) = s at hfb
  generalize hi : s.floor.toNat = i at hfb
  obtain ⟨⟨h00, h01, h10, h11⟩, ht0, ht1⟩ := hj
  simp only [quadEndSlopes] at h00 h01 h10 h11
  by_cases hlast : i ≥ t.size - 1
  · simp only [hlast, if_true]
  · simp only [hlast, if_false]
    by_cases h2 : i < 2
    · simp only [h2, if_true]
      have hcases : i = 0 ∨ i = 1 := by omega
      rcases hcases with h | h
      · subst h
        rw [quad_guard_redundant _ _ _ _ ht0 (by grind) (by grind) hfb.1 (by grind)]
      · subst h
        rw [quad_guard_redundant _ _ _ _ ht1 (by grind) (by grind) hfb.1 (by grind)]
    · simp only [h2, if_false]

/-- So on a jump-free table the shipped exact routine is that piecewise polynomial too. -/
theorem lookupExact_eq_smooth (t : Array Rat) (x : Rat) (hn : 2 ≤ t.size) (hj : JumpFree t)
    (h0 : 0 ≤ x) : lookupExact t x = lookupSmooth t x := by
  rw [← lookupLocal_eq_exact t x hn h0, lookupLocal_eq_smooth t x hn hj]

end SwmmXsect.V6
