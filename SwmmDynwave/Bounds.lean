import SwmmDynwave.Stage1
/-!
# Signs in the momentum equation (EPA SWMM 5.2.4, dwflow.c 164-292)

`dqdh` is how much a conduit's flow changes per unit change of head at its ends.
The engine adds it up at every node (`Xnode[i].sumdqdh`, dynwave.c 579-580) and
divides by the sum when the node is surcharged (dynwave.c 725-735). This file
proves that `dqdh` is never negative, that the friction denominator
`1 + dq1` is never below 1, and what follows for the surcharged node update.
-/
namespace SwmmDynwave

/-! ## Rational helpers (core Lean has no `div_nonneg` for `Rat`) -/

theorem rat_inv_nonneg {x : Rat} (h : 0 ≤ x) : 0 ≤ x⁻¹ := by
  by_cases hx : x = 0
  · subst hx; simp; exact Rat.le_refl
  · exact Rat.le_of_lt (Rat.inv_pos.mpr (by grind))

theorem rat_div_nonneg {x y : Rat} (hx : 0 ≤ x) (hy : 0 ≤ y) : 0 ≤ x / y := by
  rw [Rat.div_def]; exact Rat.mul_nonneg hx (rat_inv_nonneg hy)

theorem gravity_nonneg : 0 ≤ GRAVITY := by unfold GRAVITY; grind

theorem rabs_nonneg (x : Rat) : 0 ≤ rabs x := by
  unfold rabs; split <;> grind

/-! ## The weights lie in [0, 1] -/

theorem froudeWeight_nonneg (f : Rat) : 0 ≤ froudeWeight f := by
  unfold froudeWeight; split
  · decide
  · split
    · decide
    · grind

theorem froudeWeight_le_one (f : Rat) : froudeWeight f ≤ 1 := by
  unfold froudeWeight; split
  · decide
  · split
    · decide
    · grind

/-- `blend` stays between its two ends when the weight is in [0, 1]. -/
theorem blend_nonneg {x y rho : Rat} (hx : 0 ≤ x) (hy : 0 ≤ y) (h0 : 0 ≤ rho) (h1 : rho ≤ 1) :
    0 ≤ blend x y rho := by
  unfold blend
  have a : 0 ≤ (1 - rho) * x := Rat.mul_nonneg (by grind) hx
  have b : 0 ≤ rho * y := Rat.mul_nonneg h0 hy
  grind

theorem blend_pos {x y rho : Rat} (hx : 0 < x) (hy : 0 < y) (h0 : 0 ≤ rho) (h1 : rho ≤ 1) :
    0 < blend x y rho := by
  unfold blend
  have b : 0 ≤ rho * y := Rat.mul_nonneg h0 (Rat.le_of_lt hy)
  by_cases hr : rho = 1
  · subst hr; grind
  · have a : 0 < (1 - rho) * x := Rat.mul_pos (by grind) hx
    grind

theorem blend_le_rmax {x y rho : Rat} (h0 : 0 ≤ rho) (h1 : rho ≤ 1) : blend x y rho ≤ rmax x y := by
  unfold blend rmax
  split
  · have : 0 ≤ rho * (x - y) := Rat.mul_nonneg h0 (by grind)
    grind
  · have : 0 ≤ (1 - rho) * (y - x) := Rat.mul_nonneg (by grind) (by grind)
    grind

/-- The upstream weight `rho` of dwflow.c 198-199 is in [0, 1], whatever the flow state. -/
theorem upWeight_mem (m : MomentumIn) (f : Rat) :
    let rho : Rat := if !m.isFull ∧ m.qLast > 0 ∧ m.h1 ≥ m.h2 then froudeWeight f else 1
    0 ≤ rho ∧ rho ≤ 1 := by
  intro rho
  by_cases h : (!m.isFull ∧ m.qLast > 0 ∧ m.h1 ≥ m.h2)
  · simp only [rho, if_pos h]; exact ⟨froudeWeight_nonneg f, froudeWeight_le_one f⟩
  · simp only [rho, if_neg h]; exact ⟨by grind, Rat.le_refl⟩

/-! ## The friction denominator -/

