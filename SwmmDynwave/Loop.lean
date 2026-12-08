/-!
# In-place loops over an indexed store

The two kinds of `for` loop that `dynwave.c` is built from, written as folds over
an explicit visiting order, so that "the order does not matter" is a statement
that can be proved or refuted.

* `sweep`   : `for i in order:  a[i] = body(i, a[i])`
  Each pass rewrites its own element only, from its own old value. This is the
  shape of the two `#pragma omp for` loops (dynwave.c 389-394 and 611-622).
* `scatter2`: `for i in order:  b[t1 i] = g1(i, b[t1 i]);  b[t2 i] = g2(i, b[t2 i])`
  Each pass adds into two elements of another array. This is `updateNodeFlows`
  (dynwave.c 398-401, 528-589), which the engine runs serially.

Nothing in this file mentions a number: the results hold for any element type.
-/
namespace SwmmDynwave

variable {ι κ α β : Type} [DecidableEq ι] [DecidableEq κ]

/-- `a[i] = g(a[i])` on a store indexed by `ι`. -/
def modify (f : ι → α) (i : ι) (g : α → α) : ι → α :=
  fun j => if j = i then g (f i) else f j

@[simp] theorem modify_self (f : ι → α) (i : ι) (g : α → α) : modify f i g i = g (f i) := by
  simp [modify]

@[simp] theorem modify_ne (f : ι → α) {i j : ι} (g : α → α) (h : j ≠ i) :
    modify f i g j = f j := by
  simp [modify, h]

/-! ## `sweep`: every pass writes its own element only -/

/-- `for i in order: a[i] = body(i, a[i])`. -/
def sweep (body : ι → α → α) (order : List ι) (s : ι → α) : ι → α :=
  order.foldl (fun s i => modify s i (body i)) s

/-- A sweep that visits no index twice is the simultaneous ("parallel") update:
    element `j` ends as `body j` of its value before the loop, whatever was
    visited before it. -/
theorem sweep_apply (body : ι → α → α) (order : List ι) (hnd : order.Nodup)
    (s : ι → α) (j : ι) :
    sweep body order s j = if j ∈ order then body j (s j) else s j := by
  induction order generalizing s with
  | nil => simp [sweep]
  | cons i rest ih =>
    have hi : i ∉ rest := (List.nodup_cons.mp hnd).1
    have hr : rest.Nodup := (List.nodup_cons.mp hnd).2
    have step : sweep body (i :: rest) s = sweep body rest (modify s i (body i)) := rfl
    rw [step, ih hr]
    by_cases hji : j = i
    · subst hji; simp [hi]
    · simp [hji]

/-- Two orders that visit the same indices once each give the same store. -/
theorem sweep_perm (body : ι → α → α) {l₁ l₂ : List ι} (h : l₁.Perm l₂) (hnd : l₁.Nodup)
    (s : ι → α) : sweep body l₁ s = sweep body l₂ s := by
  funext j
  rw [sweep_apply body l₁ hnd, sweep_apply body l₂ (h.nodup_iff.mp hnd)]
  simp [h.mem_iff]

/-- If the order covers every index, the loop is exactly `a[j] = body(j, a[j])` for all `j`. -/
theorem sweep_complete (body : ι → α → α) (order : List ι) (hnd : order.Nodup)
    (hall : ∀ j, j ∈ order) (s : ι → α) : sweep body order s = fun j => body j (s j) := by
  funext j
  rw [sweep_apply body order hnd]; simp [hall j]

/-! ## `scatter2`: every pass adds into two elements of another store -/

/-- Point updates commute when they hit different elements, or when the two
    element-level functions commute. -/
theorem modify_comm (f : κ → β) (a b : κ) (g h : β → β) (hc : ∀ x, g (h x) = h (g x)) :
    modify (modify f a g) b h = modify (modify f b h) a g := by
  funext j
  simp only [modify]
  by_cases hab : a = b
  · subst hab
    by_cases hja : j = a
    · simp [hja, hc]
    · simp [hja]
  · have hba : ¬ b = a := fun e => hab e.symm
    by_cases hja : j = a
    · subst hja; simp [hab]
    · by_cases hjb : j = b
      · subst hjb; simp [hba]
      · simp [hja, hjb]

/-- One pass of `updateNodeFlows`: link `i` adds into its upstream and downstream node. -/
def scatterStep (t1 t2 : ι → κ) (g1 g2 : ι → β → β) (s : κ → β) (i : ι) : κ → β :=
  modify (modify s (t1 i) (g1 i)) (t2 i) (g2 i)

/-- `for i in order: b[t1 i] = g1(i, b[t1 i]); b[t2 i] = g2(i, b[t2 i])`. -/
def scatter2 (t1 t2 : ι → κ) (g1 g2 : ι → β → β) (order : List ι) (s : κ → β) : κ → β :=
  order.foldl (scatterStep t1 t2 g1 g2) s

/-- What "the additions commute" means for a scatter loop. -/
structure Commuting (g1 g2 : ι → β → β) : Prop where
  c11 : ∀ i j x, g1 i (g1 j x) = g1 j (g1 i x)
  c12 : ∀ i j x, g1 i (g2 j x) = g2 j (g1 i x)
  c22 : ∀ i j x, g2 i (g2 j x) = g2 j (g2 i x)

omit [DecidableEq ι] in
theorem scatterStep_comm (t1 t2 : ι → κ) (g1 g2 : ι → β → β) (hc : Commuting g1 g2)
    (s : κ → β) (i j : ι) :
    scatterStep t1 t2 g1 g2 (scatterStep t1 t2 g1 g2 s i) j =
    scatterStep t1 t2 g1 g2 (scatterStep t1 t2 g1 g2 s j) i := by
  unfold scatterStep
  -- move the two updates of `j` in front of the two updates of `i`, one swap at a time
  rw [modify_comm (modify s (t1 i) (g1 i)) (t2 i) (t1 j) (g2 i) (g1 j)
        (fun x => (hc.c12 j i x).symm)]
  rw [modify_comm s (t1 i) (t1 j) (g1 i) (g1 j) (fun x => hc.c11 i j x)]
  rw [modify_comm (modify (modify s (t1 j) (g1 j)) (t1 i) (g1 i)) (t2 i) (t2 j) (g2 i) (g2 j)
        (fun x => hc.c22 i j x)]
  rw [modify_comm (modify s (t1 j) (g1 j)) (t1 i) (t2 j) (g1 i) (g2 j)
        (fun x => hc.c12 i j x)]

omit [DecidableEq ι] in
/-- A scatter loop whose additions commute gives the same store in any order. -/
theorem scatter2_perm (t1 t2 : ι → κ) (g1 g2 : ι → β → β) (hc : Commuting g1 g2)
    {l₁ l₂ : List ι} (h : l₁.Perm l₂) (s : κ → β) :
    scatter2 t1 t2 g1 g2 l₁ s = scatter2 t1 t2 g1 g2 l₂ s := by
  unfold scatter2
  exact h.foldl_eq' (fun x _ y _ z => scatterStep_comm t1 t2 g1 g2 hc z x y) s

end SwmmDynwave
