import SwmmDynwave.Runoff
/-!
# Stage 4a: Green-Ampt infiltration in full (infil.c)

Transcribed over exact rationals:

| Lean          | C (tag v5.2.4)                         |
|---------------|----------------------------------------|
| `newtonLoop`  | infil.c `grnampt_getF2`, the Newton loop |
| `getF2`       | infil.c `grnampt_getF2`                |
| `gaSat`       | infil.c `grnampt_getSatInfil`          |
| `gaUnsat`     | infil.c `grnampt_getUnsatInfil`        |
| `gaInfil`     | infil.c `grnampt_getInfil`             |

`log` is a parameter of `getF2`; `getF2` is a parameter of `gaSat`,
`gaUnsat` and `gaInfil`. `Fumax`, `ks` and `lu` arrive already multiplied
by `InfilFactor` (or its square root), as the C computes them first.
The C's `0.01 * c1` is written `c1 / 100`.
-/
namespace SwmmDynwave

/-- The Newton loop of `grnampt_getF2`: at most `n` more iterations. -/
def newtonLoop (log : Rat → Rat) (f1 c1 c2 f2min : Rat) : Nat → Rat → Rat
  | 0, _ => f2min
  | n + 1, f2 =>
    let df2 := (f2 - f1 - c1 * log (f2 + c1) + c2) / (1 - c1 / (f2 + c1))
    if rabs df2 < 1/100000 then rmax f2 f2min
    else newtonLoop log f1 c1 c2 f2min n (f2 - df2)

/-- `grnampt_getF2`: cumulative infiltration at the end of a saturated step. -/
def getF2 (log : Rat → Rat) (f1 c1 ks ts : Rat) : Rat :=
  let f2min := f1 + ks * ts
  if c1 = 0 then f2min
  else if ts < 10 ∧ f1 > c1 / 100 then rmax (f1 + ks * (1 + c1 / f1) * ts) f2min
  else newtonLoop log f1 c1 (c1 * log (f1 + c1) - ks * ts) f2min 20 f1

theorem newtonLoop_ge (log : Rat → Rat) (f1 c1 c2 f2min : Rat) :
    ∀ n f2, f2min ≤ newtonLoop log f1 c1 c2 f2min n f2 := by
  intro n
  induction n with
  | zero => intro f2; exact Rat.le_refl
  | succ n ih =>
    intro f2
    unfold newtonLoop; dsimp only
    split
    · unfold rmax; split <;> grind
    · exact ih _

/-- **`getF2` never returns less than `f1 + ks * ts`**, whatever `log` returns. -/
theorem getF2_ge_min (log : Rat → Rat) (f1 c1 ks ts : Rat) :
    f1 + ks * ts ≤ getF2 log f1 c1 ks ts := by
  unfold getF2; dsimp only
  split
  · exact Rat.le_refl
  · split
    · unfold rmax; split <;> grind
    · exact newtonLoop_ge _ _ _ _ _ _ _

theorem one_sub_div {f c : Rat} (h : f + c ≠ 0) : 1 - c / (f + c) = f / (f + c) := by
  rw [Rat.div_def, Rat.div_def]
  have e : (f + c) * (f + c)⁻¹ = 1 := Rat.mul_inv_cancel _ h
  grind

/-- **The first Newton test looks at the explicit (Euler) step before taking
    it.** At `f2 = f1` the two `log` terms cancel whatever `log` is, so the first
    correction is `-ks*ts*(f1+c1)/f1`, the full Green-Ampt increment
    `ks*(1 + c1/f1)*ts`. When that increment is under the 0.00001 ft tolerance
    the loop exits with `f2 = f1` still, and `rmax` returns `f1 + ks*ts`:
    the suction term `c1/f1` is dropped for the step. -/
theorem getF2_tolerance_exit (log : Rat → Rat) (f1 c1 ks ts : Rat)
    (hc : c1 ≠ 0) (hd : ¬ (ts < 10 ∧ f1 > c1 / 100)) (hf : 0 < f1) (hc0 : 0 < c1)
    (hk : 0 ≤ ks * ts)
    (hsmall : ks * ts * ((f1 + c1) / f1) < 1/100000) :
    getF2 log f1 c1 ks ts = f1 + ks * ts := by
  unfold getF2; dsimp only
  rw [if_neg hc, if_neg hd]
  have hne : f1 + c1 ≠ 0 := by grind
  have hden : 1 - c1 / (f1 + c1) = f1 / (f1 + c1) := one_sub_div hne
  have hnum : f1 - f1 - c1 * log (f1 + c1) + (c1 * log (f1 + c1) - ks * ts) = -(ks * ts) := by grind
  have hq : (f1 / (f1 + c1))⁻¹ = (f1 + c1) / f1 := by
    rw [Rat.div_def, Rat.div_def, Rat.inv_mul_rev, Rat.inv_inv, Rat.mul_comm]
  have hdf : (f1 - f1 - c1 * log (f1 + c1) + (c1 * log (f1 + c1) - ks * ts)) / (1 - c1 / (f1 + c1))
      = -(ks * ts * ((f1 + c1) / f1)) := by
    rw [hnum, hden, Rat.div_def, hq]; grind
  have hpos : 0 ≤ ks * ts * ((f1 + c1) / f1) :=
    Rat.mul_nonneg hk (rat_div_nonneg (by grind) (Rat.le_of_lt hf))
  show newtonLoop log f1 c1 (c1 * log (f1 + c1) - ks * ts) (f1 + ks * ts) (19 + 1) f1 = f1 + ks * ts
  unfold newtonLoop; dsimp only
  rw [hdf]
  rw [if_pos (by unfold rabs; split <;> grind)]
  unfold rmax; split <;> grind