/-- The physical facts the theorems need about one conduit's inputs. In the
    engine: the step and Manning's roughness are not negative, length is
    positive (`modLength`), there is at least no negative number of barrels,
    areas are not negative, and the hydraulic radius of a wet section
    (depth at least FUDGE) is positive. `pow133` stands for `pow(x, 1.33333)`,
    which is positive for positive x. -/
structure MomentumOk (pow133 : Rat → Rat) (m : MomentumIn) : Prop where
  dt : 0 ≤ m.dt
  rough : 0 ≤ m.roughFactor
  length : 0 < m.length
  barrels : 0 ≤ m.barrels
  a1 : 0 ≤ m.a1
  aMid : 0 ≤ m.aMid
  r1 : 0 < m.r1
  rMid : 0 < m.rMid
  pow : ∀ x, 0 < x → 0 < pow133 x

/-- `pow(rWtd, 1.33333)` is always taken of a positive number: no NaN from a
    negative base and no division by zero in `dq1`. -/
theorem rWtd_pos {pow133 : Rat → Rat} {m : MomentumIn} (hm : MomentumOk pow133 m) (f : Rat) :
    0 < blend m.r1 m.rMid
      (if !m.isFull ∧ m.qLast > 0 ∧ m.h1 ≥ m.h2 then froudeWeight f else 1) := by
  have h := upWeight_mem m f
  exact blend_pos hm.r1 hm.rMid h.1 h.2

theorem friction_nonneg {pow133 : Rat → Rat} {m : MomentumIn} (hm : MomentumOk pow133 m)
    {rWtd : Rat} (hr : 0 < rWtd) (v : Rat) :
    0 ≤ friction pow133 m.dt m.roughFactor rWtd v := by
  unfold friction
  exact Rat.mul_nonneg (rat_div_nonneg (Rat.mul_nonneg hm.dt hm.rough)
    (Rat.le_of_lt (hm.pow rWtd hr))) (rabs_nonneg v)

/-- **The momentum denominator is at least 1** (dwflow.c 239), for every
    velocity and Froude number the code can reach. So `q` and `dqdh` are
    never divided by zero and friction can only shrink them. -/
theorem denom_ge_one {pow133 : Rat → Rat} {m : MomentumIn} (hm : MomentumOk pow133 m)
    (f v : Rat) :
    1 ≤ 1 + friction pow133 m.dt m.roughFactor
      (blend m.r1 m.rMid (if !m.isFull ∧ m.qLast > 0 ∧ m.h1 ≥ m.h2 then froudeWeight f else 1)) v := by
  have := friction_nonneg hm (rWtd_pos hm f) v
  grind

/-! ## `dqdh` -/

/-- The wet-conduit `dqdh` (dwflow.c 243) is between 0 and the friction-free
    value `GRAVITY * dt * aWtd / length * barrels`. -/
theorem wet_dqdh_bounds {pow133 : Rat → Rat} {m : MomentumIn} (hm : MomentumOk pow133 m)
    {rho : Rat} (h0 : 0 ≤ rho) (h1 : rho ≤ 1) (v : Rat) :
    let aWtd := blend m.a1 m.aMid rho
    let denom := 1 + friction pow133 m.dt m.roughFactor (blend m.r1 m.rMid rho) v
    0 ≤ 1 / denom * GRAVITY * m.dt * aWtd / m.length * m.barrels ∧
    1 / denom * GRAVITY * m.dt * aWtd / m.length * m.barrels ≤
      GRAVITY * m.dt * aWtd / m.length * m.barrels := by
  intro aWtd denom
  have hd : 1 ≤ denom := by
    have := friction_nonneg hm (blend_pos hm.r1 hm.rMid h0 h1) v; grind
  have hfree : 0 ≤ GRAVITY * m.dt * aWtd / m.length * m.barrels :=
    Rat.mul_nonneg (rat_div_nonneg (Rat.mul_nonneg (Rat.mul_nonneg gravity_nonneg hm.dt)
      (blend_nonneg hm.a1 hm.aMid h0 h1)) (Rat.le_of_lt hm.length)) hm.barrels
  have hinv0 : 0 ≤ 1 / denom := rat_div_nonneg (by decide) (by grind)
  have hinv1 : 1 / denom ≤ 1 := by
    rw [Rat.div_def, Rat.one_mul]
    have hpos : 0 < denom := by grind
    have e : denom * denom⁻¹ = 1 := Rat.mul_inv_cancel denom (by grind)
    have : 0 < denom⁻¹ := Rat.inv_pos.mpr hpos
    -- denom ≥ 1 and denom * denom⁻¹ = 1 give denom⁻¹ ≤ 1
    have k : 1 * denom⁻¹ ≤ denom * denom⁻¹ := Rat.mul_le_mul_of_nonneg_right hd (Rat.le_of_lt this)
    grind
  -- reassociate: 1/denom * G * dt * aWtd / L * B = (1/denom) * (G * dt * aWtd / L * B)
  have assoc : 1 / denom * GRAVITY * m.dt * aWtd / m.length * m.barrels =
      (1 / denom) * (GRAVITY * m.dt * aWtd / m.length * m.barrels) := by
    simp only [Rat.div_def, Rat.mul_assoc]
  rw [assoc]
  refine ⟨Rat.mul_nonneg hinv0 hfree, ?_⟩
  have := Rat.mul_le_mul_of_nonneg_right hinv1 hfree
  grind

