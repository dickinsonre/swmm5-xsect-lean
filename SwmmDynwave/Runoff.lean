import SwmmDynwave.KinWave
/-!
# Stage 3: subcatchment runoff (subcatch.c, infil.c)

Transcribed over exact rationals:

| Lean                 | C (tag v5.2.4)                                  |
|----------------------|-------------------------------------------------|
| `pondedDepth`        | subcatch.c `updatePondedDepth`                  |
| `subareaRunoffRate`  | subcatch.c `findSubareaRunoff`                  |
| `subareaStep`        | subcatch.c `getSubareaRunoff`                   |
| `hortonRate`         | infil.c `horton_getInfil`, wet branch, Fmax = 0 |
| `curveNumberLimit`   | infil.c `curvenum_getInfil`, the final limit    |

Parameters: the ODE solver `odesolve_integrate` (`ode d ix tx` is the depth
after integrating `dd/dt = ix - alpha (d - Dstore)^(5/3)` for `tx` seconds),
`pow(x, 1.6666667)`, and `exp`.
-/
namespace SwmmDynwave

def ZERO_R : Rat := 1/10000000000          -- consts.h ZERO = 1.e-10

/-- `updatePondedDepth`: returns (new depth, time over which runoff occurs). -/
def pondedDepth (ode : Rat → Rat → Rat → Rat) (alpha dStore depth ix dt : Rat) : Rat × Rat :=
  let r : Rat × Rat :=
    if depth + ix * dt ≤ dStore then (depth + ix * dt, dt)
    else
      let filled : Rat × Rat :=                       -- fill depression storage first
        if dStore - depth > 0 ∧ ix > 0 then (dStore, dt - (dStore - depth) / ix) else (depth, dt)
      if alpha > 0 ∧ filled.2 > 0 then (ode filled.1 ix filled.2, filled.2)
      else
        let tx := if filled.2 < 0 then 0 else filled.2
        (filled.1 + ix * tx, tx)
  ((if r.1 < 0 then 0 else r.1), r.2)

/-- `findSubareaRunoff`: returns (runoff rate, depth afterwards). -/
def subareaRunoffRate (pow53 : Rat → Rat) (alpha dStore n depth tRunoff : Rat) : Rat × Rat :=
  let x := depth - dStore
  if x > ZERO_R then
    if n > 0 then (alpha * pow53 x, depth) else (x / tRunoff, dStore)
  else (0, depth)

structure SubareaOut where
  depth : Rat
  runoff : Rat          -- ft/s
  vEvap : Rat           -- volume credited to evaporation
  vInfil : Rat          -- volume credited to infiltration
  vOutflow : Rat
  surfMoisture : Rat    -- water available over the step, as a rate

/-- `getSubareaRunoff` for one subarea (no snow, no monthly adjustment).
    `infil` is what the infiltration routine returned for this step. -/
def subareaStep (ode : Rat → Rat → Rat → Rat) (pow53 : Rat → Rat) (alpha dStore n fOutlet area depth inflow precip evap infil dt : Rat) :
    SubareaOut :=
  let surfMoisture0 := depth / dt
  let surfEvap := rmin surfMoisture0 evap
  let inflow1 := inflow + precip
  let surfMoisture := surfMoisture0 + inflow1
  let st : Rat × Rat :=
    if surfEvap + infil ≥ surfMoisture then (0, dt)
    else pondedDepth ode alpha dStore depth (inflow1 - (surfEvap + infil)) dt
  let ro := subareaRunoffRate pow53 alpha dStore n st.1 st.2
  { depth := ro.2, runoff := ro.1, vEvap := surfEvap * area * dt, vInfil := infil * area * dt,
    vOutflow := fOutlet * ro.1 * area * dt, surfMoisture := surfMoisture }

/-! ## Signs -/

theorem pondedDepth_nonneg (ode : Rat → Rat → Rat → Rat) (alpha dStore depth ix dt : Rat) :
    0 ≤ (pondedDepth ode alpha dStore depth ix dt).1 := by
  unfold pondedDepth; dsimp only
  generalize (if depth + ix * dt ≤ dStore then (depth + ix * dt, dt) else _) = r
  split <;> grind

