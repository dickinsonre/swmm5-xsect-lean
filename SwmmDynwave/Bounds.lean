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
    areas are not negative, the hydraulic radius of a wet section
    (depth at least FUDGE) is positive, and the loss coefficients are not
    negative (the input reader rejects negative ones, link.c 290-291). `pow133` stands for `pow(x, 1.33333)`,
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
  cIn : 0 ≤ m.cLossInlet
  cOut : 0 ≤ m.cLossOutlet
  cAvg : 0 ≤ m.cLossAvg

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

theorem lossPart_nonneg {c q a : Rat} (hc : 0 ≤ c) (hq : 0 ≤ q) :
    0 ≤ (if a > FUDGE then c * (q / a) else 0) := by
  split
  · exact Rat.mul_nonneg hc (rat_div_nonneg hq (by unfold FUDGE at *; grind))
  · exact Rat.le_refl

/-- The local losses term `dq5` is never negative. -/
theorem lossTerm_nonneg {pow133 : Rat → Rat} {m : MomentumIn} (hm : MomentumOk pow133 m) :
    0 ≤ lossTerm m := by
  unfold lossTerm localLosses
  split
  · simp only []
    have hq := rabs_nonneg m.qLast
    have a := lossPart_nonneg (a := m.a1) hm.cIn hq
    have b := lossPart_nonneg (a := m.a2) hm.cOut hq
    have c := lossPart_nonneg (a := m.aMid) hm.cAvg hq
    have hl : 0 ≤ 0 + (if m.a1 > FUDGE then m.cLossInlet * (rabs m.qLast / m.a1) else 0) +
        (if m.a2 > FUDGE then m.cLossOutlet * (rabs m.qLast / m.a2) else 0) +
        (if m.aMid > FUDGE then m.cLossAvg * (rabs m.qLast / m.aMid) else 0) := by grind
    exact Rat.mul_nonneg (rat_div_nonneg (rat_div_nonneg hl (by grind)) (Rat.le_of_lt hm.length)) hm.dt
  · exact Rat.le_refl

/-- **The momentum denominator is at least 1** (dwflow.c 239), for every
    velocity and Froude number the code can reach. So `q` and `dqdh` are
    never divided by zero and friction can only shrink them. -/
theorem denom_ge_one {pow133 : Rat → Rat} {m : MomentumIn} (hm : MomentumOk pow133 m)
    (f v : Rat) :
    1 ≤ 1 + friction pow133 m.dt m.roughFactor
      (blend m.r1 m.rMid (if !m.isFull ∧ m.qLast > 0 ∧ m.h1 ≥ m.h2 then froudeWeight f else 1)) v
      + lossTerm m := by
  have := friction_nonneg hm (rWtd_pos hm f) v
  have := lossTerm_nonneg hm
  grind

/-! ## `dqdh` -/

/-- The wet-conduit `dqdh` (dwflow.c 243) is between 0 and the friction-free
    value `GRAVITY * dt * aWtd / length * barrels`. -/
theorem wet_dqdh_bounds {pow133 : Rat → Rat} {m : MomentumIn} (hm : MomentumOk pow133 m)
    {rho : Rat} (h0 : 0 ≤ rho) (h1 : rho ≤ 1) (v : Rat) :
    let aWtd := blend m.a1 m.aMid rho
    let denom := 1 + friction pow133 m.dt m.roughFactor (blend m.r1 m.rMid rho) v + lossTerm m
    0 ≤ 1 / denom * GRAVITY * m.dt * aWtd / m.length * m.barrels ∧
    1 / denom * GRAVITY * m.dt * aWtd / m.length * m.barrels ≤
      GRAVITY * m.dt * aWtd / m.length * m.barrels := by
  intro aWtd denom
  have hd : 1 ≤ denom := by
    have := friction_nonneg hm (blend_pos hm.r1 hm.rMid h0 h1) v
    have := lossTerm_nonneg hm; grind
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
  cIn : ∀ i, 0 ≤ W.cLossInlet i
  cOut : ∀ i, 0 ≤ W.cLossOutlet i
  cAvg : ∀ i, 0 ≤ W.cLossAvg i
  minSurfArea : 0 ≤ W.minSurfArea

/-- Facts about the parts left as parameters. `surf` is `findSurfArea`, which
    never returns a depth below FUDGE when given depths of at least FUDGE
    (dwflow.c 448-449, 459-460, 476-480, 490-492, 522). -/
