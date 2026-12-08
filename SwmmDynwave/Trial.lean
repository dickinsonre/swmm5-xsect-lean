import SwmmDynwave.Loop
/-!
# One routing step of `dynwave_execute`, with every loop order made explicit

`dynwave_execute` (dynwave.c 224-262) is

    initRoutingStep();
    while ( Steps < MaxTrials ) {
        initNodeStates();
        findLinkFlows(tStep);
        converged = findNodeDepths(tStep);
        Steps++;
        if ( Steps > 1 ) { if ( converged ) break;  findBypassedLinks(); }
    }

Here the per-link and per-node arithmetic is a parameter (`Kernels`). What is
fixed is which array each loop reads and which it writes, read off the C source:

| loop                               | C lines          | writes        | reads                     |
|------------------------------------|------------------|---------------|---------------------------|
| initRoutingStep (nodes, links)     | 276-293          | own element   | own element               |
| initNodeStates                     | 297-331          | own node      | own node                  |
| findLinkFlows, `omp for`           | 387-395          | own link      | own link, its 2 end nodes |
| findLinkFlows, updateNodeFlows     | 398-401, 528-589 | 2 end nodes   | own link                  |
| findNodeDepths, `omp for`          | 609-623          | own node      | own node                  |
| findNodeDepths, convergence test   | 626-630          | nothing       | all nodes                 |
| findBypassedLinks                  | 335-345          | own link      | its 2 end nodes           |

A `Schedule` picks the visiting order of each loop. The theorems say when the
result is the same for every schedule.

Scope (stage 1): every link is a true conduit and every node is a non-outfall
node, so the non-conduit loop (dynwave.c 404-411) and `link_setOutfallDepth`
(605) are not in this model yet.
-/
namespace SwmmDynwave

variable {ι κ L N : Type} [DecidableEq ι] [DecidableEq κ]

/-- Mutable state of a routing step: `Link[]`/`Conduit[]` and `Node[]`/`Xnode[]`. -/
structure State (ι κ L N : Type) where
  link : ι → L
  node : κ → N

/-- The per-element arithmetic. The argument lists are the read sets in the table above. -/
structure Kernels (ι κ L N : Type) where
  /-- `Link[i].node1`, `Link[i].node2` -/
  n1 : ι → κ
  n2 : ι → κ
  /-- initRoutingStep, node part and link part -/
  stepNode : κ → N → N
  stepLink : ι → L → L
  /-- initNodeStates -/
  initNode : κ → N → N
  /-- dwflow_findConduitFlow (skipped inside when the link is bypassed):
      link, `Steps`, own state, upstream node, downstream node -/
  linkFlow : ι → Nat → L → N → N → L
  /-- updateNodeFlows: what link `i` adds to its upstream / downstream node -/
  accUp : ι → L → N → N
  accDn : ι → L → N → N
  /-- setNodeDepth, plus setting `Xnode[i].converged` -/
  nodeDepth : κ → Nat → N → N
  /-- `Xnode[i].converged` -/
  converged : N → Bool
  /-- findBypassedLinks -/
  bypass : ι → L → N → N → L

/-- Visiting orders for the loops inside one trial. -/
structure Schedule (ι κ : Type) where
  initNodes   : List κ
  flowLinks   : List ι   -- `omp for`
  accLinks    : List ι   -- serial in the engine
  depthNodes  : List κ   -- `omp for`
  convNodes   : List κ
  bypassLinks : List ι

/-- Every loop visits each link, or each node, of the network exactly once. -/
structure Schedule.Valid (links : List ι) (nodes : List κ) (sch : Schedule ι κ) : Prop where
  initNodes   : nodes.Perm sch.initNodes
  flowLinks   : links.Perm sch.flowLinks
  accLinks    : links.Perm sch.accLinks
  depthNodes  : nodes.Perm sch.depthNodes
  convNodes   : nodes.Perm sch.convNodes
  bypassLinks : links.Perm sch.bypassLinks

/-- The schedule that visits everything in network order, as a serial run does. -/
def Schedule.serial (links : List ι) (nodes : List κ) : Schedule ι κ :=
  ⟨nodes, links, links, nodes, nodes, links⟩