theorem rat_div_lt {a b c : Rat} (hb : 0 < b) (h : a < b * c) : a / b < c := by
  rw [Rat.div_def]
  have k := Rat.mul_lt_mul_of_pos_right h (Rat.inv_pos.mpr hb)
  have e : b * c * b⁻¹ = c := by
    rw [Rat.mul_comm b c, Rat.mul_assoc, Rat.mul_inv_cancel b (by grind), Rat.mul_one]
  rw [e] at k; exact k

/-- **The time over which runoff occurs is always positive** when the step is,
    so `findSubareaRunoff`'s `xDepth / tRunoff` (Manning's n = 0) never divides
    by zero. -/
theorem pondedDepth_time_pos (ode : Rat → Rat → Rat → Rat) (alpha dStore depth ix dt : Rat)
    (hdt : 0 < dt) : 0 < (pondedDepth ode alpha dStore depth ix dt).2 := by
  unfold pondedDepth; dsimp only
  by_cases c1 : depth + ix * dt ≤ dStore
  · rw [if_pos c1]; exact hdt
  · rw [if_neg c1]
    by_cases c2 : dStore - depth > 0 ∧ ix > 0
    · have hlt : (dStore - depth) / ix < dt := rat_div_lt c2.2 (by grind)
      rw [if_pos c2]; dsimp only
      split
      · dsimp only; grind
      · dsimp only; split <;> grind
    · rw [if_neg c2]; dsimp only
      split
      · exact hdt
      · dsimp only; split <;> grind

theorem runoffRate_nonneg (pow53 : Rat → Rat) (hp : ∀ x, 0 ≤ pow53 x) {alpha dStore n d t : Rat}
    (ha : 0 ≤ alpha) (hd : 0 ≤ dStore) (hdep : 0 ≤ d) (ht : 0 < t) :
    0 ≤ (subareaRunoffRate pow53 alpha dStore n d t).1 ∧ 0 ≤ (subareaRunoffRate pow53 alpha dStore n d t).2 := by
  unfold subareaRunoffRate; dsimp only
  split
  · rename_i hx
    split
    · exact ⟨Rat.mul_nonneg ha (hp _), hdep⟩
    · exact ⟨rat_div_nonneg (by unfold ZERO_R at hx; grind) (Rat.le_of_lt ht), hd⟩
  · exact ⟨Rat.le_refl, hdep⟩

/-- **Ponded depth and runoff are never negative**, for any ODE solver output,
    when `alpha`, depression storage and `pow` are not negative. -/
theorem subareaStep_nonneg (ode : Rat → Rat → Rat → Rat) (pow53 : Rat → Rat) (hp : ∀ x, 0 ≤ pow53 x)
    (alpha dStore n fOutlet area depth inflow precip evap infil dt : Rat)
    (ha : 0 ≤ alpha) (hd : 0 ≤ dStore) (hdt : 0 < dt) :
    0 ≤ (subareaStep ode pow53 alpha dStore n fOutlet area depth inflow precip evap infil dt).runoff ∧
    0 ≤ (subareaStep ode pow53 alpha dStore n fOutlet area depth inflow precip evap infil dt).depth := by
  unfold subareaStep; dsimp only
  split
  · exact runoffRate_nonneg pow53 hp ha hd Rat.le_refl hdt
  · exact runoffRate_nonneg pow53 hp ha hd (pondedDepth_nonneg _ _ _ _ _ _) (pondedDepth_time_pos _ _ _ _ _ _ hdt)

/-! ## Finding 8: losses counted twice on the last ponded water -/

/-- **Evaporation and infiltration can both be charged for the same ponded
    water.** `surfEvap` comes out of the ponded depth, and the infiltration
    routines also count the ponded depth as available (`fa = irate + depth/tstep`).
    When the two together exceed the water available, `getSubareaRunoff` sets the
    depth to zero but still adds both full amounts to `Vevap` and `Vinfil`.
    Here 0.003 ft of ponded water, no rain, 1e-5 ft/s evaporation and the
    infiltration a Horton or Green-Ampt soil would return (all the water,
    0.003 ft / 300 s) over 1 ft2: 0.006 ft3 of losses are booked against
    0.003 ft3 of water. -/