/-- An instance, checked by the kernel: suction head times moisture deficit
    `c1 = 0.2 ft`, cumulative infiltration `f1 = 0.04 ft`, `ks` of 0.1 mm/hr
    (1/10972800 ft/s) and a 10 s step. The Green-Ampt increment
    `ks*(1 + c1/f1)*ts` is six times what `getF2` returns. -/
theorem getF2_tolerance_example (log : Rat → Rat) :
    getF2 log (1/25) (1/5) (1/10972800) 10 = 1/25 + 1/1097280 := by
  rw [getF2_tolerance_exit log (1/25) (1/5) (1/10972800) 10 (by decide +kernel)
    (by decide +kernel) (by decide +kernel) (by decide +kernel) (by decide +kernel) (by decide +kernel)]
  decide +kernel

/-! ## The infiltration routines -/

structure GAState where
  IMD : Rat
  F : Rat
  Fu : Rat
  sat : Bool
  T : Rat

/-- `grnampt_getSatInfil`: (rate, new state). -/
def gaSat (getF2 : Rat → Rat → Rat → Rat → Rat) (S Fumax ks lu recov : Rat)
    (st : GAState) (tstep irate depth : Rat) : Rat × GAState :=
  let ia := irate + depth / tstep
  if ia < ZERO_R then (0, st)
  else
    let st1 := { st with T := 5400 / lu / recov }
    let c1 := (S + depth) * st1.IMD
    let F2 := getF2 st1.F c1 ks tstep
    let dF0 := F2 - st1.F
    let p : Rat × Bool := if dF0 > ia * tstep then (ia * tstep, false) else (dF0, st1.sat)
    let dF := p.1
    (dF / tstep, { st1 with sat := p.2, F := st1.F + dF, Fu := rmin (st1.Fu + dF) Fumax })

/-- `grnampt_getUnsatInfil` (`green` is `modelType == GREEN_AMPT`). -/
def gaUnsat (getF2 : Rat → Rat → Rat → Rat → Rat) (S Fumax ks lu recov imdMax : Rat) (green : Bool)
    (st : GAState) (tstep irate depth : Rat) : Rat × GAState :=
  let ia0 := irate + depth / tstep
  let ia := if ia0 < ZERO_R then 0 else ia0
  if ia = 0 then
    if st.Fu ≤ 0 then (0, st)
    else
      let kr := lu / 90000 * recov
      let dF := kr * Fumax * tstep
      let st1 := { st with F := st.F - dF, Fu := st.Fu - dF }
      if st1.Fu ≤ 0 then (0, { st1 with Fu := 0, F := 0, IMD := imdMax })
      else if st1.T ≤ 0 then (0, { st1 with IMD := (Fumax - st1.Fu) / lu, F := 0 })
      else (0, st1)
  else if ia ≤ ks then
    let dF := ia * tstep
    let st1 := { st with F := st.F + dF, Fu := rmin (st.Fu + dF) Fumax }
    if green ∧ st1.T ≤ 0 then (ia, { st1 with IMD := (Fumax - st1.Fu) / lu, F := 0 })
    else (ia, st1)
  else
    let st1 := { st with T := 5400 / lu / recov }
    let Fs := ks * (S + depth) * st1.IMD / (ia - ks)
    if st1.F > Fs then gaSat getF2 S Fumax ks lu recov { st1 with sat := true } tstep irate depth
    else if st1.F + ia * tstep < Fs then
      let dF := ia * tstep
      (ia, { st1 with F := st1.F + dF, Fu := rmin (st1.Fu + dF) Fumax })
    else
      let ts0 := tstep - (Fs - st1.F) / ia
      let ts := if ts0 ≤ 0 then 0 else ts0
      let c1 := (S + depth) * st1.IMD
      let F20 := getF2 Fs c1 ks ts
      let F2 := if F20 > Fs + ia * ts then Fs + ia * ts else F20
      let dF := F2 - st1.F
      (dF / tstep, { st1 with F := F2, Fu := rmin (st1.Fu + dF) Fumax, sat := true })

