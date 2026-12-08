import SwmmDynwave.Trial
/-!
# Stage 1 kernels: free-surface conduits between junctions (EPA SWMM 5.2.4)

A transcription, over exact rationals, of the per-link and per-node arithmetic
that `Trial.lean` leaves open:

| Lean               | C source (tag v5.2.4)                         |
|--------------------|-----------------------------------------------|
| `momentum`         | dwflow.c 164-292, `dwflow_findConduitFlow`    |
| `linkFlow`         | dwflow.c 99-162 (the glue before `momentum`)  |
| `accUp`, `accDn`   | dynwave.c 528-589, `updateNodeFlows`          |
| `localLosses`      | dwflow.c 556-574, `findLocalLosses`           |
| `junctionDepth`    | dynwave.c 636-762, `setNodeDepth`             |
| `initNode`         | dynwave.c 297-331, `initNodeStates`           |
| `stepNode/Link`    | dynwave.c 276-293, `initRoutingStep`          |
| `bypass`           | dynwave.c 335-345, `findBypassedLinks`        |

Left as parameters (`Prims`), because they are not rational functions or are
later stages: `pow(x, 1.33333)`, cross-section area and hydraulic radius, the
Froude number, `findSurfArea` with its flow classification, `checkNormalFlow`,
node surface area, and `exp(-15 f)` in the surcharged branch of `setNodeDepth`.

Both surcharge methods are in: EXTRAN (the surcharged branch of `setNodeDepth`)
and SLOT (depths not capped at full, no surcharged branch; the slot's area and
width live in the `area` and `surf` parameters).

Not in: closed links (`setting == 0`), culverts, force mains, flap gates, user
flow limits, evaporation and seepage in the momentum equation, ponding, storage
nodes and outfalls, and non-conduit links (see `Stage4.lean`).
-/
namespace SwmmDynwave

def FUDGE : Rat := 1/10000          -- consts.h 72
def GRAVITY : Rat := 322/10         -- consts.h 37
def MAXVELOCITY : Rat := 50         -- dwflow.c 37
def OMEGA : Rat := 1/2              -- dynwave.c 61

/-- `SGN(x)`, macros.h 33. -/
def sgn (x : Rat) : Rat := if x < 0 then -1 else 1
/-- `fabs(x)`. -/
def rabs (x : Rat) : Rat := if x < 0 then -x else x
/-- `MAX(x,y)` and `MIN(x,y)`, macros.h 28-29. -/
def rmax (x y : Rat) : Rat := if x ≥ y then x else y
def rmin (x y : Rat) : Rat := if x ≤ y then x else y

inductive FlowClass where
  | dry | upDry | dnDry | subcritical | supcritical | upCritical | dnCritical
  deriving DecidableEq, Repr

inductive Damping where
  | noDamping | partialDamping | fullDamping
  deriving DecidableEq, Repr

/-! ## The momentum equation for one conduit -/

/-- `sigma` from the Froude number, dwflow.c 192-194. -/
def froudeWeight (froude : Rat) : Rat :=
  if froude ≤ 1/2 then 1 else if froude ≥ 1 then 0 else 2 * (1 - froude)

/-- `x + (y - x) * rho`, the upstream weighting of dwflow.c 200-201. -/
def blend (x y rho : Rat) : Rat := x + (y - x) * rho

/-- `findLocalLosses`, dwflow.c 556-574. -/
def localLosses (cIn cOut cAvg a1 a2 aMid q0 : Rat) : Rat :=
  let q := rabs q0
  let l1 : Rat := 0 + (if a1 > FUDGE then cIn * (q / a1) else 0)
  let l2 := l1 + (if a2 > FUDGE then cOut * (q / a2) else 0)
  l2 + (if aMid > FUDGE then cAvg * (q / aMid) else 0)

/-- `dq1`, the friction term, dwflow.c 214. -/
def friction (pow133 : Rat → Rat) (dt roughFactor rWtd v : Rat) : Rat :=
  dt * roughFactor / pow133 rWtd * rabs v

