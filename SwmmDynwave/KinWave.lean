import SwmmDynwave.TimeStep
/-!
# Stage 2b: kinematic wave and steady flow routing order (flowrout.c 152-210)

```c
/* flowrout.c 186-207 (flowrout_execute, KW and SF) */
    for (i = 0; i < Nobjects[LINK]; i++)
    {
        j = links[i];
        ...
        qin  = getLinkInflow(j, tStep);
        if ( routingModel == SF )
            steps += steadyflow_execute(j, &qin, &qout, tStep);
        else
            steps += kinwave_execute(j, &qin, &qout, tStep);
        Link[j].newFlow = qout;
        Node[ Link[j].node1 ].outflow += qin;
        Node[ Link[j].node2 ].inflow += qout;
    }
```

`links[]` is a topological order from `toposort.c`, and `getLinkInflow` reads
the upstream node's `inflow` (through `node_getMaxOutflow`), so each link must
come after every link that feeds its upstream node. Here the per-link solve
is a parameter `f`. The theorem: any two link orders that differ by swapping
neighbouring links that do not feed each other give the same result, in exact
arithmetic. That covers every pair of topological orders of the network.
-/
namespace SwmmDynwave

variable {ι κ N : Type} [DecidableEq ι] [DecidableEq κ]

/-- One pass: `q = f(i, node[n1 i])`; `link[i] = q`; node outflow and inflow sums. -/
def kwStep (n1 n2 : ι → κ) (f : ι → N → Rat × Rat) (gOut gIn : Rat → N → N)
    (s : (ι → Rat × Rat) × (κ → N)) (i : ι) : (ι → Rat × Rat) × (κ → N) :=
  let q := f i (s.2 (n1 i))
  (modify s.1 i (fun _ => q), modify (modify s.2 (n1 i) (gOut q.1)) (n2 i) (gIn q.2))

def kwRun (n1 n2 : ι → κ) (f : ι → N → Rat × Rat) (gOut gIn : Rat → N → N)
    (order : List ι) (s : (ι → Rat × Rat) × (κ → N)) : (ι → Rat × Rat) × (κ → N) :=
  order.foldl (kwStep n1 n2 f gOut gIn) s

/-- Two links are independent when neither feeds the other's upstream node and
    they leave different nodes (one outlet per node under KW, ERROR 133). -/
def Indep (n1 n2 : ι → κ) (i j : ι) : Prop :=
  i ≠ j ∧ n1 i ≠ n1 j ∧ n2 i ≠ n1 j ∧ n2 j ≠ n1 i

/-- Swapping two neighbouring independent links changes nothing, when the
    inflow additions commute (exact arithmetic; two links can feed the same node). -/
theorem kwStep_swap (n1 n2 : ι → κ) (f : ι → N → Rat × Rat) (gOut gIn : Rat → N → N)
    (hc : ∀ a b x, gIn a (gIn b x) = gIn b (gIn a x)) {i j : ι} (h : Indep n1 n2 i j)
    (s : (ι → Rat × Rat) × (κ → N)) :
    kwStep n1 n2 f gOut gIn (kwStep n1 n2 f gOut gIn s i) j =
    kwStep n1 n2 f gOut gIn (kwStep n1 n2 f gOut gIn s j) i := by
  obtain ⟨hij, h11, h21, h12⟩ := h
  -- each link reads its upstream node before and after the other link: same value
  have rj : modify (modify s.2 (n1 i) (gOut (f i (s.2 (n1 i))).1)) (n2 i) (gIn (f i (s.2 (n1 i))).2) (n1 j)
      = s.2 (n1 j) := by
    simp [modify, Ne.symm h11, Ne.symm h21]
  have ri : modify (modify s.2 (n1 j) (gOut (f j (s.2 (n1 j))).1)) (n2 j) (gIn (f j (s.2 (n1 j))).2) (n1 i)
      = s.2 (n1 i) := by
    simp [modify, h11, Ne.symm h12]
  simp only [kwStep, rj, ri, Prod.mk.injEq]
  constructor
  · funext k; simp only [modify]; by_cases a : k = j <;> by_cases b : k = i <;> simp_all
  · generalize f i (s.2 (n1 i)) = qi
    generalize f j (s.2 (n1 j)) = qj
    funext k
    simp only [modify]
    by_cases a1 : k = n1 i <;> by_cases a2 : k = n2 i <;> by_cases b1 : k = n1 j <;>
      by_cases b2 : k = n2 j <;> simp_all

/-- Orders reachable from each other by swapping neighbouring independent links. -/
inductive SwapEq (n1 n2 : ι → κ) : List ι → List ι → Prop
  | refl (l) : SwapEq n1 n2 l l
  | swap (pre post : List ι) (i j : ι) (h : Indep n1 n2 i j) :
      SwapEq n1 n2 (pre ++ i :: j :: post) (pre ++ j :: i :: post)
  | trans {a b c} : SwapEq n1 n2 a b → SwapEq n1 n2 b c → SwapEq n1 n2 a c

/-- **Kinematic wave and steady flow routing give the same result for every
    link order reachable by such swaps**, in exact arithmetic. -/
theorem kwRun_swapEq (n1 n2 : ι → κ) (f : ι → N → Rat × Rat) (gOut gIn : Rat → N → N)
    (hc : ∀ a b x, gIn a (gIn b x) = gIn b (gIn a x)) {l₁ l₂ : List ι} (h : SwapEq n1 n2 l₁ l₂)
    (s : (ι → Rat × Rat) × (κ → N)) :
    kwRun n1 n2 f gOut gIn l₁ s = kwRun n1 n2 f gOut gIn l₂ s := by
  induction h generalizing s with
  | refl => rfl
  | swap pre post i j hij =>
    simp only [kwRun, List.foldl_append, List.foldl_cons]
    rw [kwStep_swap n1 n2 f gOut gIn hc hij]
  | trans _ _ ih1 ih2 => exact (ih1 s).trans (ih2 s)

end SwmmDynwave
