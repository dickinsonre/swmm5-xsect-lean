import SwmmDynwave.Bounds
/-!
# Stage 4: the non-conduit loop, and why pumps make it depend on link order

After the conduits, `findLinkFlows` runs one more loop, serially:

```c
/* dynwave.c 403-411 */
    for ( i = 0; i < Nobjects[LINK]; i++)
    {
        if ( !isTrueConduit(i) )
        {
            if ( !Link[i].bypassed ) findNonConduitFlow(i, dt);
            updateNodeFlows(i);
        }
    }
```

Each pass computes one link's flow and then adds it into its end nodes'
`inflow` and `outflow` before the next pass. That is a third loop shape,
`computeScatter`. It is order independent when each link's flow is blind to
those running sums (weirs, orifices, outlets read node depths). A pump of
type 2, 3 or 4 is not blind:

```c
/* dynwave.c 487-493 (getModPumpFlow) */
      case TYPE2_PUMP:
      case TYPE4_PUMP:
      case TYPE3_PUMP:
         newNetInflow = Node[j].inflow - Node[j].outflow - q;
         netFlowVolume = 0.5 * (Node[j].oldNetInflow + newNetInflow ) * dt;
         y = Node[j].oldDepth + netFlowVolume / Xnode[j].newSurfArea;
         if ( y <= 0.0 ) return Node[j].inflow;
```

`Node[j].outflow` already holds the flow of every pump on the same wet well
that came earlier in the loop. And when the wet well would run dry, each pump
returns the node's whole `inflow`, so two pumps together take twice it.
-/
namespace SwmmDynwave

variable {ι κ L N P : Type} [DecidableEq ι] [DecidableEq κ]