theorem losses_double_count :
    let o := subareaStep (fun _ _ _ => 0) (fun _ => 0) 1 0 (1/50) 1 1 (3/1000) 0 0 (1/100000) (1/100000) 300
    o.depth = 0 ∧ o.runoff = 0 ∧ o.vEvap + o.vInfil = 6/1000 := by
  decide +kernel

/-- In general the extra loss booked is `surfEvap + infil - surfMoisture`
    (times area and step), and never more than the evaporation, provided the
    infiltration routine does not return more than the water available. -/
theorem losses_overcount_bound (ode : Rat → Rat → Rat → Rat) (pow53 : Rat → Rat)
    (alpha dStore n fOutlet area depth inflow precip evap infil dt : Rat)
    (hev : 0 ≤ evap) (hin : infil ≤ depth / dt + (inflow + precip)) :
    rmin (depth / dt) evap + infil - (depth / dt + (inflow + precip)) ≤ rmin (depth / dt) evap := by
  grind

/-! ## Horton -/

/-- `horton_getInfil` when water is available (`fa > ZERO`), with `expTp` and
    `expT1` the two values of `exp(-kd*tp)` and `exp(-kd*(tp+tstep))` (the
    Newton update of `tp` does not change the returned rate). -/
def hortonRate (f0 fmin kd tp dt fa fMax fe expTp expT1 : Rat) : Rat :=
  let df := f0 - fmin
  if df == 0 ∨ kd == 0 then rmax 0 (rmin f0 fa)
  else
    let tlim := 16 / kd
    let FpF1 : Rat × Rat :=
      if tp ≥ tlim then (fmin * tp + df / kd, fmin * tp + df / kd + fmin * dt)
      else (fmin * tp + df / kd * (1 - expTp), fmin * (tp + dt) + df / kd * (1 - expT1))
    let fp1 := rmax ((FpF1.2 - FpF1.1) / dt) fmin
    let fp2 := if fp1 > fa then fa else fp1
    if fMax > 0 then
      rmax (if fe + fp2 * dt > fMax then (fMax - fe) / dt else fp2) 0
    else fp2

/-- **Horton infiltration never exceeds the water available and is never
    negative**, whatever the exponentials evaluate to. -/