structure PrimsOk (P : Prims ι κ) : Prop where
  area : ∀ i y, 0 ≤ P.area i y
  hydRad : ∀ i y, FUDGE ≤ y → 0 < P.hydRad i y
  pow : ∀ x, 0 < x → 0 < P.pow133 x
  surf : ∀ i q L h1 h2 y1 y2, FUDGE ≤ y1 → FUDGE ≤ y2 →
    FUDGE ≤ (P.surf i q L h1 h2 y1 y2).y1 ∧ FUDGE ≤ (P.surf i q L h1 h2 y1 y2).y2
  /-- `exp(-15 f)` is in [0, 1] for `f > 0`. -/
  expm : ∀ f, 0 < f → 0 ≤ P.expm f ∧ P.expm f ≤ 1

theorem clampDepth_ge {y yFull : Rat} (h : FUDGE ≤ yFull) : FUDGE ≤ rmin (rmax y FUDGE) yFull := by
  unfold rmin rmax
  by_cases a : y ≥ FUDGE
  · simp only [a, if_true]; split <;> grind
  · simp only [a, if_false]; split <;> grind

theorem depthIn_ge (slot : Bool) {y yFull : Rat} (h : FUDGE ≤ yFull) :
    FUDGE ≤ (if slot then rmax y FUDGE else rmin (rmax y FUDGE) yFull) := by
  split
  · unfold rmax; split <;> grind
  · exact clampDepth_ge h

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
      (depthIn_ge W.slot (y := rmax (nd1.newDepth + W.invert (W.n1 i)) (W.invert (W.n1 i) + W.offset1 i)
          - (W.invert (W.n1 i) + W.offset1 i)) (hW.yFull i))
      (depthIn_ge W.slot (y := rmax (nd2.newDepth + W.invert (W.n2 i)) (W.invert (W.n2 i) + W.offset2 i)
          - (W.invert (W.n2 i) + W.offset2 i)) (hW.yFull i))
    exact ⟨hW.dt, hW.rough i, hW.length i, hW.barrels i, hP.area _ _, hP.area _ _,
      hP.hydRad _ _ hy.1, hP.hydRad _ _ (mid_ge hy.1 hy.2), hP.pow, hW.cIn i, hW.cOut i, hW.cAvg i⟩

/-- What a node needs for the surcharged update to move the right way. -/
def NodeOk (n : NodeSt) : Prop := 0 ≤ n.sumdqdh ∧ 0 ≤ n.oldSurfArea

/-- The invariant: every link's `dqdh` is not negative, and every node meets `NodeOk`. -/
def SignInv (s : State ι κ LinkSt NodeSt) : Prop :=
  (∀ i, 0 ≤ (s.link i).dqdh) ∧ (∀ k, NodeOk (s.node k))

theorem addTo_sumdqdh (n : NodeSt) (a b c d : Rat) (hn : 0 ≤ n.sumdqdh) (hd : 0 ≤ d) :
    0 ≤ (addTo n a b c d).sumdqdh := by
  simp only [addTo]; grind

omit [DecidableEq ι] [DecidableEq κ] in
theorem nodeDepth_nodeOk (W : Net ι κ) (P : Prims ι κ) (hW : NetOk W) (k : κ) (steps : Nat)
    (n : NodeSt) (h : NodeOk n) : NodeOk (nodeDepth W P k steps n) := by
  refine ⟨h.1, ?_⟩
  simp only [nodeDepth, junctionDepth]
  split
  · exact h.2
  · have := hW.minSurfArea
    unfold rmax; split <;> grind

/-- The node array as `setNodeDepth` sees it in a trial: after `initNodeStates`
    and `updateNodeFlows`. -/
def depthInput (K : Kernels ι κ LinkSt NodeSt) (sch : Schedule ι κ) (steps : Nat)
    (s : State ι κ LinkSt NodeSt) : κ → NodeSt :=
  let node0 := sweep K.initNode sch.initNodes s.node
  let link1 := sweep (fun i l => K.linkFlow i steps l (node0 (K.n1 i)) (node0 (K.n2 i)))
                 sch.flowLinks s.link
  scatter2 K.n1 K.n2 (fun i => K.accUp i (link1 i)) (fun i => K.accDn i (link1 i))
    sch.accLinks node0

/-- `depthInput` is exactly what `trial` hands to the depth loop. -/
theorem trial_node_eq (K : Kernels ι κ LinkSt NodeSt) (sch : Schedule ι κ) (steps : Nat)
    (s : State ι κ LinkSt NodeSt) :
    (trial K sch steps s).1.node =
      sweep (fun k n => K.nodeDepth k steps n) sch.depthNodes (depthInput K sch steps s) := rfl