omit [DecidableEq ι] [DecidableEq κ] in
theorem Schedule.serial_valid (links : List ι) (nodes : List κ) :
    (Schedule.serial links nodes).Valid links nodes :=
  ⟨.refl _, .refl _, .refl _, .refl _, .refl _, .refl _⟩

/-- initNodeStates; findLinkFlows; findNodeDepths. Returns the new state and `converged`. -/
def trial (K : Kernels ι κ L N) (sch : Schedule ι κ) (steps : Nat) (s : State ι κ L N) :
    State ι κ L N × Bool :=
  let node0 := sweep K.initNode sch.initNodes s.node
  let link1 := sweep (fun i l => K.linkFlow i steps l (node0 (K.n1 i)) (node0 (K.n2 i)))
                 sch.flowLinks s.link
  let node1 := scatter2 K.n1 K.n2 (fun i => K.accUp i (link1 i)) (fun i => K.accDn i (link1 i))
                 sch.accLinks node0
  let node2 := sweep (fun k n => K.nodeDepth k steps n) sch.depthNodes node1
  (⟨link1, node2⟩, sch.convNodes.all (fun k => K.converged (node2 k)))

/-- findBypassedLinks. -/
def bypassLinks (K : Kernels ι κ L N) (order : List ι) (s : State ι κ L N) : State ι κ L N :=
  ⟨sweep (fun i l => K.bypass i l (s.node (K.n1 i)) (s.node (K.n2 i))) order s.link, s.node⟩

/-- The `while ( Steps < MaxTrials )` loop. `fuel` is `MaxTrials - Steps`.
    Returns the final state, `Steps`, and `converged`. -/
def loop (K : Kernels ι κ L N) (sched : Nat → Schedule ι κ) :
    Nat → Nat → Bool → State ι κ L N → State ι κ L N × Nat × Bool
  | 0, steps, conv, s => (s, steps, conv)
  | fuel + 1, steps, _, s =>
    let r := trial K (sched steps) steps s
    if steps + 1 > 1 then
      if r.2 then (r.1, steps + 1, true)
      else loop K sched fuel (steps + 1) r.2 (bypassLinks K (sched steps).bypassLinks r.1)
    else loop K sched fuel (steps + 1) r.2 r.1

/-- initRoutingStep. -/
def initRoutingStep (K : Kernels ι κ L N) (stepNodes : List κ) (stepLinks : List ι)
    (s : State ι κ L N) : State ι κ L N :=
  ⟨sweep K.stepLink stepLinks s.link, sweep K.stepNode stepNodes s.node⟩

/-- `dynwave_execute`: one routing time step. `sched t` is the schedule used in trial `t`. -/
def execute (K : Kernels ι κ L N) (stepNodes : List κ) (stepLinks : List ι)
    (sched : Nat → Schedule ι κ) (maxTrials : Nat) (s : State ι κ L N) :
    State ι κ L N × Nat × Bool :=
  loop K sched maxTrials 0 false (initRoutingStep K stepNodes stepLinks s)

/-! ## Order independence -/

omit [DecidableEq ι] [DecidableEq κ] in
/-- The convergence test does not depend on the order nodes are examined. -/
theorem all_perm {l₁ l₂ : List κ} (h : l₁.Perm l₂) (p : κ → Bool) : l₁.all p = l₂.all p := by
  rw [Bool.eq_iff_iff]; simp [List.all_eq_true, h.mem_iff]

/-- **Thread-count form.** Two schedules that agree on the order of the serial
    `updateNodeFlows` loop give the same trial, whatever orders they use in the
    other loops. No property of the arithmetic is used, so this holds for
    IEEE doubles as well as for exact numbers. -/
