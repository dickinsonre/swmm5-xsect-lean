/-
  Finding 36 (EPA SWMM 5.2.4 infil.c curvenum_getInfil; USEPA issue #206).
  On a rain-free step the inter-event time T advances only when no water is
  ponded:
        if ( depth > MIN_TOTAL_DEPTH && infil->S > 0.0 )
        {
            f1 = infil->f;
            ...
        }
        else infil->T += tstep;
  Water held in depression storage with no evaporation keeps depth > 0, so T
  never reaches the drying time and the next storm is treated as the same
  event: P, F and Se are not reset.
-/
namespace SwmmDynwave.CnInterEvent

/-- One rain-free step of the stock rule. -/
def stepStock (ponded : Bool) (dt T : Rat) : Rat := if ponded then T else T + dt
/-- One rain-free step of the test fix. -/
def stepFix (_ponded : Bool) (dt T : Rat) : Rat := T + dt

def iter (f : Rat → Rat) : Nat → Rat → Rat
  | 0, T => T
  | n + 1, T => iter f n (f T)

/-- Stock: while water stays ponded, T does not move however many dry steps pass. -/
theorem stock_stuck (dt T : Rat) (n : Nat) : iter (stepStock true dt) n T = T := by
  induction n generalizing T with
  | zero => rfl
  | succ n ih => simp [iter, stepStock, ih]

/-- Fix: after n dry steps T has grown by n·dt, ponded or not. -/
theorem fix_counts (p : Bool) (dt T : Rat) (n : Nat) : iter (stepFix p dt) n T = T + n * dt := by
  induction n generalizing T with
  | zero => simp [iter]; grind
  | succ n ih => simp [iter, stepFix, ih]; push_cast; grind

/-- The SI deck: 5-minute steps for 6 days = 1728 steps, drying time 2 days.
    Stock T stays 0 s; the fix reaches 518,400 s, past the 172,800 s drying time. -/
theorem deck_example : iter (stepStock true 300) 1728 0 = 0 ∧ (0 : Rat) + (1728 : Nat) * 300 = 518400 :=
  ⟨stock_stuck 300 0 1728, by decide +kernel⟩

end SwmmDynwave.CnInterEvent
