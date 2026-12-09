import SwmmDynwave.Culvert
/-!
# Stage 6c: control rule timing (controls.c, routing.c)

Transcribed over exact rationals (times in seconds here; the C uses days):

| Lean            | C (tag v5.2.4)                                      |
|-----------------|-----------------------------------------------------|
| `timeEq`        | controls.c `compareTimes`, relation `EQ`            |
| `ruleFiresAt`   | routing.c `routing_execute` calls `controls_evaluate` only when the routing time reaches the next rule time (every `RULE_STEP`), passing the routing step; `evaluatePremise` compares `TIME`/`CLOCKTIME` premises with half that step |
-/
namespace SwmmDynwave

/-- `compareTimes(lhs, EQ, rhs, halfStep)`. -/
def timeEq (lhs rhs halfStep : Rat) : Bool :=
  decide (lhs ≥ rhs - halfStep ∧ lhs < rhs + halfStep)

/-- A `SIMULATION TIME = T` premise at the `k`-th rule evaluation, with rule
    step `R` and routing step `h` (fixed steps, rules due at multiples of `R`). -/
def ruleFiresAt (R h T : Rat) (k : Nat) : Bool := timeEq (k * R) T (h / 2)

/-- **A `TIME =` premise between rule evaluations is never true.** With a
    5-minute RULE_STEP and a 5 s routing step, `SIMULATION TIME = 0.1` (360 s)
    is tested at 0, 300, 600, ... s, each time against a window of ±2.5 s
    around 360 s, so the rule never fires. -/
theorem rule_time_missed (k : Nat) : ruleFiresAt 300 5 360 k = false := by
  unfold ruleFiresAt timeEq
  rcases Nat.lt_or_ge k 2 with hk | hk
  · have : (k : Rat) ≤ 1 := by
      have : k ≤ 1 := by omega
      exact_mod_cast this
    simp only [decide_eq_false_iff_not]; grind
  · have : (2 : Rat) ≤ k := by exact_mod_cast hk
    simp only [decide_eq_false_iff_not]; grind

/-- With RULE_STEP 0 the rules run every routing step, and the 72nd step
    (360 s) falls in the window. -/
theorem rule_time_every_step : ruleFiresAt 5 5 360 72 = true := by
  decide +kernel

end SwmmDynwave