/-- What `dwflow_findConduitFlow` has in hand at line 164. -/
structure MomentumIn where
  steps : Nat
  dt : Rat
  length : Rat           -- Conduit[k].modLength
  barrels : Rat
  qOld : Rat             -- Link[j].oldFlow / barrels
  qLast : Rat            -- Conduit[k].q1
  aOld : Rat             -- MAX(Conduit[k].a2, FUDGE)
  h1 : Rat
  h2 : Rat
  y1 : Rat
  yFull : Rat
  a1 : Rat
  a2 : Rat
  aMid : Rat
  r1 : Rat
  rMid : Rat
  flowClass : FlowClass
  isFull : Bool
  closedShape : Bool     -- !xsect_isOpen(xsect->type)
  damping : Damping      -- InertDamping
  roughFactor : Rat      -- Conduit[k].roughFactor
  normalFlowLtd : Bool   -- NormalFlowLtd != NEITHER
  depth1 : Rat           -- Node[n1].newDepth
  depth2 : Rat           -- Node[n2].newDepth
  hasLosses : Bool       -- Conduit[k].hasLosses
  cLossInlet : Rat       -- Link[j].cLossInlet
  cLossOutlet : Rat
  cLossAvg : Rat

/-- `dq5`, the local losses term, dwflow.c 229-233. -/
def lossTerm (m : MomentumIn) : Rat :=
  if m.hasLosses then
    localLosses m.cLossInlet m.cLossOutlet m.cLossAvg m.a1 m.a2 m.aMid m.qLast / 2 / m.length * m.dt
  else 0

structure MomentumOut where
  q : Rat                -- Conduit[k].q1, per barrel
  dqdh : Rat             -- Link[j].dqdh
  a1 : Rat               -- Conduit[k].a1
  newFlow : Rat          -- Link[j].newFlow
  flowClass : FlowClass

/-- dwflow.c 164-292. `pow133 x` is `pow(x, 1.33333)`, `froudeOf v` is
    `link_getFroude(j, v, yMid)`, `normalFlow q` is `checkNormalFlow(j, q, y1, y2, a1, r1)`. -/
def momentum (pow133 froudeOf normalFlow : Rat → Rat) (m : MomentumIn) : MomentumOut :=
  -- 165-180: dry conduit
  if m.flowClass = .dry ∨ m.flowClass = .upDry ∨ m.flowClass = .dnDry ∨ m.aMid ≤ FUDGE then
    { q := 0, dqdh := GRAVITY * m.dt * m.aMid / m.length * m.barrels,
      a1 := (m.a1 + m.a2) / 2, newFlow := 0, flowClass := m.flowClass }
  else
    -- 183-184
    let v0 := m.qLast / m.aMid
    let v := if rabs v0 > MAXVELOCITY then MAXVELOCITY * sgn m.qLast else v0
    -- 187-189
    let froude := froudeOf v
    let fc := if m.flowClass = .subcritical ∧ froude > 1 then FlowClass.supcritical else m.flowClass
    -- 192-194
    let sigma0 : Rat := froudeWeight froude
    -- 198-201
    let rho : Rat := if !m.isFull ∧ m.qLast > 0 ∧ m.h1 ≥ m.h2 then sigma0 else 1
    let aWtd := blend m.a1 m.aMid rho
    let rWtd := blend m.r1 m.rMid rho
    -- 204-208
    let sigma1 : Rat := match m.damping with
      | .noDamping => 1
      | .fullDamping => 0
      | .partialDamping => sigma0
    let sigma : Rat := if m.isFull ∧ m.closedShape then 0 else sigma1
    -- 214-233 (no force main, no evaporation or seepage)
    let dq1 := friction pow133 m.dt m.roughFactor rWtd v
    let dq2 := m.dt * GRAVITY * aWtd * (m.h2 - m.h1) / m.length
    let dq3 := if sigma > 0 then 2 * v * (m.aMid - m.aOld) * sigma else 0
    let dq4 := if sigma > 0 then m.dt * v * v * (m.a2 - m.a1) / m.length * sigma else 0
    let dq5 := lossTerm m
    -- 239-243
    let denom := 1 + dq1 + dq5
    let qA := (m.qOld - dq2 + dq3 + dq4) / denom
    let dqdh := 1 / denom * GRAVITY * m.dt * aWtd / m.length * m.barrels
    -- 248-259
    let qB := if qA > 0 ∧ m.normalFlowLtd ∧ m.y1 < m.yFull ∧
                 (fc = .subcritical ∨ fc = .supcritical) then normalFlow qA else qA
    -- 263-267
    let qC := if m.steps > 0 then
        let qr := (1 - OMEGA) * m.qLast + OMEGA * qB
        if qr * m.qLast < 0 then (1/1000) * sgn qr else qr
      else qB
    -- 280-281
    let qD := if qC > FUDGE ∧ m.depth1 ≤ FUDGE then FUDGE else qC
    let qE := if qD < -FUDGE ∧ m.depth2 ≤ FUDGE then -FUDGE else qD
    { q := qE, dqdh := dqdh, a1 := m.aMid, newFlow := qE * m.barrels, flowClass := fc }