theorem hortonRate_bounds (f0 fmin kd tp dt fa fMax fe expTp expT1 : Rat)
    (hfa : 0 < fa) (hfmin : 0 ≤ fmin) (hdt : 0 < dt) (hfe : fe ≤ fMax ∨ fMax ≤ 0) :
    0 ≤ hortonRate f0 fmin kd tp dt fa fMax fe expTp expT1 ∧
    hortonRate f0 fmin kd tp dt fa fMax fe expTp expT1 ≤ fa := by
  unfold hortonRate; dsimp only
  split
  · unfold rmax rmin; constructor <;> (repeat' split) <;> grind
  · generalize hF : (if tp ≥ 16 / kd then _ else _ : Rat × Rat) = F
    have hp1 : fmin ≤ rmax ((F.2 - F.1) / dt) fmin := by unfold rmax; split <;> grind
    generalize rmax ((F.2 - F.1) / dt) fmin = fp1 at hp1
    have h2 : 0 ≤ (if fp1 > fa then fa else fp1) ∧ (if fp1 > fa then fa else fp1) ≤ fa := by
      split <;> constructor <;> grind
    generalize (if fp1 > fa then fa else fp1) = fp2 at h2
    split
    · rename_i hm
      have hfe' : fe ≤ fMax := by grind
      unfold rmax
      split
      · constructor
        · grind
        · split
          · rename_i hx
            -- (fMax - fe)/dt < fp2 because fe + fp2*dt > fMax
            have : (fMax - fe) / dt < fp2 := rat_div_lt hdt (by grind)
            grind
          · grind
      · constructor <;> split <;> grind
    · exact h2

/-! ## Curve number -/

structure CNState where
  P : Rat
  F : Rat
  f : Rat
  Se : Rat
  S : Rat
  T : Rat
  deriving DecidableEq

/-- `curvenum_getInfil`, infil.c, all of it. `irate` is rainfall, `depth` the
    ponded depth plus runon volume. Returns (rate, new state). -/
def curveNumber (sMax regen tMax recovery : Rat) (st : CNState) (dt irate depth : Rat) : Rat × CNState :=
  let fa := irate + depth / dt
  let r : Rat × CNState :=
    if irate > ZERO_R then
      let st1 : CNState := if st.T ≥ tMax then { st with P := 0, F := 0, f := 0, Se := st.S } else st
      let st2 : CNState := { st1 with T := 0, P := st1.P + irate * dt }
      let F1 := st2.P * (1 - st2.P / (st2.P + st2.Se))
      let f1 := (F1 - st2.F) / dt
      ((if f1 < 0 ∨ st2.S ≤ 0 then 0 else f1), st2)
    else
      if depth > 4167/1000000 ∧ st.S > 0 then     -- MIN_TOTAL_DEPTH = 0.004167 ft (consts.h 53)
        ((if st.f * dt > st.S then st.S / dt else st.f), st)
      else (0, { st with T := st.T + dt })
  let f1 := r.1
  let st3 := r.2
  if f1 > 0 then
    let f2 := rmax (rmin f1 fa) 0
    let st4 : CNState := { st3 with F := st3.F + f2 * dt }
    let st5 : CNState := if regen > 0 then { st4 with S := rmax (st4.S - f2 * dt) 0 } else st4
    (f2, { st5 with f := f2 })
  else
    let st4 : CNState := { st3 with S := rmin (st3.S + regen * sMax * dt * recovery) sMax }
    (f1, { st4 with f := f1 })

/-- **Curve number infiltration is between 0 and the water available**, and
    the remaining storage `S` stays between 0 and `Smax`. -/
theorem ifneg_nonneg (x : Rat) (c : Prop) [Decidable c] : 0 ≤ (if x < 0 ∨ c then 0 else x) := by
  split
  · exact Rat.le_refl
  · grind

/-- The first part of `curvenum_getInfil` leaves `S` unchanged. -/
theorem curveNumber_pre_S (tMax : Rat) (st : CNState) (dt irate depth : Rat) :
    (if irate > ZERO_R then
      let st1 : CNState := if st.T ≥ tMax then { st with P := 0, F := 0, f := 0, Se := st.S } else st
      let st2 : CNState := { st1 with T := 0, P := st1.P + irate * dt }
      let F1 := st2.P * (1 - st2.P / (st2.P + st2.Se))
      let f1 := (F1 - st2.F) / dt
      ((if f1 < 0 ∨ st2.S ≤ 0 then 0 else f1), st2)
    else
      if depth > 4167/1000000 ∧ st.S > 0 then
        ((if st.f * dt > st.S then st.S / dt else st.f), st)
      else ((0 : Rat), { st with T := st.T + dt })).2.S = st.S := by
  split
  · dsimp only; split <;> rfl
  · split <;> rfl

theorem curveNumber_rate_nonneg (sMax regen tMax recovery : Rat) (st : CNState) (dt irate depth : Rat)
    (hdt : 0 < dt) (hf : 0 ≤ st.f) (hS : 0 ≤ st.S) :
    0 ≤ (if irate > ZERO_R then
      let st1 : CNState := if st.T ≥ tMax then { st with P := 0, F := 0, f := 0, Se := st.S } else st
      let st2 : CNState := { st1 with T := 0, P := st1.P + irate * dt }
      let F1 := st2.P * (1 - st2.P / (st2.P + st2.Se))
      let f1 := (F1 - st2.F) / dt
      ((if f1 < 0 ∨ st2.S ≤ 0 then 0 else f1), st2)
    else
      if depth > 4167/1000000 ∧ st.S > 0 then
        ((if st.f * dt > st.S then st.S / dt else st.f), st)
      else ((0 : Rat), { st with T := st.T + dt })).1 := by
  split
  · dsimp only; exact ifneg_nonneg _ _
  · split
    · dsimp only; split
      · exact rat_div_nonneg hS (Rat.le_of_lt hdt)
      · exact hf
    · exact Rat.le_refl

/-- **Curve number infiltration is between 0 and the water available**, and
    the remaining storage `S` stays between 0 and `Smax`, given that the
    previous rate was not negative (it never is, by this theorem). -/
theorem curveNumber_bounds (sMax regen tMax recovery : Rat) (st : CNState) (dt irate depth : Rat)
    (hdt : 0 < dt) (hfa : 0 ≤ irate + depth / dt) (hf : 0 ≤ st.f) (hS : 0 ≤ st.S) (hSm : st.S ≤ sMax)
    (hr : 0 ≤ regen * sMax * dt * recovery) :
    let o := curveNumber sMax regen tMax recovery st dt irate depth
    0 ≤ o.1 ∧ o.1 ≤ irate + depth / dt ∧ 0 ≤ o.2.S ∧ o.2.S ≤ sMax ∧ 0 ≤ o.2.f := by
  have h0 := curveNumber_rate_nonneg sMax regen tMax recovery st dt irate depth hdt hf hS
  intro o
  simp only [o, curveNumber]
  have hS0 := curveNumber_pre_S tMax st dt irate depth
  generalize (if irate > ZERO_R then _ else _ : Rat × CNState) = r at h0 hS0 ⊢
  split
  · rename_i hpos
    have hf2 : 0 ≤ rmax (rmin r.1 (irate + depth / dt)) 0 := by unfold rmax; split <;> grind
    have hf2' : rmax (rmin r.1 (irate + depth / dt)) 0 ≤ irate + depth / dt := by
      unfold rmax rmin; (repeat' split) <;> grind
    generalize rmax (rmin r.1 (irate + depth / dt)) 0 = f2 at hf2 hf2' ⊢
    have hfd : 0 ≤ f2 * dt := Rat.mul_nonneg hf2 (Rat.le_of_lt hdt)
    refine ⟨hf2, hf2', ?_, ?_, hf2⟩
    · split
      · dsimp only; unfold rmax; split <;> grind
      · dsimp only; grind
    · split
      · dsimp only; unfold rmax; split <;> grind
      · dsimp only; grind
  · rename_i hnp
    have hr0 : r.1 = 0 := by grind
    refine ⟨h0, by grind, ?_, ?_, h0⟩
    · dsimp only; unfold rmin; split <;> grind
    · dsimp only; unfold rmin; split <;> grind

/-! ## The subcatchment loops in `runoff_execute` -/

section Order
variable {ι S : Type} [DecidableEq ι]

/-- `for j in order: Subcatch[target j].runon += oldRunoff[j]` (`subcatch_getRunon`),
    where `g j` is the addition for a subcatchment that drains to another one and
    the identity otherwise. -/
def runonLoop (target : ι → ι) (g : ι → S → S) (order : List ι) (s : ι → S) : ι → S :=
  order.foldl (fun s j => modify s (target j) (g j)) s

theorem runonLoop_perm (target : ι → ι) (g : ι → S → S) (hc : ∀ a b x, g a (g b x) = g b (g a x))
    {l₁ l₂ : List ι} (h : l₁.Perm l₂) (s : ι → S) :
    runonLoop target g l₁ s = runonLoop target g l₂ s := by
  unfold runonLoop
  exact h.foldl_eq' (fun a _ b _ z => modify_comm z (target a) (target b) (g a) (g b) (hc a b)) s

/-- **Subcatchment order does not change runoff** in exact arithmetic: the runon
    loop only adds last step's runoff into each outlet subcatchment, and the
    runoff loop works on each subcatchment's own state. -/
theorem runoffExecute_perm (target : ι → ι) (g : ι → S → S) (hc : ∀ a b x, g a (g b x) = g b (g a x))
    (compute : ι → S → S) {l₁ l₂ r₁ r₂ : List ι} (hl : l₁.Perm l₂) (hr : r₁.Perm r₂) (hnd : r₁.Nodup)
    (s : ι → S) :
    sweep compute r₁ (runonLoop target g l₁ s) = sweep compute r₂ (runonLoop target g l₂ s) := by
  rw [runonLoop_perm target g hc hl, sweep_perm compute hr hnd]

end Order

end SwmmDynwave