/-- `for i in order: l[i] = f(i, l[i], nodes); nodes[t1 i] = g1(...); nodes[t2 i] = g2(...)` -/
def computeScatter (f : ι → L → (κ → N) → L) (t1 t2 : ι → κ) (g1 g2 : ι → L → N → N)
    (order : List ι) (s : (ι → L) × (κ → N)) : (ι → L) × (κ → N) :=
  order.foldl (fun s i =>
    let l' := f i (s.1 i) s.2
    (modify s.1 i (fun _ => l'), scatterStep t1 t2 (fun j => g1 j l') (fun j => g2 j l') s.2 i)) s

/-- A link computation is blind to what the loop adds into the nodes if it
    depends on the nodes only through a projection `π` that the additions do
    not change. -/
structure Blind (π : N → P) (f : ι → L → (κ → N) → L) (g1 g2 : ι → L → N → N) : Prop where
  f_eq : ∀ i l nd nd', (∀ k, π (nd k) = π (nd' k)) → f i l nd = f i l nd'
  g1_eq : ∀ i l n, π (g1 i l n) = π n
  g2_eq : ∀ i l n, π (g2 i l n) = π n

omit [DecidableEq ι] in
theorem scatterStep_proj (π : N → P) (t1 t2 : ι → κ) (g1 g2 : ι → N → N)
    (h1 : ∀ i n, π (g1 i n) = π n) (h2 : ∀ i n, π (g2 i n) = π n) (nd : κ → N) (i : ι) :
    ∀ k, π (scatterStep t1 t2 g1 g2 nd i k) = π (nd k) := by
  intro k; unfold scatterStep modify
  by_cases a : k = t2 i
  · subst a
    by_cases b : t2 i = t1 i
    · rw [b]; simp [h1, h2]
    · simp [b, h2]
  · simp only [if_neg a]
    by_cases b : k = t1 i
    · subst b; simp [h1]
    · simp only [if_neg b]

/-- A blind loop with no repeated link is the two simpler loops one after the
    other: every link's flow from the nodes as they were, then the additions. -/
theorem computeScatter_split (π : N → P) (f : ι → L → (κ → N) → L) (t1 t2 : ι → κ)
    (g1 g2 : ι → L → N → N) (hb : Blind π f g1 g2) (order : List ι) (hnd : order.Nodup)
    (lk : ι → L) (nd : κ → N) :
    computeScatter f t1 t2 g1 g2 order (lk, nd) =
      (sweep (fun i l => f i l nd) order lk,
       scatter2 t1 t2 (fun i => g1 i (sweep (fun i l => f i l nd) order lk i))
         (fun i => g2 i (sweep (fun i l => f i l nd) order lk i)) order nd) := by
  induction order generalizing lk nd with
  | nil => rfl
  | cons i rest ih =>
    have hi : i ∉ rest := (List.nodup_cons.mp hnd).1
    have hr : rest.Nodup := (List.nodup_cons.mp hnd).2
    let l' := f i (lk i) nd
    let nd1 := scatterStep t1 t2 (fun j => g1 j l') (fun j => g2 j l') nd i
    have hπ : ∀ k, π (nd1 k) = π (nd k) :=
      scatterStep_proj π t1 t2 _ _ (fun j n => hb.g1_eq j l' n) (fun j n => hb.g2_eq j l' n) nd i
    have step : computeScatter f t1 t2 g1 g2 (i :: rest) (lk, nd) =
        computeScatter f t1 t2 g1 g2 rest (modify lk i (fun _ => l'), nd1) := rfl
    rw [step, ih hr]
    have hf : (fun j l => f j l nd1) = (fun j l => f j l nd) := by
      funext j l; exact hb.f_eq j l nd1 nd hπ
    have hm : modify lk i (fun _ => l') = modify lk i (fun l => f i l nd) := by
      funext j; unfold modify; split <;> rfl
    have hs : sweep (fun j l => f j l nd) rest (modify lk i (fun l => f i l nd)) =
        sweep (fun j l => f j l nd) (i :: rest) lk := rfl
    rw [hf, hm, hs]
    have hfin : sweep (fun j l => f j l nd) (i :: rest) lk i = l' := by
      rw [sweep_apply _ _ hnd]; simp [l']
    congr 1
    show scatter2 t1 t2 _ _ rest nd1 = scatter2 t1 t2 _ _ (i :: rest) nd
    show _ = scatter2 t1 t2 _ _ rest (scatterStep t1 t2 _ _ nd i)
    congr 1
    simp only [nd1, scatterStep, hfin]

/-- **The non-conduit loop is order independent when every link is blind to
    the running sums** and the additions commute (exact arithmetic). -/
theorem computeScatter_perm (π : N → P) (f : ι → L → (κ → N) → L) (t1 t2 : ι → κ)
    (g1 g2 : ι → L → N → N) (hb : Blind π f g1 g2)
    (hc : ∀ lk : ι → L, Commuting (fun i => g1 i (lk i)) (fun i => g2 i (lk i)))
    {l₁ l₂ : List ι} (h : l₁.Perm l₂) (hnd : l₁.Nodup) (lk : ι → L) (nd : κ → N) :
    computeScatter f t1 t2 g1 g2 l₁ (lk, nd) = computeScatter f t1 t2 g1 g2 l₂ (lk, nd) := by
  rw [computeScatter_split π f t1 t2 g1 g2 hb l₁ hnd, computeScatter_split π f t1 t2 g1 g2 hb l₂
    (h.nodup_iff.mp hnd), sweep_perm _ h hnd]
  congr 1
  exact scatter2_perm _ _ _ _ (hc _) h nd

/-! ## Pumps: a counterexample in exact arithmetic -/

/-- The node fields `getModPumpFlow` and `updateNodeFlows` touch. -/
structure WetWell where
  inflow : Rat
  outflow : Rat
  oldNetInflow : Rat
  oldDepth : Rat
  newSurfArea : Rat
  deriving DecidableEq

/-- `getModPumpFlow` for a type 2, 3 or 4 pump on a non-storage node
    (dynwave.c 465-497); `q` is the flow from the pump curve. -/
def modPumpFlow (dt q : Rat) (n : WetWell) : Rat :=
  if q = 0 then q else
    let newNetInflow := n.inflow - n.outflow - q
    let netFlowVolume := 1/2 * (n.oldNetInflow + newNetInflow) * dt
    let y := n.oldDepth + netFlowVolume / n.newSurfArea
    if y ≤ 0 then n.inflow else q

/-- `findNonConduitFlow` for a pump: no under-relaxation (dynwave.c 1040). -/
def pumpFlow (dt : Rat) (curve : ι → Rat) (n1 : ι → κ) (i : ι) (_ : Rat) (nd : κ → WetWell) : Rat :=
  modPumpFlow dt (curve i) (nd (n1 i))

/-- `updateNodeFlows` for a link with flow `q` (dynwave.c 544-553). -/
def addOut (q : Rat) (n : WetWell) : WetWell :=
  if q ≥ 0 then { n with outflow := n.outflow + q } else { n with inflow := n.inflow - q }
def addIn (q : Rat) (n : WetWell) : WetWell :=
  if q ≥ 0 then { n with inflow := n.inflow + q } else { n with outflow := n.outflow - q }

/-- The non-conduit loop with only pumps in it. -/
def pumpLoop (dt : Rat) (curve : ι → Rat) (n1 n2 : ι → κ) (order : List ι)
    (s : (ι → Rat) × (κ → WetWell)) : (ι → Rat) × (κ → WetWell) :=
  computeScatter (pumpFlow dt curve n1) n1 n2 (fun _ q => addOut q) (fun _ q => addIn q) order s

/-- The test case: one wet well (node 0) receiving 0.10 m3/s from the conduit
    loop, empty, 100 m2 of surface, 5 s step; pump `false` wants 0.08 m3/s to
    node 1, pump `true` wants 0.05 m3/s to node 2. -/
def ww0 : Fin 3 → WetWell := fun k =>
  if k = 0 then ⟨1/10, 0, 0, 0, 100⟩ else ⟨0, 0, 0, 0, 100⟩
def curve0 : Bool → Rat := fun i => if i then 5/100 else 8/100
def from0 : Bool → Fin 3 := fun _ => 0
def to0 : Bool → Fin 3 := fun i => if i then 2 else 1

/-- **Pump order changes the answer, even in exact arithmetic.** With the
    0.08 pump first, the pumps deliver (0.08, 0.10); with the 0.05 pump first,
    (0.10, 0.05). -/
theorem pump_order_matters :
    (pumpLoop 5 curve0 from0 to0 [false, true] (fun _ => 0, ww0)).1 false = 8/100 ∧
    (pumpLoop 5 curve0 from0 to0 [false, true] (fun _ => 0, ww0)).1 true = 1/10 ∧
    (pumpLoop 5 curve0 from0 to0 [true, false] (fun _ => 0, ww0)).1 false = 1/10 ∧
    (pumpLoop 5 curve0 from0 to0 [true, false] (fun _ => 0, ww0)).1 true = 5/100 := by
  decide +kernel

/-- **The pumps take more than comes in.** In both orders the two pumps
    together remove more than the wet well's 0.10 m3/s of inflow from an empty
    wet well: 0.18 in one order and 0.15 in the other. -/
theorem pumps_overdraw :
    (pumpLoop 5 curve0 from0 to0 [false, true] (fun _ => 0, ww0)).2 0 =
      ⟨1/10, 18/100, 0, 0, 100⟩ ∧
    (pumpLoop 5 curve0 from0 to0 [true, false] (fun _ => 0, ww0)).2 0 =
      ⟨1/10, 15/100, 0, 0, 100⟩ := by
  decide +kernel

/-! ## Sharing rules for pumps on one wet well -/

/-- The engine fix tested in `engine/pumps`: when the wet well would go dry,
    a pump takes only what is left after the outflows already assigned there. -/
def modPumpFlowF (dt q : Rat) (n : WetWell) : Rat :=
  if q = 0 then q else
    let newNetInflow := n.inflow - n.outflow - q
    let netFlowVolume := 1/2 * (n.oldNetInflow + newNetInflow) * dt
    let y := n.oldDepth + netFlowVolume / n.newSurfArea
    if y ≤ 0 then rmax (n.inflow - n.outflow) 0 else q

def pumpLoopF (dt : Rat) (curve : ι → Rat) (n1 n2 : ι → κ) (order : List ι)
    (s : (ι → Rat) × (κ → WetWell)) : (ι → Rat) × (κ → WetWell) :=
  computeScatter (fun i _ nd => modPumpFlowF dt (curve i) (nd (n1 i))) n1 n2
    (fun _ q => addOut q) (fun _ q => addIn q) order s

/-- **With the first-come rule the pumps never take more than comes in**, in
    either order, on the test case of `pumps_overdraw`; the order still decides
    who gets the water: (0.08, 0.02) or (0.05, 0.05). -/
theorem pumpsF_no_overdraw :
    (pumpLoopF 5 curve0 from0 to0 [false, true] (fun _ => 0, ww0)).2 0 = ⟨1/10, 1/10, 0, 0, 100⟩ ∧
    (pumpLoopF 5 curve0 from0 to0 [true, false] (fun _ => 0, ww0)).2 0 = ⟨1/10, 1/10, 0, 0, 100⟩ ∧
    (pumpLoopF 5 curve0 from0 to0 [false, true] (fun _ => 0, ww0)).1 true = 2/100 ∧
    (pumpLoopF 5 curve0 from0 to0 [true, false] (fun _ => 0, ww0)).1 false = 5/100 := by
  decide +kernel

/-- A proportional rule for two pumps that want `a` and `b` from a wet well
    with `avail` to give: each gets its demand, scaled down by the same factor
    when together they want more than there is. -/
def shareTwo (avail a b : Rat) : Rat × Rat :=
  if a + b ≤ avail then (a, b) else (a * avail / (a + b), b * avail / (a + b))

/-- **The proportional rule conserves and does not depend on order**: the two
    shares never exceed what is available, and swapping the pumps swaps the
    shares. -/
theorem shareTwo_ok (avail a b : Rat) (ha : 0 ≤ a) (hb : 0 ≤ b) (hv : 0 ≤ avail) :
    (shareTwo avail a b).1 + (shareTwo avail a b).2 ≤ avail ∧
    shareTwo avail b a = ((shareTwo avail a b).2, (shareTwo avail a b).1) := by
  unfold shareTwo
  constructor
  · split
    · assumption
    · rename_i h
      have hs : 0 < a + b := by grind
      have e : a * avail / (a + b) + b * avail / (a + b) = avail := by
        have hi : (a + b) * (a + b)⁻¹ = 1 := Rat.mul_inv_cancel _ (by grind)
        rw [Rat.div_def, Rat.div_def]; grind
      dsimp only; rw [e]; exact Rat.le_refl
  · have e : b + a = a + b := Rat.add_comm b a
    split <;> split <;> simp_all <;> grind


/-! ### n pumps on one wet well: the rule built into dynwave_p.c

Each pump's curve flow is found first; if the requests add up to more than
the water available, every pump gets the same fraction of its request.
`shareN_le`: the shares never take more than is there. `shareN_perm`:
reordering the pumps reorders the shares and changes nothing else. -/

def shareN (avail : Rat) (qs : List Rat) : List Rat :=
  if qs.sum ≤ avail then qs else qs.map (fun q => q * avail / qs.sum)

theorem sum_map_mul_div (qs : List Rat) (a s : Rat) :
    (qs.map (fun q => q * a / s)).sum = qs.sum * a / s := by
  induction qs with
  | nil => simp [Rat.div_def]
  | cons x xs ih => simp only [List.map_cons, List.sum_cons, ih]; grind

theorem perm_sum {qs ps : List Rat} (h : qs.Perm ps) : qs.sum = ps.sum := by
  induction h with
  | nil => rfl
  | cons x _ ih => simp [ih]
  | swap x y l => simp only [List.sum_cons]; grind
  | trans _ _ ih1 ih2 => exact ih1.trans ih2

theorem shareN_le (avail : Rat) (qs : List Rat) (hv : 0 ≤ avail) :
    (shareN avail qs).sum ≤ avail := by
  unfold shareN
  split
  · assumption
  · rename_i h
    rw [sum_map_mul_div]
    have hs : qs.sum ≠ 0 := by grind
    have : qs.sum * avail / qs.sum = avail := by
      rw [Rat.mul_comm, Rat.div_def, Rat.mul_assoc, Rat.mul_inv_cancel _ hs, Rat.mul_one]
    grind

theorem shareN_perm (avail : Rat) (qs ps : List Rat) (h : qs.Perm ps) :
    (shareN avail qs).Perm (shareN avail ps) := by
  unfold shareN
  rw [perm_sum h]
  split
  · exact h
  · exact h.map _

end SwmmDynwave