/-! ## Depth at a junction -/

structure DepthIn where
  steps : Nat
  dt : Rat
  yOld : Rat             -- Node[i].oldDepth
  yLast : Rat            -- Node[i].newDepth
  inflow : Rat
  outflow : Rat
  oldNetInflow : Rat
  newSurfArea : Rat      -- Xnode[i].newSurfArea
  minSurfArea : Rat
  yCrown : Rat           -- crownElev - invertElev
  fullDepth : Rat
  surDepth : Rat
  headTol : Rat
  sumdqdh : Rat          -- Xnode[i].sumdqdh
  oldSurfArea : Rat      -- Xnode[i].oldSurfArea
  upTerminal : Bool      -- Node[i].degree < 0
  slot : Bool            -- SurchargeMethod == SLOT

structure DepthOut where
  yNew : Rat
  overflow : Rat
  surfArea : Rat         -- Xnode[i].oldSurfArea, when it is written
  surcharged : Bool
  converged : Bool

/-- The depth change of a surcharged node, dynwave.c 718-735, with
    `e = exp(-15 f)` passed in. -/
def surchargedDy (corr dQ sumdqdh oldSurfArea dt yLast yCrown e : Rat) : Rat :=
  let denom := sumdqdh + (if yLast < 5/4 * yCrown then (oldSurfArea / dt - sumdqdh) * e else 0)
  if denom = 0 then 0 else corr * dQ / denom

/-- dynwave.c 636-762 for a junction with `ALLOW_PONDING NO` and
    `SURCHARGE_METHOD EXTRAN`, together with the convergence flag of 615-621.
    `expm f` is `exp(-15.0 * f)`. -/
def junctionDepth (expm : Rat → Rat) (d : DepthIn) : DepthOut :=
  let surfArea := rmax d.newSurfArea d.minSurfArea                     -- 669-670
  let dQ := d.inflow - d.outflow                                       -- 673
  let dV := (1/2) * (d.oldNetInflow + dQ) * d.dt                       -- 674
  -- 677-691: only the EXTRAN method has a surcharged branch
  let isSurcharged : Bool := !d.slot ∧ d.yCrown > 0 ∧ d.yLast > d.yCrown
  let y0 :=
    if isSurcharged then
      let corr : Rat := if d.upTerminal then 3/5 else 1                -- 719-720
      let e := expm ((d.yLast - d.yCrown) / d.yCrown)                   -- 726-727
      let yS := d.yLast + surchargedDy corr dQ d.sumdqdh d.oldSurfArea d.dt d.yLast d.yCrown e
      if yS < d.yCrown then d.yCrown - FUDGE else yS                    -- 735-736
    else
      let yN := d.yOld + dV / surfArea                                 -- 696-697
      if d.steps > 0 then (1 - OMEGA) * d.yLast + OMEGA * yN else yN   -- 703-706
  let y1 := if y0 < 0 then 0 else y0                                   -- 744
  let yMax := d.fullDepth + d.surDepth                                 -- 747-748
  let flooded : Bool := y1 > yMax                                      -- 751
  let ovf := dV / d.dt                                                 -- 782
  let overflow := if flooded then (if ovf < FUDGE then 0 else ovf) else 0   -- 668, 792
  let yNew := if flooded then yMax else y1                             -- 784
  { yNew := yNew, overflow := overflow, surfArea := surfArea, surcharged := isSurcharged,
    converged := !(rabs (d.yLast - yNew) > d.headTol) }                -- 617-621

/-! ## Mutable state and the network -/

structure LinkSt where
  oldFlow : Rat          -- Link[j].oldFlow
  q1 : Rat               -- Conduit[k].q1
  a1 : Rat               -- Conduit[k].a1
  a2 : Rat               -- Conduit[k].a2
  newFlow : Rat          -- Link[j].newFlow
  dqdh : Rat             -- Link[j].dqdh
  surfArea1 : Rat
  surfArea2 : Rat
  lossRate : Rat         -- Conduit[k].evapLossRate + Conduit[k].seepLossRate
  flowClass : FlowClass
  bypassed : Bool

