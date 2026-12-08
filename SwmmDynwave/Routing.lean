import SwmmDynwave.Stage4
/-!
# The whole `findLinkFlows` / `findNodeDepths` trial, every loop included

`Trial.lean` covered the loops over true conduits and non-outfall nodes. The
engine's trial has two more:

| loop                                  | C lines          | writes                  | reads                       |
|---------------------------------------|------------------|-------------------------|-----------------------------|
| non-conduit links, serial             | dynwave.c 403-411 | own link, 2 end nodes   | own link, nodes (sums too)  |
| `link_setOutfallDepth`, serial        | dynwave.c 605     | the outfall at its end  | own link                    |

The outfall loop overwrites a node, so in general the last link wins. SWMM
rejects an outfall with more than one link (ERROR 141, flowrout.c 230 and 320),
so no two links share an outfall; with that, its order does not matter
(`outfall_perm`). The non-conduit loop is order independent when its links
are blind to the running sums (`computeScatter_perm`); pumps are not
(`pump_order_matters`).
-/
namespace SwmmDynwave

variable {ι κ L N : Type} [DecidableEq ι] [DecidableEq κ]

/-! ## The outfall loop: overwrite one node per link -/

/-- `for i in order: nodes[t i] = h(i, links[i], nodes[t i])`. -/
def overwrite (t : ι → κ) (h : ι → N → N) (order : List ι) (nd : κ → N) : κ → N :=
  order.foldl (fun nd i => modify nd (t i) (h i)) nd

/-- If no two links in the order write the same node, the order does not matter. -/
theorem overwrite_perm (t : ι → κ) (h : ι → N → N) {l₁ l₂ : List ι} (hp : l₁.Perm l₂)
    (hinj : ∀ i ∈ l₁, ∀ j ∈ l₁, t i = t j → i = j) (nd : κ → N) :
    overwrite t h l₁ nd = overwrite t h l₂ nd := by
  unfold overwrite
  apply hp.foldl_eq'
  intro x hx y hy z
  by_cases hxy : x = y
  · subst hxy; rfl
  · have hne : t x ≠ t y := fun e => hxy (hinj x hx y hy e)
    funext k
    simp only [modify]
    by_cases a : k = t y
    · have b : ¬ k = t x := fun e => hne (e ▸ a)
      simp [a, b, Ne.symm hne]
    · by_cases b : k = t x
      · simp [a, b, hne]
      · simp [a, b]

/-! ## A trial with every loop -/

/-- The per-element arithmetic of a full trial. -/
structure FullKernels (ι κ L N : Type) extends Kernels ι κ L N where
  /-- findNonConduitFlow (skipped when bypassed): reads the whole node array -/
  ncFlow : ι → Nat → L → (κ → N) → L
  /-- updateNodeFlows for a non-conduit link -/
  ncUp : ι → L → N → N
  ncDn : ι → L → N → N
  /-- the outfall at the end of a link that has one, and link_setOutfallDepth -/
  outNode : ι → κ
  setOut : ι → L → N → N

structure FullSchedule (ι κ : Type) extends Schedule ι κ where
  ncLinks : List ι     -- serial in the engine
  outLinks : List ι    -- serial in the engine

/-- Every loop visits its links or nodes once. `conduits`, `others` and
    `outLinks` split the links; `nodes` are the non-outfall nodes. -/
structure FullSchedule.Valid (conduits others outLinks : List ι) (nodes : List κ)
    (sch : FullSchedule ι κ) : Prop where
  base : sch.toSchedule.Valid conduits nodes
  nc : others.Perm sch.ncLinks
  out : outLinks.Perm sch.outLinks

/-- initNodeStates; findLinkFlows (conduits, their sums, non-conduits);
    link_setOutfallDepth; findNodeDepths. -/
def fullTrial (K : FullKernels ι κ L N) (sch : FullSchedule ι κ) (steps : Nat)
    (s : State ι κ L N) : State ι κ L N × Bool :=
  let node0 := sweep K.initNode sch.initNodes s.node
  let link1 := sweep (fun i l => K.linkFlow i steps l (node0 (K.n1 i)) (node0 (K.n2 i)))
                 sch.flowLinks s.link
  let node1 := scatter2 K.n1 K.n2 (fun i => K.accUp i (link1 i)) (fun i => K.accDn i (link1 i))
                 sch.accLinks node0
  let r := computeScatter (fun i l nd => K.ncFlow i steps l nd) K.n1 K.n2 K.ncUp K.ncDn
             sch.ncLinks (link1, node1)
  let node3 := overwrite K.outNode (fun i => K.setOut i (r.1 i)) sch.outLinks r.2
  let node4 := sweep (fun k n => K.nodeDepth k steps n) sch.depthNodes node3
  (⟨r.1, node4⟩, sch.convNodes.all (fun k => K.converged (node4 k)))

/-- **Thread-count form.** Keeping the engine's serial orders for the two
    loops that add into nodes (conduit sums and non-conduit links), every other
    loop may run in any order. Needs only ERROR 141 (one link per outfall);
    no property of the numbers is used, so it holds for doubles. -/