/-- `grnampt_getInfil`: count down the time to the next event, then branch. -/
def gaInfil (getF2 : Rat → Rat → Rat → Rat → Rat) (S Fumax ks lu recov imdMax : Rat) (green : Bool)
    (st : GAState) (tstep irate depth : Rat) : Rat × GAState :=
  let st1 := { st with T := st.T - tstep }
  if st1.sat then gaSat getF2 S Fumax ks lu recov st1 tstep irate depth
  else gaUnsat getF2 S Fumax ks lu recov imdMax green st1 tstep irate depth

theorem rat_div_le {a b c : Rat} (hb : 0 < b) (h : a ≤ b * c) : a / b ≤ c := by
  rw [Rat.div_def]
  have k := Rat.mul_le_mul_of_nonneg_right h (Rat.le_of_lt (Rat.inv_pos.mpr hb))
  have e : b * c * b⁻¹ = c := by
    rw [Rat.mul_comm b c, Rat.mul_assoc, Rat.mul_inv_cancel b (by grind), Rat.mul_one]
  rw [e] at k; exact k

theorem rat_mul_div_cancel {a b : Rat} (hb : b ≠ 0) : b * (a / b) = a := by
  rw [Rat.div_def, Rat.mul_comm a, ← Rat.mul_assoc, Rat.mul_inv_cancel b hb, Rat.one_mul]

/-- `grnampt_getSatInfil` returns a rate between 0 and the water available,
    `irate + depth/tstep`, given only that `getF2` honours its floor. -/
theorem gaSat_bounds (getF2 : Rat → Rat → Rat → Rat → Rat)
    (hF2 : ∀ f1 c1 k t, f1 + k * t ≤ getF2 f1 c1 k t)
    (S Fumax ks lu recov : Rat) (st : GAState) (tstep irate depth : Rat)
    (hdt : 0 < tstep) (hks : 0 ≤ ks) :
    0 ≤ (gaSat getF2 S Fumax ks lu recov st tstep irate depth).1 ∧
    (gaSat getF2 S Fumax ks lu recov st tstep irate depth).1 ≤ rmax (irate + depth / tstep) 0 := by
  unfold gaSat; dsimp only
  have hmx : ∀ x : Rat, x ≤ rmax x 0 := by intro x; unfold rmax; split <;> grind
  split
  · refine ⟨Rat.le_refl, ?_⟩; unfold rmax; split <;> grind
  · rename_i hia
    have hkt : 0 ≤ ks * tstep := Rat.mul_nonneg hks (Rat.le_of_lt hdt)
    have hF := hF2 st.F ((S + depth) * st.IMD) ks tstep
    generalize getF2 st.F ((S + depth) * st.IMD) ks tstep = F2 at hF ⊢
    generalize irate + depth / tstep = ia at hia ⊢
    have hia0 : 0 < ia := by unfold ZERO_R at hia; grind
    split
    · dsimp only
      have e : ia * tstep / tstep = ia := by
        rw [Rat.mul_comm]; exact (by rw [Rat.div_def, Rat.mul_comm, ← Rat.mul_assoc,
          Rat.inv_mul_cancel tstep (by grind), Rat.one_mul])
      rw [e]; exact ⟨Rat.le_of_lt hia0, hmx ia⟩
    · rename_i hle
      dsimp only
      refine ⟨rat_div_nonneg (by grind) (Rat.le_of_lt hdt), ?_⟩
      exact Rat.le_trans (rat_div_le hdt (by grind)) (hmx ia)