/-- **`dqdh` is never negative**, for every input the momentum equation can
    receive (dry or wet, any Froude number, any damping, any normal-flow
    setting), and never larger than the friction-free value
    `GRAVITY * dt * max(a1, aMid) / length * barrels`. -/
theorem momentum_dqdh_bounds (pow133 froudeOf normalFlow : Rat → Rat) (m : MomentumIn)
    (hm : MomentumOk pow133 m) :
    0 ≤ (momentum pow133 froudeOf normalFlow m).dqdh ∧
    (momentum pow133 froudeOf normalFlow m).dqdh ≤
      GRAVITY * m.dt * rmax m.a1 m.aMid / m.length * m.barrels := by
  have mono : ∀ a b : Rat, a ≤ b →
      GRAVITY * m.dt * a / m.length * m.barrels ≤ GRAVITY * m.dt * b / m.length * m.barrels := by
    intro a b hab
    have hc : 0 ≤ GRAVITY * m.dt := Rat.mul_nonneg gravity_nonneg hm.dt
    have h1 := Rat.mul_le_mul_of_nonneg_left hab hc
    have hL : 0 ≤ m.length⁻¹ := rat_inv_nonneg (Rat.le_of_lt hm.length)
    have h2 := Rat.mul_le_mul_of_nonneg_right h1 hL
    have h3 := Rat.mul_le_mul_of_nonneg_right h2 hm.barrels
    simp only [Rat.div_def] at h3 ⊢
    exact h3
  unfold momentum
  split
  · refine ⟨?_, mono _ _ (by unfold rmax; split <;> grind)⟩
    exact Rat.mul_nonneg (rat_div_nonneg (Rat.mul_nonneg (Rat.mul_nonneg gravity_nonneg hm.dt) hm.aMid)
      (Rat.le_of_lt hm.length)) hm.barrels
  · simp only []
    generalize hv : (if rabs (m.qLast / m.aMid) > MAXVELOCITY then MAXVELOCITY * sgn m.qLast
        else m.qLast / m.aMid) = v
    have hw := upWeight_mem m (froudeOf v)
    generalize (if (!m.isFull ∧ m.qLast > 0 ∧ m.h1 ≥ m.h2) then froudeWeight (froudeOf v) else 1) = rho at hw
    have hb := wet_dqdh_bounds hm hw.1 hw.2 v
    exact ⟨hb.1, Rat.le_trans hb.2 (mono _ _ (blend_le_rmax hw.1 hw.2))⟩

/-! ## Through the network: `sumdqdh` is never negative -/

section Network
variable {ι κ : Type} [DecidableEq ι] [DecidableEq κ]

theorem sweep_preserves {α : Type} (P : α → Prop) (body : ι → α → α)
    (hb : ∀ i x, P x → P (body i x)) (order : List ι) (s : ι → α) (hs : ∀ j, P (s j)) :
    ∀ j, P (sweep body order s j) := by
  induction order generalizing s with
  | nil => exact hs
  | cons i rest ih =>
    show ∀ j, P (sweep body rest (modify s i (body i)) j)
    apply ih
    intro j
    by_cases h : j = i
    · subst h; simp only [modify_self]; exact hb j _ (hs j)
    · simp only [modify_ne _ _ h]; exact hs j