/-- In every trial that starts from a state meeting `SignInv`, every node
    reaches `setNodeDepth` with `sumdqdh ≥ 0` and `oldSurfArea ≥ 0`. -/
theorem depthInput_nodeOk (W : Net ι κ) (P : Prims ι κ) (hW : NetOk W) (hP : PrimsOk P)
    (sch : Schedule ι κ) (steps : Nat) (s : State ι κ LinkSt NodeSt) (hs : SignInv s) :
    ∀ k, NodeOk (depthInput (kernels W P) sch steps s k) := by
  obtain ⟨hl, hn⟩ := hs
  have hlink : ∀ (nd : κ → NodeSt) i, 0 ≤ (sweep (fun i l => (kernels W P).linkFlow i steps l
      (nd ((kernels W P).n1 i)) (nd ((kernels W P).n2 i))) sch.flowLinks s.link i).dqdh :=
    fun nd => sweep_preserves (fun l : LinkSt => 0 ≤ l.dqdh) _
      (fun i x hx => linkFlow_dqdh_nonneg W P hW hP i steps x _ _ hx) _ _ hl
  apply scatter2_preserves NodeOk
  · intro i x hx; exact ⟨addTo_sumdqdh _ _ _ _ _ hx.1 (hlink _ i), hx.2⟩
  · intro i x hx; exact ⟨addTo_sumdqdh _ _ _ _ _ hx.1 (hlink _ i), hx.2⟩
  · apply sweep_preserves NodeOk
    · intro k x hx; exact ⟨Rat.le_refl, hx.2⟩
    · exact hn

/-- One trial keeps the invariant. -/
theorem trial_signInv (W : Net ι κ) (P : Prims ι κ) (hW : NetOk W) (hP : PrimsOk P)
    (sch : Schedule ι κ) (steps : Nat) (s : State ι κ LinkSt NodeSt) (hs : SignInv s) :
    SignInv (trial (kernels W P) sch steps s).1 := by
  refine ⟨?_, ?_⟩
  · exact sweep_preserves (fun l : LinkSt => 0 ≤ l.dqdh) _
      (fun i x hx => linkFlow_dqdh_nonneg W P hW hP i steps x _ _ hx) _ _ hs.1
  · rw [trial_node_eq]
    exact sweep_preserves NodeOk _ (fun k n h => nodeDepth_nodeOk W P hW k steps n h) _ _
      (depthInput_nodeOk W P hW hP sch steps s hs)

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
      stepLinks s.link hs.1, sweep_preserves NodeOk _
      (fun _ _ h => by simpa [kernels, NodeOk] using h) stepNodes s.node hs.2⟩
  unfold execute
  exact loop_signInv W P hW hP sched maxTrials 0 false _ h0

end Network

/-! ## The surcharged node update moves the right way -/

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

/-! ## Wired into the junction update -/

theorem rat_div_pos {x y : Rat} (hx : 0 < x) (hy : 0 < y) : 0 < x / y := by
  rw [Rat.div_def]; exact Rat.mul_pos hx (Rat.inv_pos.mpr hy)

/-- **A surcharged junction rises or reaches its maximum when inflow exceeds
    outflow, and does not rise when outflow exceeds inflow** — after every clamp
    in `setNodeDepth` (crown, zero, flooding). -/
theorem junctionDepth_surcharged_direction (expm : Rat → Rat)
    (hE : ∀ f, 0 < f → 0 ≤ expm f ∧ expm f ≤ 1) (d : DepthIn) (hslot : d.slot = false)
    (hc : 0 < d.yCrown) (hsur : d.yCrown < d.yLast)
    (hs : 0 ≤ d.sumdqdh) (hA : 0 ≤ d.oldSurfArea) (hdt : 0 ≤ d.dt) :
    (d.outflow ≤ d.inflow → rmin d.yLast (d.fullDepth + d.surDepth) ≤ (junctionDepth expm d).yNew) ∧
    (d.inflow ≤ d.outflow → (junctionDepth expm d).yNew ≤ d.yLast) := by
  have hf : 0 < (d.yLast - d.yCrown) / d.yCrown := rat_div_pos (by grind) hc
  have he := hE _ hf
  have hcorr : 0 ≤ (if d.upTerminal then (3/5 : Rat) else 1) := by
    split
    · decide +kernel
    · decide +kernel
  have hsg := surchargedDy_sign (if d.upTerminal then (3/5 : Rat) else 1) (d.inflow - d.outflow)
    d.sumdqdh d.oldSurfArea d.dt d.yLast d.yCrown (expm ((d.yLast - d.yCrown) / d.yCrown))
    hs hA hdt he.1 he.2 hcorr
  have hsurB : (decide ((!d.slot) = true ∧ d.yCrown > 0 ∧ d.yLast > d.yCrown)) = true := by
    simp only [decide_eq_true_eq, hslot]; exact ⟨rfl, hc, hsur⟩
  unfold junctionDepth
  simp only [hsurB, if_true]
  generalize surchargedDy (if d.upTerminal then (3/5 : Rat) else 1) (d.inflow - d.outflow)
    d.sumdqdh d.oldSurfArea d.dt d.yLast d.yCrown (expm ((d.yLast - d.yCrown) / d.yCrown)) = dy at hsg
  have hF : (0 : Rat) < FUDGE := by unfold FUDGE; decide +kernel
  refine ⟨fun hq => ?_, fun hq => ?_⟩
  · have hdy := hsg.1 (by grind)
    unfold rmin
    split <;> split <;> split <;> split <;> grind
  · have hdy := hsg.2 (by grind)
    split <;> split <;> split <;> grind