/-- `grnampt_getUnsatInfil` returns a rate between 0 and the water available. -/
theorem gaUnsat_bounds (getF2 : Rat → Rat → Rat → Rat → Rat)
    (hF2 : ∀ f1 c1 k t, f1 + k * t ≤ getF2 f1 c1 k t)
    (S Fumax ks lu recov imdMax : Rat) (green : Bool) (st : GAState) (tstep irate depth : Rat)
    (hdt : 0 < tstep) (hks : 0 ≤ ks) :
    0 ≤ (gaUnsat getF2 S Fumax ks lu recov imdMax green st tstep irate depth).1 ∧
    (gaUnsat getF2 S Fumax ks lu recov imdMax green st tstep irate depth).1
      ≤ rmax (irate + depth / tstep) 0 := by
  have hmx : ∀ x : Rat, x ≤ rmax x 0 := by intro x; unfold rmax; split <;> grind
  have z0 : (0 : Rat) ≤ rmax (irate + depth / tstep) 0 := by unfold rmax; split <;> grind
  unfold gaUnsat; dsimp only
  generalize hia0 : irate + depth / tstep = ia0 at z0 hmx ⊢
  have hcl : (if ia0 < ZERO_R then 0 else ia0) = 0 ∨
      ((if ia0 < ZERO_R then 0 else ia0) = ia0 ∧ ZERO_R ≤ ia0) := by
    split
    · exact Or.inl rfl
    · exact Or.inr ⟨rfl, by grind⟩
  generalize (if ia0 < ZERO_R then 0 else ia0) = ia at hcl ⊢
  split
  · split
    · exact ⟨Rat.le_refl, z0⟩
    · split
      · exact ⟨Rat.le_refl, z0⟩
      · split <;> exact ⟨Rat.le_refl, z0⟩
  · rename_i hne
    have hiaeq : ia = ia0 := by grind
    have hia : 0 < ia0 := by unfold ZERO_R at hcl; grind
    subst hiaeq
    split
    · split <;> exact ⟨Rat.le_of_lt hia, hmx ia⟩
    · rename_i hgt
      try dsimp only
      split
      · have := gaSat_bounds getF2 hF2 S Fumax ks lu recov
          { st with T := 5400 / lu / recov, sat := true } tstep irate depth hdt hks
        rw [hia0] at this; exact this
      · split
        · exact ⟨Rat.le_of_lt hia, hmx ia⟩
        · rename_i hnotF hnotlt
          dsimp only
          generalize ks * (S + depth) * st.IMD / (ia - ks) = Fs at hnotF hnotlt ⊢
          have hFle : st.F ≤ Fs := by grind
          have hreach : Fs - st.F ≤ ia * tstep := by grind
          have hq : ia * ((Fs - st.F) / ia) = Fs - st.F := rat_mul_div_cancel (by grind)
          have hqle : (Fs - st.F) / ia ≤ tstep := rat_div_le hia (by grind)
          generalize hq0 : (Fs - st.F) / ia = q at hq hqle
          have hts : (if tstep - q ≤ 0 then 0 else tstep - q) = tstep - q := by split <;> grind
          rw [hts]
          have hkt : 0 ≤ ks * (tstep - q) := Rat.mul_nonneg hks (by grind)
          have hiat : 0 ≤ ia * (tstep - q) := Rat.mul_nonneg (Rat.le_of_lt hia) (by grind)
          have hia_ts : ia * (tstep - q) = ia * tstep - (Fs - st.F) := by
            rw [← hq]; grind
          have hF := hF2 Fs ((S + depth) * st.IMD) ks (tstep - q)
          generalize getF2 Fs ((S + depth) * st.IMD) ks (tstep - q) = F20 at hF ⊢
          have hlo : Fs ≤ (if F20 > Fs + ia * (tstep - q) then Fs + ia * (tstep - q) else F20) := by
            split <;> grind
          have hhi : (if F20 > Fs + ia * (tstep - q) then Fs + ia * (tstep - q) else F20)
              ≤ Fs + ia * (tstep - q) := by split <;> grind
          generalize (if F20 > Fs + ia * (tstep - q) then Fs + ia * (tstep - q) else F20) = F2 at hlo hhi ⊢
          refine ⟨rat_div_nonneg (by grind) (Rat.le_of_lt hdt), ?_⟩
          exact Rat.le_trans (rat_div_le hdt (by grind)) (hmx ia)

/-- **Green-Ampt infiltration is between 0 and the water available**
    (`irate + depth/tstep`, or 0 when that is negative), in every branch of
    `grnampt_getInfil`, for any `getF2` that honours its floor `f1 + ks*ts`
    (which `getF2_ge_min` proves of the C's own `getF2`, for any `log`). -/
theorem gaInfil_bounds (log : Rat → Rat)
    (S Fumax ks lu recov imdMax : Rat) (green : Bool) (st : GAState) (tstep irate depth : Rat)
    (hdt : 0 < tstep) (hks : 0 ≤ ks) :
    0 ≤ (gaInfil (getF2 log) S Fumax ks lu recov imdMax green st tstep irate depth).1 ∧
    (gaInfil (getF2 log) S Fumax ks lu recov imdMax green st tstep irate depth).1
      ≤ rmax (irate + depth / tstep) 0 := by
  have hF2 : ∀ f1 c1 k t, f1 + k * t ≤ getF2 log f1 c1 k t := fun f1 c1 k t => getF2_ge_min log f1 c1 k t
  unfold gaInfil; dsimp only
  split
  · exact gaSat_bounds _ hF2 _ _ _ _ _ _ _ _ _ hdt hks
  · exact gaUnsat_bounds _ hF2 _ _ _ _ _ _ _ _ _ _ _ hdt hks