omit [DecidableEq ι] in
theorem scatter2_preserves {β : Type} (P : β → Prop) (t1 t2 : ι → κ) (g1 g2 : ι → β → β)
    (h1 : ∀ i x, P x → P (g1 i x)) (h2 : ∀ i x, P x → P (g2 i x))
    (order : List ι) (s : κ → β) (hs : ∀ k, P (s k)) :
    ∀ k, P (scatter2 t1 t2 g1 g2 order s k) := by
  induction order generalizing s with
  | nil => exact hs
  | cons i rest ih =>
    show ∀ k, P (scatter2 t1 t2 g1 g2 rest (scatterStep t1 t2 g1 g2 s i) k)
    apply ih
    intro k
    unfold scatterStep modify
    split
    · apply h2; split
      · exact h1 i _ (hs _)
      · exact hs _
    · split
      · exact h1 i _ (hs _)
      · exact hs k

/-- Facts about the network data that the sign theorems need. -/
structure NetOk (W : Net ι κ) : Prop where
  dt : 0 ≤ W.dt
  rough : ∀ i, 0 ≤ W.roughFactor i
  length : ∀ i, 0 < W.length i
  barrels : ∀ i, 0 ≤ W.barrels i
  yFull : ∀ i, FUDGE ≤ W.yFull i

/-- Facts about the parts left as parameters. `surf` is `findSurfArea`, which
    never returns a depth below FUDGE when given depths of at least FUDGE
    (dwflow.c 448-449, 459-460, 476-480, 490-492, 522). -/
structure PrimsOk (P : Prims ι κ) : Prop where
  area : ∀ i y, 0 ≤ P.area i y
  hydRad : ∀ i y, FUDGE ≤ y → 0 < P.hydRad i y
  pow : ∀ x, 0 < x → 0 < P.pow133 x
  surf : ∀ i q L h1 h2 y1 y2, FUDGE ≤ y1 → FUDGE ≤ y2 →
    FUDGE ≤ (P.surf i q L h1 h2 y1 y2).y1 ∧ FUDGE ≤ (P.surf i q L h1 h2 y1 y2).y2

theorem clampDepth_ge {y yFull : Rat} (h : FUDGE ≤ yFull) : FUDGE ≤ rmin (rmax y FUDGE) yFull := by
  unfold rmin rmax
  by_cases a : y ≥ FUDGE
  · simp only [a, if_true]; split <;> grind
  · simp only [a, if_false]; split <;> grind

theorem mid_ge {a b : Rat} (ha : FUDGE ≤ a) (hb : FUDGE ≤ b) : FUDGE ≤ (1/2) * (a + b) := by
  have h2 : (1/2 : Rat) * FUDGE + 1/2 * FUDGE = FUDGE := by unfold FUDGE; decide +kernel
  have hx := Rat.mul_le_mul_of_nonneg_left ha (show (0 : Rat) ≤ 1/2 by decide +kernel)
  have hy := Rat.mul_le_mul_of_nonneg_left hb (show (0 : Rat) ≤ 1/2 by decide +kernel)
  rw [Rat.mul_add]
  grind

omit [DecidableEq ι] [DecidableEq κ] in
/-- Every conduit the momentum equation sees in stage 1 meets `MomentumOk`. -/
theorem linkFlow_dqdh_nonneg (W : Net ι κ) (P : Prims ι κ) (hW : NetOk W) (hP : PrimsOk P)
    (i : ι) (steps : Nat) (l : LinkSt) (nd1 nd2 : NodeSt) (hl : 0 ≤ l.dqdh) :
    0 ≤ (linkFlow W P i steps l nd1 nd2).dqdh := by
  unfold linkFlow
  split
  · exact hl
  · simp only []
    apply (momentum_dqdh_bounds _ _ _ _ ?_).1
    have hy := hP.surf i l.q1 (W.length i)
      (rmax (nd1.newDepth + W.invert (W.n1 i)) (W.invert (W.n1 i) + W.offset1 i))
      (rmax (nd2.newDepth + W.invert (W.n2 i)) (W.invert (W.n2 i) + W.offset2 i)) _ _
      (clampDepth_ge (y := rmax (nd1.newDepth + W.invert (W.n1 i)) (W.invert (W.n1 i) + W.offset1 i)
          - (W.invert (W.n1 i) + W.offset1 i)) (hW.yFull i))
      (clampDepth_ge (y := rmax (nd2.newDepth + W.invert (W.n2 i)) (W.invert (W.n2 i) + W.offset2 i)
          - (W.invert (W.n2 i) + W.offset2 i)) (hW.yFull i))
    exact ⟨hW.dt, hW.rough i, hW.length i, hW.barrels i, hP.area _ _, hP.area _ _,
      hP.hydRad _ _ hy.1, hP.hydRad _ _ (mid_ge hy.1 hy.2), hP.pow⟩

