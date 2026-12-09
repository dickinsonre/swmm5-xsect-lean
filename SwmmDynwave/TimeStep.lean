import SwmmDynwave.Nodes
/-!
# Stage 2a: the variable routing time step (dynwave.c 805-910)

```c
/* dynwave.c 215-230 (dynwave_getRoutingStep) */
    if ( CourantFactor == 0.0 ) return fixedStep;
    if ( fixedStep < MINTIMESTEP ) return fixedStep;
    if ( VariableStep == 0.0 ) VariableStep = MinRouteStep;
    else VariableStep = getVariableStep(fixedStep);
    VariableStep = floor(1000.0 * VariableStep) / 1000.0;
```

`getVariableStep` takes the smallest Courant step over conduits (`getLinkStep`),
then the smallest depth-change step over nodes (`getNodeStep`), and raises the
result to `MinRouteStep`. Each element's candidate step is a parameter here
(`none` when the C code skips that element).
-/
namespace SwmmDynwave

variable {ι : Type}

/-- One pass of `getLinkStep` / `getNodeStep`: keep the smaller candidate. -/
def minStep (t : ι → Option Rat) (acc : Rat) (i : ι) : Rat :=
  match t i with
  | none => acc
  | some x => if x < acc then x else acc

/-- `for i in order: if (t_i exists and t_i < tMin) tMin = t_i`. -/
def minFold (t : ι → Option Rat) (init : Rat) (order : List ι) : Rat :=
  order.foldl (minStep t) init

theorem minStep_le (t : ι → Option Rat) (acc : Rat) (i : ι) : minStep t acc i ≤ acc := by
  unfold minStep; split
  · exact Rat.le_refl
  · split <;> grind

theorem minStep_le_elem (t : ι → Option Rat) (acc : Rat) (i : ι) (x : Rat) (hx : t i = some x) :
    minStep t acc i ≤ x := by
  unfold minStep; rw [hx]; simp only []; split <;> grind

theorem minFold_perm (t : ι → Option Rat) (init : Rat) {l₁ l₂ : List ι} (h : l₁.Perm l₂) :
    minFold t init l₁ = minFold t init l₂ := by
  unfold minFold
  apply h.foldl_eq'
  intro a _ b _ acc
  unfold minStep
  cases ha : t a <;> cases hb : t b <;> simp only []
  rename_i x y
  by_cases h1 : x < acc <;> by_cases h2 : y < acc <;> by_cases h3 : y < x <;> by_cases h4 : x < y <;>
    simp [h1, h2, h3, h4] <;> grind

theorem minFold_le_init (t : ι → Option Rat) (init : Rat) (order : List ι) :
    minFold t init order ≤ init := by
  induction order generalizing init with
  | nil => exact Rat.le_refl
  | cons i rest ih =>
    show minFold t (minStep t init i) rest ≤ init
    exact Rat.le_trans (ih _) (minStep_le t init i)

theorem minFold_le_elem (t : ι → Option Rat) (init : Rat) (order : List ι) (i : ι) (hi : i ∈ order)
    (x : Rat) (hx : t i = some x) : minFold t init order ≤ x := by
  induction order generalizing init with
  | nil => cases hi
  | cons j rest ih =>
    show minFold t (minStep t init j) rest ≤ x
    rcases List.mem_cons.mp hi with h | h
    · subst h
      exact Rat.le_trans (minFold_le_init t _ rest) (minStep_le_elem t init i x hx)
    · exact ih _ h

/-- `getVariableStep`, dynwave.c 805-832. -/
def variableStep (tLink : ι → Option Rat) {κ : Type} (tNode : κ → Option Rat)
    (maxStep minRouteStep : Rat) (links : List ι) (nodes : List κ) : Rat :=
  let a := minFold tLink maxStep links
  let b := minFold tNode a nodes
  let m := if b < a then b else a
  if m < minRouteStep then minRouteStep else m

/-- `dynwave_getRoutingStep` once the variable step is running. -/
def routingStep (v : Rat) : Rat := ((1000 * v).floor : Rat) / 1000

/-- **The variable step does not depend on the order links and nodes are
    examined**, and it never exceeds the user's routing step unless
    `MinRouteStep` does (dynwave.c 184 prevents that). -/
theorem variableStep_perm (tLink : ι → Option Rat) {κ : Type} (tNode : κ → Option Rat)
    (maxStep minRouteStep : Rat) {l₁ l₂ : List ι} {n₁ n₂ : List κ} (hl : l₁.Perm l₂) (hn : n₁.Perm n₂) :
    variableStep tLink tNode maxStep minRouteStep l₁ n₁ = variableStep tLink tNode maxStep minRouteStep l₂ n₂ := by
  simp only [variableStep, minFold_perm tLink maxStep hl, minFold_perm tNode _ hn]

theorem variableStep_bounds (tLink : ι → Option Rat) {κ : Type} (tNode : κ → Option Rat)
    (maxStep minRouteStep : Rat) (links : List ι) (nodes : List κ) (hm : minRouteStep ≤ maxStep) :
    minRouteStep ≤ variableStep tLink tNode maxStep minRouteStep links nodes ∧
    variableStep tLink tNode maxStep minRouteStep links nodes ≤ maxStep := by
  have ha := minFold_le_init tLink maxStep links
  have hb := minFold_le_init tNode (minFold tLink maxStep links) nodes
  unfold variableStep
  dsimp only
  generalize minFold tLink maxStep links = a at ha hb
  generalize minFold tNode a nodes = b at hb
  by_cases h1 : b < a
  · rw [if_pos h1]
    by_cases h2 : b < minRouteStep
    · rw [if_pos h2]; exact ⟨Rat.le_refl, hm⟩
    · rw [if_neg h2]; constructor <;> grind
  · rw [if_neg h1]
    by_cases h2 : a < minRouteStep
    · rw [if_pos h2]; exact ⟨Rat.le_refl, hm⟩
    · rw [if_neg h2]; constructor <;> grind

/-- **Rounding down to a millisecond can push the step below `MinRouteStep`**
    when `MinRouteStep` is not a whole number of milliseconds: with
    `MINIMUM_STEP 0.0015` the step is 0.001 s. It never drops more than 1 ms. -/
theorem routingStep_below_min : routingStep (15/10000) = 1/1000 ∧ (1/1000 : Rat) < 15/10000 := by
  decide +kernel

theorem routingStep_bounds (v : Rat) : v - 1/1000 < routingStep v ∧ routingStep v ≤ v := by
  have h1 := Rat.floor_le (1000 * v)
  have h2 := Rat.lt_floor_add_one (1000 * v)
  push_cast at h2
  have k : (0 : Rat) < (1000 : Rat)⁻¹ := by decide +kernel
  have e1 : 1000 * v * (1000 : Rat)⁻¹ = v := by
    rw [Rat.mul_comm 1000 v, Rat.mul_assoc, Rat.mul_inv_cancel 1000 (by decide), Rat.mul_one]
  have e2 : (1 : Rat) * (1000 : Rat)⁻¹ = 1/1000 := by decide +kernel
  have a := Rat.mul_le_mul_of_nonneg_right h1 (Rat.le_of_lt k)
  have b := Rat.mul_lt_mul_of_pos_right h2 k
  rw [e1] at a b
  rw [Rat.add_mul, e2] at b
  unfold routingStep
  rw [Rat.div_def]
  constructor <;> grind

end SwmmDynwave