/-- The junction theorem in the network model's own terms. -/
theorem nodeDepth_surcharged_direction {ι κ : Type} (W : Net ι κ) (P : Prims ι κ) (hW : NetOk W)
    (hP : PrimsOk P) (hslot : W.slot = false) (k : κ) (steps : Nat) (n : NodeSt) (ho : NodeOk n)
    (hc : 0 < W.yCrown k) (hsur : W.yCrown k < n.newDepth) :
    (n.outflow ≤ n.inflow →
      rmin n.newDepth (W.fullDepth k + W.surDepth k) ≤ (nodeDepth W P k steps n).newDepth) ∧
    (n.inflow ≤ n.outflow → (nodeDepth W P k steps n).newDepth ≤ n.newDepth) :=
  junctionDepth_surcharged_direction P.expm hP.expm
    { steps := steps, dt := W.dt, yOld := n.oldDepth, yLast := n.newDepth,
      inflow := n.inflow, outflow := n.outflow, oldNetInflow := n.oldNetInflow,
      newSurfArea := n.newSurfArea, minSurfArea := W.minSurfArea, yCrown := W.yCrown k,
      fullDepth := W.fullDepth k, surDepth := W.surDepth k, headTol := W.headTol,
      sumdqdh := n.sumdqdh, oldSurfArea := n.oldSurfArea, upTerminal := W.upTerminal k,
      slot := W.slot }
    hslot hc hsur ho.1 ho.2 hW.dt

/-- **In every trial of every routing step**, starting from a state that meets
    `SignInv` (which `execute_signInv` keeps), every surcharged junction moves
    with its flow imbalance: up (or to its maximum) when inflow exceeds outflow,
    not up when outflow exceeds inflow. -/
theorem trial_surcharged_direction {ι κ : Type} [DecidableEq ι] [DecidableEq κ]
    (W : Net ι κ) (P : Prims ι κ) (hW : NetOk W) (hP : PrimsOk P) (hslot : W.slot = false)
    (sch : Schedule ι κ) (steps : Nat) (s : State ι κ LinkSt NodeSt) (hs : SignInv s) (k : κ)
    (hc : 0 < W.yCrown k) (hsur : W.yCrown k < (depthInput (kernels W P) sch steps s k).newDepth) :
    let n := depthInput (kernels W P) sch steps s k
    (n.outflow ≤ n.inflow →
      rmin n.newDepth (W.fullDepth k + W.surDepth k) ≤ (nodeDepth W P k steps n).newDepth) ∧
    (n.inflow ≤ n.outflow → (nodeDepth W P k steps n).newDepth ≤ n.newDepth) :=
  nodeDepth_surcharged_direction W P hW hP hslot k steps _
    (depthInput_nodeOk W P hW hP sch steps s hs k) hc hsur

/-! ## The slot method has no surcharged branch -/

/-- **With `SURCHARGE_METHOD SLOT` no junction ever takes the surcharged
    branch**: its new depth always comes from `dV / surfArea`, and `surfArea`
    is at least `MIN_SURFAREA`, so the update never divides by `sumdqdh`. -/
theorem junctionDepth_slot (expm : Rat → Rat) (d : DepthIn) (hslot : d.slot = true) :
    (junctionDepth expm d).surcharged = false ∧ d.minSurfArea ≤ (junctionDepth expm d).surfArea := by
  unfold junctionDepth
  simp only [hslot]
  refine ⟨by simp, ?_⟩
  unfold rmax; split <;> grind

end SwmmDynwave