structure NodeSt where
  oldDepth : Rat
  newDepth : Rat
  oldNetInflow : Rat
  newLatFlow : Rat
  losses : Rat
  inflow : Rat
  outflow : Rat
  newSurfArea : Rat      -- Xnode[i].newSurfArea
  oldSurfArea : Rat      -- Xnode[i].oldSurfArea
  sumdqdh : Rat          -- Xnode[i].sumdqdh
  overflow : Rat
  converged : Bool       -- Xnode[i].converged

/-- What `findSurfArea` (dwflow.c 417-550) hands back. -/
structure SurfOut where
  h1 : Rat
  h2 : Rat
  y1 : Rat
  y2 : Rat
  flowClass : FlowClass
  surfArea1 : Rat
  surfArea2 : Rat

/-- Fixed data of a network and of the run. -/
structure Net (ι κ : Type) where
  n1 : ι → κ
  n2 : ι → κ
  length : ι → Rat
  barrels : ι → Rat
  yFull : ι → Rat
  offset1 : ι → Rat
  offset2 : ι → Rat
  roughFactor : ι → Rat
  closedShape : ι → Bool
  cLossInlet : ι → Rat
  cLossOutlet : ι → Rat
  cLossAvg : ι → Rat
  invert : κ → Rat
  yCrown : κ → Rat
  fullDepth : κ → Rat
  surDepth : κ → Rat
  upTerminal : κ → Bool  -- Node[i].degree < 0 (flowrout.c 330)
  dt : Rat
  minSurfArea : Rat
  headTol : Rat
  damping : Damping
  normalFlowLtd : Bool
  slot : Bool            -- SURCHARGE_METHOD SLOT

/-- The parts of the engine that stage 1 does not transcribe. -/
structure Prims (ι κ : Type) where
  pow133 : Rat → Rat                                   -- pow(x, 1.33333)
  area : ι → Rat → Rat                                 -- getArea(xsect, y, 0)
  hydRad : ι → Rat → Rat                               -- getHydRad(xsect, y)
  froude : ι → Rat → Rat → Rat                         -- link_getFroude(j, v, y)
  surf : ι → Rat → Rat → Rat → Rat → Rat → Rat → SurfOut   -- findSurfArea(j, q, length, h1, h2, y1, y2)
  normalFlow : ι → Rat → Rat → Rat → Rat → Rat → Rat   -- checkNormalFlow(j, q, y1, y2, a1, r1)
  nodeSurf : κ → Rat → Rat                             -- node_getSurfArea(i, depth)
  expm : Rat → Rat                                     -- exp(-15.0 * f)

variable {ι κ : Type}

/-- dwflow.c 99-162 followed by `momentum`; a bypassed link is skipped (dynwave.c 392). -/
def linkFlow (W : Net ι κ) (P : Prims ι κ) (i : ι) (steps : Nat) (l : LinkSt)
    (nd1 nd2 : NodeSt) : LinkSt :=
  if l.bypassed then l else
    let z1 := W.invert (W.n1 i) + W.offset1 i                          -- 110-111
    let z2 := W.invert (W.n2 i) + W.offset2 i
    let h1 := rmax (nd1.newDepth + W.invert (W.n1 i)) z1               -- 112-115
    let h2 := rmax (nd2.newDepth + W.invert (W.n2 i)) z2
    -- 119-128: depths are capped at full depth only without the slot
    let y1 := if W.slot then rmax (h1 - z1) FUDGE else rmin (rmax (h1 - z1) FUDGE) (W.yFull i)
    let y2 := if W.slot then rmax (h2 - z2) FUDGE else rmin (rmax (h2 - z2) FUDGE) (W.yFull i)
    let sf := P.surf i l.q1 (W.length i) h1 h2 y1 y2                   -- 140
    let yMid := (1/2) * (sf.y1 + sf.y2)                                -- 150
    let m : MomentumIn :=
      { steps := steps, dt := W.dt, length := W.length i, barrels := W.barrels i,
        qOld := l.oldFlow / W.barrels i, qLast := l.q1, aOld := rmax l.a2 FUDGE,
        h1 := sf.h1, h2 := sf.h2, y1 := sf.y1, yFull := W.yFull i,
        a1 := P.area i sf.y1, a2 := P.area i sf.y2, aMid := P.area i yMid,
        r1 := P.hydRad i sf.y1, rMid := P.hydRad i yMid,
        flowClass := sf.flowClass,
        isFull := sf.y1 ≥ W.yFull i ∧ sf.y2 ≥ W.yFull i,              -- 161-162
        closedShape := W.closedShape i, damping := W.damping,
        roughFactor := W.roughFactor i, normalFlowLtd := W.normalFlowLtd,
        depth1 := nd1.newDepth, depth2 := nd2.newDepth,
        hasLosses := !(W.cLossInlet i = 0 ∧ W.cLossOutlet i = 0 ∧ W.cLossAvg i = 0),  -- link.c 1149-1153
        cLossInlet := W.cLossInlet i, cLossOutlet := W.cLossOutlet i, cLossAvg := W.cLossAvg i }
    let o := momentum P.pow133 (fun v => P.froude i v yMid)
               (fun q => P.normalFlow i q sf.y1 sf.y2 m.a1 m.r1) m
    { l with q1 := o.q, a1 := o.a1, newFlow := o.newFlow, dqdh := o.dqdh,
             surfArea1 := sf.surfArea1, surfArea2 := sf.surfArea2, flowClass := o.flowClass }