theorem trial_parallel_indep (K : Kernels ι κ L N) {links : List ι} {nodes : List κ}
    (hl : links.Nodup) (hn : nodes.Nodup) {sch sch' : Schedule ι κ}
    (hv : sch.Valid links nodes) (hv' : sch'.Valid links nodes)
    (hacc : sch.accLinks = sch'.accLinks) (steps : Nat) (s : State ι κ L N) :
    trial K sch steps s = trial K sch' steps s := by
  have e0 : sweep K.initNode sch.initNodes s.node = sweep K.initNode sch'.initNodes s.node :=
    sweep_perm _ (hv.initNodes.symm.trans hv'.initNodes) (hv.initNodes.nodup_iff.mp hn) _
  have e1 : ∀ (nd : κ → N),
      sweep (fun i l => K.linkFlow i steps l (nd (K.n1 i)) (nd (K.n2 i))) sch.flowLinks s.link =
      sweep (fun i l => K.linkFlow i steps l (nd (K.n1 i)) (nd (K.n2 i))) sch'.flowLinks s.link :=
    fun nd => sweep_perm _ (hv.flowLinks.symm.trans hv'.flowLinks)
      (hv.flowLinks.nodup_iff.mp hl) _
  have e2 : ∀ (nd : κ → N),
      sweep (fun k n => K.nodeDepth k steps n) sch.depthNodes nd =
      sweep (fun k n => K.nodeDepth k steps n) sch'.depthNodes nd :=
    fun nd => sweep_perm _ (hv.depthNodes.symm.trans hv'.depthNodes)
      (hv.depthNodes.nodup_iff.mp hn) _
  have e3 : ∀ (p : κ → Bool), sch.convNodes.all p = sch'.convNodes.all p :=
    fun p => all_perm (hv.convNodes.symm.trans hv'.convNodes) p
  simp only [trial, e0, e1, e2, e3, hacc]

/-- **Link-numbering form.** If what the links add to a node commutes (true for
    exact sums, not for floating-point sums), every valid schedule gives the same trial. -/
theorem trial_sched_indep (K : Kernels ι κ L N) {links : List ι} {nodes : List κ}
    (hl : links.Nodup) (hn : nodes.Nodup)
    (hc : ∀ lk : ι → L, Commuting (fun i => K.accUp i (lk i)) (fun i => K.accDn i (lk i)))
    {sch sch' : Schedule ι κ} (hv : sch.Valid links nodes) (hv' : sch'.Valid links nodes)
    (steps : Nat) (s : State ι κ L N) :
    trial K sch steps s = trial K sch' steps s := by
  -- change the accumulation order first, then everything else
  let mid : Schedule ι κ := { sch with accLinks := sch'.accLinks }
  have hmid : mid.Valid links nodes :=
    ⟨hv.initNodes, hv.flowLinks, hv'.accLinks, hv.depthNodes, hv.convNodes, hv.bypassLinks⟩
  have h1 : trial K sch steps s = trial K mid steps s := by
    have e : ∀ (lk : ι → L) (nd : κ → N),
        scatter2 K.n1 K.n2 (fun i => K.accUp i (lk i)) (fun i => K.accDn i (lk i)) sch.accLinks nd =
        scatter2 K.n1 K.n2 (fun i => K.accUp i (lk i)) (fun i => K.accDn i (lk i)) sch'.accLinks nd :=
      fun lk nd => scatter2_perm _ _ _ _ (hc lk) (hv.accLinks.symm.trans hv'.accLinks) nd
    simp only [trial, e, mid]
  exact h1.trans (trial_parallel_indep K hl hn hmid hv' rfl steps s)

omit [DecidableEq κ] in
/-- findBypassedLinks does not depend on its order. -/
theorem bypassLinks_perm (K : Kernels ι κ L N) {l₁ l₂ : List ι} (h : l₁.Perm l₂)
    (hnd : l₁.Nodup) (s : State ι κ L N) : bypassLinks K l₁ s = bypassLinks K l₂ s := by
  simp only [bypassLinks, sweep_perm _ h hnd]

/-- The trial loop gives the same result for two schedule sequences whenever
    each pair of trials does. -/
theorem loop_congr (K : Kernels ι κ L N) {links : List ι} (hl : links.Nodup)
    (sched sched' : Nat → Schedule ι κ)
    (hb : ∀ t, links.Perm (sched t).bypassLinks) (hb' : ∀ t, links.Perm (sched' t).bypassLinks)
    (ht : ∀ t s, trial K (sched t) t s = trial K (sched' t) t s)
    (fuel steps : Nat) (conv : Bool) (s : State ι κ L N) :
    loop K sched fuel steps conv s = loop K sched' fuel steps conv s := by
  induction fuel generalizing steps conv s with
  | zero => rfl
  | succ fuel ih =>
    have eb : ∀ s, bypassLinks K (sched steps).bypassLinks s =
                   bypassLinks K (sched' steps).bypassLinks s :=
      fun s => bypassLinks_perm K ((hb steps).symm.trans (hb' steps))
        ((hb steps).nodup_iff.mp hl) s
    simp only [loop, ht steps s, eb, ih]

/-- **Thread-count form for the whole routing step.** If every trial keeps the
    engine's serial order in `updateNodeFlows`, the state, the trial count and
    the convergence flag after `dynwave_execute` are the same for every valid
    choice of order in all the other loops. No property of the arithmetic is used. -/
theorem execute_parallel_indep (K : Kernels ι κ L N) {links : List ι} {nodes : List κ}
    (hl : links.Nodup) (hn : nodes.Nodup)
    {stepNodes stepNodes' : List κ} {stepLinks stepLinks' : List ι}
    (hsn : nodes.Perm stepNodes) (hsn' : nodes.Perm stepNodes')
    (hsl : links.Perm stepLinks) (hsl' : links.Perm stepLinks')
    (sched sched' : Nat → Schedule ι κ)
    (hv : ∀ t, (sched t).Valid links nodes) (hv' : ∀ t, (sched' t).Valid links nodes)
    (hacc : ∀ t, (sched t).accLinks = (sched' t).accLinks)
    (maxTrials : Nat) (s : State ι κ L N) :
    execute K stepNodes stepLinks sched maxTrials s =
    execute K stepNodes' stepLinks' sched' maxTrials s := by
  have e0 : initRoutingStep K stepNodes stepLinks s = initRoutingStep K stepNodes' stepLinks' s := by
    simp only [initRoutingStep,
      sweep_perm K.stepLink (hsl.symm.trans hsl') (hsl.nodup_iff.mp hl),
      sweep_perm K.stepNode (hsn.symm.trans hsn') (hsn.nodup_iff.mp hn)]
  simp only [execute, e0]
  exact loop_congr K hl sched sched' (fun t => (hv t).bypassLinks) (fun t => (hv' t).bypassLinks)
    (fun t s => trial_parallel_indep K hl hn (hv t) (hv' t) (hacc t) t s) _ _ _ _

/-- **Link-numbering form for the whole routing step.** If what the links add
    to a node commutes, `dynwave_execute` gives the same state, trial count and
    convergence flag for every valid choice of order in every loop. -/
theorem execute_sched_indep (K : Kernels ι κ L N) {links : List ι} {nodes : List κ}
    (hl : links.Nodup) (hn : nodes.Nodup)
    (hc : ∀ lk : ι → L, Commuting (fun i => K.accUp i (lk i)) (fun i => K.accDn i (lk i)))
    {stepNodes stepNodes' : List κ} {stepLinks stepLinks' : List ι}
    (hsn : nodes.Perm stepNodes) (hsn' : nodes.Perm stepNodes')
    (hsl : links.Perm stepLinks) (hsl' : links.Perm stepLinks')
    (sched sched' : Nat → Schedule ι κ)
    (hv : ∀ t, (sched t).Valid links nodes) (hv' : ∀ t, (sched' t).Valid links nodes)
    (maxTrials : Nat) (s : State ι κ L N) :
    execute K stepNodes stepLinks sched maxTrials s =
    execute K stepNodes' stepLinks' sched' maxTrials s := by
  have e0 : initRoutingStep K stepNodes stepLinks s = initRoutingStep K stepNodes' stepLinks' s := by
    simp only [initRoutingStep,
      sweep_perm K.stepLink (hsl.symm.trans hsl') (hsl.nodup_iff.mp hl),
      sweep_perm K.stepNode (hsn.symm.trans hsn') (hsn.nodup_iff.mp hn)]
  simp only [execute, e0]
  exact loop_congr K hl sched sched' (fun t => (hv t).bypassLinks) (fun t => (hv' t).bypassLinks)
    (fun t s => trial_sched_indep K hl hn hc (hv t) (hv' t) t s) _ _ _ _

end SwmmDynwave