/-- The invariant: every link's `dqdh` and every node's `sumdqdh` is not negative. -/
def SignInv (s : State ι κ LinkSt NodeSt) : Prop :=
  (∀ i, 0 ≤ (s.link i).dqdh) ∧ (∀ k, 0 ≤ (s.node k).sumdqdh)

theorem addTo_sumdqdh (n : NodeSt) (a b c d : Rat) (hn : 0 ≤ n.sumdqdh) (hd : 0 ≤ d) :
    0 ≤ (addTo n a b c d).sumdqdh := by
  simp only [addTo]; grind

/-- One trial keeps the invariant, and the nodes that `setNodeDepth` sees have
    `sumdqdh` not negative (it is the same value as after the trial, since
    `nodeDepth` does not change `sumdqdh`). -/
theorem trial_signInv (W : Net ι κ) (P : Prims ι κ) (hW : NetOk W) (hP : PrimsOk P)
    (sch : Schedule ι κ) (steps : Nat) (s : State ι κ LinkSt NodeSt) (hs : SignInv s) :
    SignInv (trial (kernels W P) sch steps s).1 := by
  obtain ⟨hl, hn⟩ := hs
  have hlink : ∀ (nd : κ → NodeSt) i, 0 ≤ (sweep (fun i l => (kernels W P).linkFlow i steps l
      (nd ((kernels W P).n1 i)) (nd ((kernels W P).n2 i))) sch.flowLinks s.link i).dqdh :=
    fun nd => sweep_preserves (fun l : LinkSt => 0 ≤ l.dqdh) _
      (fun i x hx => linkFlow_dqdh_nonneg W P hW hP i steps x _ _ hx) _ _ hl
  refine ⟨hlink _, ?_⟩
  apply sweep_preserves (fun n : NodeSt => 0 ≤ n.sumdqdh)
  · intro k x hx; exact hx
  · apply scatter2_preserves (fun n : NodeSt => 0 ≤ n.sumdqdh)
    · intro i x hx; exact addTo_sumdqdh _ _ _ _ _ hx (hlink _ i)
    · intro i x hx; exact addTo_sumdqdh _ _ _ _ _ hx (hlink _ i)
    · apply sweep_preserves (fun n : NodeSt => 0 ≤ n.sumdqdh)
      · intro k x _; show 0 ≤ (0 : Rat); exact Rat.le_refl
      · exact hn

omit [DecidableEq ι] [DecidableEq κ] in
theorem nodeDepth_sumdqdh (W : Net ι κ) (P : Prims ι κ) (k : κ) (steps : Nat) (n : NodeSt) :
    (nodeDepth W P k steps n).sumdqdh = n.sumdqdh := rfl

omit [DecidableEq κ] in
theorem bypass_signInv (W : Net ι κ) (P : Prims ι κ) (order : List ι)
    (s : State ι κ LinkSt NodeSt) (hs : SignInv s) : SignInv (bypassLinks (kernels W P) order s) :=
  ⟨sweep_preserves (fun l : LinkSt => 0 ≤ l.dqdh) _ (fun _ _ h => by simpa [kernels] using h)
    _ _ hs.1, hs.2⟩

theorem loop_signInv (W : Net ι κ) (P : Prims ι κ) (hW : NetOk W) (hP : PrimsOk P)
    (sched : Nat → Schedule ι κ) (fuel steps : Nat) (conv : Bool)
    (s : State ι κ LinkSt NodeSt) (hs : SignInv s) :
    SignInv (loop (kernels W P) sched fuel steps conv s).1 := by
  induction fuel generalizing steps conv s with
  | zero => exact hs
  | succ fuel ih =>
    have ht := trial_signInv W P hW hP (sched steps) steps s hs
    rw [loop]
    split
    · split
      · exact ht
      · exact ih _ _ _ (bypass_signInv W P _ _ ht)
    · exact ih _ _ _ ht