/-- `x += d` on the four node accumulators that `updateNodeFlows` touches. -/
def addTo (n : NodeSt) (dIn dOut dSurf dDqdh : Rat) : NodeSt :=
  { n with inflow := n.inflow + dIn, outflow := n.outflow + dOut,
           newSurfArea := n.newSurfArea + dSurf, sumdqdh := n.sumdqdh + dDqdh }

/-- Half of the conduit's evaporation and seepage loss (dynwave.c 556-572, both ends not outfalls). -/
def lossShare (W : Net ι κ) (i : ι) (l : LinkSt) : Rat :=
  if l.lossRate * W.barrels i > 0 then l.lossRate * W.barrels i / 2 else 0

/-- `updateNodeFlows` on the upstream node (dynwave.c 544-588). -/
def accUp (W : Net ι κ) (i : ι) (l : LinkSt) (n : NodeSt) : NodeSt :=
  addTo n (if l.newFlow ≥ 0 then 0 else -l.newFlow)
          ((if l.newFlow ≥ 0 then l.newFlow else 0) + lossShare W i l)
          (l.surfArea1 * W.barrels i) l.dqdh

/-- `updateNodeFlows` on the downstream node. -/
def accDn (W : Net ι κ) (i : ι) (l : LinkSt) (n : NodeSt) : NodeSt :=
  addTo n (if l.newFlow ≥ 0 then l.newFlow else 0)
          ((if l.newFlow ≥ 0 then 0 else -l.newFlow) + lossShare W i l)
          (l.surfArea2 * W.barrels i) l.dqdh

/-- initNodeStates (dynwave.c 297-331), `ALLOW_PONDING NO`. -/
def initNode (P : Prims ι κ) (k : κ) (n : NodeSt) : NodeSt :=
  { n with newSurfArea := P.nodeSurf k n.newDepth,
           inflow := if n.newLatFlow ≥ 0 then n.newLatFlow else 0,
           outflow := if n.newLatFlow ≥ 0 then n.losses else n.losses - n.newLatFlow,
           sumdqdh := 0 }

/-- setNodeDepth and the convergence flag (dynwave.c 615-621, 636-762). -/
def nodeDepth (W : Net ι κ) (P : Prims ι κ) (k : κ) (steps : Nat) (n : NodeSt) : NodeSt :=
  let o := junctionDepth P.expm
    { steps := steps, dt := W.dt, yOld := n.oldDepth, yLast := n.newDepth,
      inflow := n.inflow, outflow := n.outflow, oldNetInflow := n.oldNetInflow,
      newSurfArea := n.newSurfArea, minSurfArea := W.minSurfArea, yCrown := W.yCrown k,
      fullDepth := W.fullDepth k, surDepth := W.surDepth k, headTol := W.headTol,
      sumdqdh := n.sumdqdh, oldSurfArea := n.oldSurfArea, upTerminal := W.upTerminal k,
      slot := W.slot }
  { n with newDepth := o.yNew, overflow := o.overflow, converged := o.converged,
           oldSurfArea := if o.surcharged then n.oldSurfArea else o.surfArea }   -- 700