theorem fullTrial_parallel_indep (K : FullKernels ι κ L N)
    {conduits others outLinks : List ι} {nodes : List κ}
    (hc : conduits.Nodup) (hn : nodes.Nodup)
    (hout : ∀ i ∈ outLinks, ∀ j ∈ outLinks, K.outNode i = K.outNode j → i = j)
    {sch sch' : FullSchedule ι κ}
    (hv : sch.Valid conduits others outLinks nodes) (hv' : sch'.Valid conduits others outLinks nodes)
    (hacc : sch.accLinks = sch'.accLinks) (hnc : sch.ncLinks = sch'.ncLinks)
    (steps : Nat) (s : State ι κ L N) :
    fullTrial K sch steps s = fullTrial K sch' steps s := by
  have e0 : sweep K.initNode sch.initNodes s.node = sweep K.initNode sch'.initNodes s.node :=
    sweep_perm _ (hv.base.initNodes.symm.trans hv'.base.initNodes)
      (hv.base.initNodes.nodup_iff.mp hn) _
  have e1 : ∀ (nd : κ → N),
      sweep (fun i l => K.linkFlow i steps l (nd (K.n1 i)) (nd (K.n2 i))) sch.flowLinks s.link =
      sweep (fun i l => K.linkFlow i steps l (nd (K.n1 i)) (nd (K.n2 i))) sch'.flowLinks s.link :=
    fun nd => sweep_perm _ (hv.base.flowLinks.symm.trans hv'.base.flowLinks)
      (hv.base.flowLinks.nodup_iff.mp hc) _
  have eo : ∀ (h : ι → N → N) (nd : κ → N),
      overwrite K.outNode h sch.outLinks nd = overwrite K.outNode h sch'.outLinks nd := by
    intro h nd
    apply overwrite_perm _ _ (hv.out.symm.trans hv'.out)
    intro i hi j hj e
    exact hout i (hv.out.mem_iff.mpr hi) j (hv.out.mem_iff.mpr hj) e
  have e2 : ∀ (nd : κ → N),
      sweep (fun k n => K.nodeDepth k steps n) sch.depthNodes nd =
      sweep (fun k n => K.nodeDepth k steps n) sch'.depthNodes nd :=
    fun nd => sweep_perm _ (hv.base.depthNodes.symm.trans hv'.base.depthNodes)
      (hv.base.depthNodes.nodup_iff.mp hn) _
  have e3 : ∀ (p : κ → Bool), sch.convNodes.all p = sch'.convNodes.all p :=
    fun p => all_perm (hv.base.convNodes.symm.trans hv'.base.convNodes) p
  simp only [fullTrial, e0, e1, eo, e2, e3, hacc, hnc]

/-- **Link-numbering form.** If the sums commute (exact arithmetic) and every
    non-conduit link is blind to the running sums (no pumps that look at
    them), every valid schedule gives the same trial. -/
theorem fullTrial_sched_indep {Pj : Type} (K : FullKernels ι κ L N) (π : N → Pj)
    {conduits others outLinks : List ι} {nodes : List κ}
    (hc : conduits.Nodup) (ho : others.Nodup) (hn : nodes.Nodup)
    (hout : ∀ i ∈ outLinks, ∀ j ∈ outLinks, K.outNode i = K.outNode j → i = j)
    (hcomm : ∀ lk : ι → L, Commuting (fun i => K.accUp i (lk i)) (fun i => K.accDn i (lk i)))
    (hncomm : ∀ lk : ι → L, Commuting (fun i => K.ncUp i (lk i)) (fun i => K.ncDn i (lk i)))
    (hblind : ∀ steps, Blind π (fun i l nd => K.ncFlow i steps l nd) K.ncUp K.ncDn)
    {sch sch' : FullSchedule ι κ}
    (hv : sch.Valid conduits others outLinks nodes) (hv' : sch'.Valid conduits others outLinks nodes)
    (steps : Nat) (s : State ι κ L N) :
    fullTrial K sch steps s = fullTrial K sch' steps s := by
  -- first move both serial loops to sch' order, then apply the thread-count form
  let mid : FullSchedule ι κ :=
    { sch with accLinks := sch'.accLinks, ncLinks := sch'.ncLinks }
  have hmid : mid.Valid conduits others outLinks nodes :=
    ⟨⟨hv.base.initNodes, hv.base.flowLinks, hv'.base.accLinks, hv.base.depthNodes,
      hv.base.convNodes, hv.base.bypassLinks⟩, hv'.nc, hv.out⟩
  have h1 : fullTrial K sch steps s = fullTrial K mid steps s := by
    have ea : ∀ (lk : ι → L) (nd : κ → N),
        scatter2 K.n1 K.n2 (fun i => K.accUp i (lk i)) (fun i => K.accDn i (lk i)) sch.accLinks nd =
        scatter2 K.n1 K.n2 (fun i => K.accUp i (lk i)) (fun i => K.accDn i (lk i)) sch'.accLinks nd :=
      fun lk nd => scatter2_perm _ _ _ _ (hcomm lk)
        (hv.base.accLinks.symm.trans hv'.base.accLinks) nd
    have en : ∀ (lk : ι → L) (nd : κ → N),
        computeScatter (fun i l nd => K.ncFlow i steps l nd) K.n1 K.n2 K.ncUp K.ncDn sch.ncLinks (lk, nd) =
        computeScatter (fun i l nd => K.ncFlow i steps l nd) K.n1 K.n2 K.ncUp K.ncDn sch'.ncLinks (lk, nd) :=
      fun lk nd => computeScatter_perm π _ _ _ _ _ (hblind steps) hncomm
        (hv.nc.symm.trans hv'.nc) (hv.nc.nodup_iff.mp ho) lk nd
    simp only [fullTrial, ea, en, mid]
  exact h1.trans (fullTrial_parallel_indep K hc hn hout hmid hv' rfl rfl steps s)

end SwmmDynwave