/-- **The whole routing step keeps every `dqdh` and every `sumdqdh` not
    negative**, for any network meeting `NetOk`/`PrimsOk`, any schedule, any
    `MaxTrials`, converged or not. -/
theorem execute_signInv (W : Net ι κ) (P : Prims ι κ) (hW : NetOk W) (hP : PrimsOk P)
    (stepNodes : List κ) (stepLinks : List ι) (sched : Nat → Schedule ι κ) (maxTrials : Nat)
    (s : State ι κ LinkSt NodeSt) (hs : SignInv s) :
    SignInv (execute (kernels W P) stepNodes stepLinks sched maxTrials s).1 := by
  have h0 : SignInv (initRoutingStep (kernels W P) stepNodes stepLinks s) := by
    refine ⟨sweep_preserves (fun l : LinkSt => 0 ≤ l.dqdh) _ (fun _ _ h => by simpa [kernels] using h)
      stepLinks s.link hs.1, sweep_preserves (fun n : NodeSt => 0 ≤ n.sumdqdh) _
      (fun _ _ h => by simpa [kernels] using h) stepNodes s.node hs.2⟩
  unfold execute
  exact loop_signInv W P hW hP sched maxTrials 0 false _ h0

end Network

/-! ## The surcharged node update moves the right way -/

/-- The depth change of a surcharged node, dynwave.c 718-735, with
    `e = exp(-15 f)` left as a parameter. -/
def surchargedDy (corr dQ sumdqdh oldSurfArea dt yLast yCrown e : Rat) : Rat :=
  let denom := sumdqdh + (if yLast < 5/4 * yCrown then (oldSurfArea / dt - sumdqdh) * e else 0)
  if denom = 0 then 0 else corr * dQ / denom

/-- **A surcharged node never moves the wrong way.** If `sumdqdh` is not
    negative (`execute_signInv`), the last free-surface area is not negative,
    and `0 ≤ e ≤ 1` (true because the node is surcharged, so `f > 0`), the
    denominator of dynwave.c 734 is not negative. So more inflow than outflow
    never lowers the head and less never raises it. -/
theorem surchargedDy_sign (corr dQ sumdqdh oldSurfArea dt yLast yCrown e : Rat)
    (hs : 0 ≤ sumdqdh) (hA : 0 ≤ oldSurfArea) (hdt : 0 ≤ dt) (he0 : 0 ≤ e) (he1 : e ≤ 1)
    (hc : 0 ≤ corr) :
    (0 ≤ dQ → 0 ≤ surchargedDy corr dQ sumdqdh oldSurfArea dt yLast yCrown e) ∧
    (dQ ≤ 0 → surchargedDy corr dQ sumdqdh oldSurfArea dt yLast yCrown e ≤ 0) := by
  have hAd : 0 ≤ oldSurfArea / dt := rat_div_nonneg hA hdt
  have hden : 0 ≤ sumdqdh + (if yLast < 5/4 * yCrown then (oldSurfArea / dt - sumdqdh) * e else 0) := by
    split
    · have a : 0 ≤ sumdqdh * (1 - e) := Rat.mul_nonneg hs (by grind)
      have b : 0 ≤ oldSurfArea / dt * e := Rat.mul_nonneg hAd he0
      grind
    · grind
  unfold surchargedDy
  simp only []
  generalize sumdqdh + (if yLast < 5/4 * yCrown then (oldSurfArea / dt - sumdqdh) * e else 0) = d at hden
  have hinv : 0 ≤ d⁻¹ := rat_inv_nonneg hden
  refine ⟨fun hq => ?_, fun hq => ?_⟩
  · split
    · exact Rat.le_refl
    · rw [Rat.div_def]; exact Rat.mul_nonneg (Rat.mul_nonneg hc hq) hinv
  · split
    · exact Rat.le_refl
    · rw [Rat.div_def]
      have : 0 ≤ (corr * -dQ) * d⁻¹ := Rat.mul_nonneg (Rat.mul_nonneg hc (by grind)) hinv
      grind

end SwmmDynwave