/-- The stage 1 engine as an instance of the generic routing step. -/
def kernels (W : Net ι κ) (P : Prims ι κ) : Kernels ι κ LinkSt NodeSt where
  n1 := W.n1
  n2 := W.n2
  stepNode := fun _ n => { n with converged := false }                              -- 279-283
  stepLink := fun _ l => { l with bypassed := false, surfArea1 := 0, surfArea2 := 0,
                                  a2 := l.a1 }                                      -- 284-292
  initNode := initNode P
  linkFlow := linkFlow W P
  accUp := accUp W
  accDn := accDn W
  nodeDepth := nodeDepth W P
  converged := fun n => n.converged
  bypass := fun _ l nd1 nd2 => { l with bypassed := nd1.converged && nd2.converged }  -- 340-343

/-! ## The additions in `updateNodeFlows` commute in exact arithmetic -/

theorem addTo_comm (n : NodeSt) (a b c d a' b' c' d' : Rat) :
    addTo (addTo n a b c d) a' b' c' d' = addTo (addTo n a' b' c' d') a b c d := by
  simp only [addTo, NodeSt.mk.injEq, true_and, and_true]
  refine ⟨?_, ?_, ?_, ?_⟩ <;> grind

theorem acc_commuting (W : Net ι κ) (lk : ι → LinkSt) :
    Commuting (fun i => accUp W i (lk i)) (fun i => accDn W i (lk i)) :=
  ⟨fun _ _ _ => addTo_comm .., fun _ _ _ => addTo_comm .., fun _ _ _ => addTo_comm ..⟩

/-! ## Order independence of the stage 1 engine -/

variable [DecidableEq ι] [DecidableEq κ]

/-- **Exact arithmetic: any order, any numbering.** For every network of
    free-surface conduits and junctions, every time step and every starting
    state, `dynwave_execute` ends in the same state, with the same number of
    trials and the same convergence flag, whatever order each loop of each
    trial visits the links and nodes in. -/
theorem stage1_order_independent (W : Net ι κ) (P : Prims ι κ)
    {links : List ι} {nodes : List κ} (hl : links.Nodup) (hn : nodes.Nodup)
    {stepNodes stepNodes' : List κ} {stepLinks stepLinks' : List ι}
    (hsn : nodes.Perm stepNodes) (hsn' : nodes.Perm stepNodes')
    (hsl : links.Perm stepLinks) (hsl' : links.Perm stepLinks')
    (sched sched' : Nat → Schedule ι κ)
    (hv : ∀ t, (sched t).Valid links nodes) (hv' : ∀ t, (sched' t).Valid links nodes)
    (maxTrials : Nat) (s : State ι κ LinkSt NodeSt) :
    execute (kernels W P) stepNodes stepLinks sched maxTrials s =
    execute (kernels W P) stepNodes' stepLinks' sched' maxTrials s :=
  execute_sched_indep (kernels W P) hl hn (fun lk => acc_commuting W lk)
    hsn hsn' hsl hsl' sched sched' hv hv' maxTrials s

/-- **Thread-count form for stage 1.** With the serial `updateNodeFlows` order
    left as the engine has it, the other loops may run in any order. The proof
    (`execute_parallel_indep`) uses no property of the numbers. -/
theorem stage1_thread_independent (W : Net ι κ) (P : Prims ι κ)
    {links : List ι} {nodes : List κ} (hl : links.Nodup) (hn : nodes.Nodup)
    {stepNodes stepNodes' : List κ} {stepLinks stepLinks' : List ι}
    (hsn : nodes.Perm stepNodes) (hsn' : nodes.Perm stepNodes')
    (hsl : links.Perm stepLinks) (hsl' : links.Perm stepLinks')
    (sched sched' : Nat → Schedule ι κ)
    (hv : ∀ t, (sched t).Valid links nodes) (hv' : ∀ t, (sched' t).Valid links nodes)
    (hacc : ∀ t, (sched t).accLinks = (sched' t).accLinks)
    (maxTrials : Nat) (s : State ι κ LinkSt NodeSt) :
    execute (kernels W P) stepNodes stepLinks sched maxTrials s =
    execute (kernels W P) stepNodes' stepLinks' sched' maxTrials s :=
  execute_parallel_indep (kernels W P) hl hn hsn hsn' hsl hsl' sched sched' hv hv' hacc maxTrials s

end SwmmDynwave
