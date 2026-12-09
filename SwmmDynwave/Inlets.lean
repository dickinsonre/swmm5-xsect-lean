import SwmmDynwave.Controls
/-!
# Stage 6d: street inlet capture (inlet.c)

Transcribed over exact rationals, with the street geometry results (velocity
`V`, splash-over velocity `Vo`, frontal flow ratio `Eo`, side capture ratio
`Rs`) as inputs:

| Lean           | C (tag v5.2.4)                                         |
|----------------|--------------------------------------------------------|
| `grateCapture` | inlet.c `getGrateInletCapture`, its last four lines     |
| `curbCapture`  | inlet.c `getCurbInletCapture`, efficiency and its clamp |
-/
namespace SwmmDynwave

/-- `getGrateInletCapture`: `Q * (Rf*Eo + Rs*(1-Eo))`, `Rf = 1 - 0.09 (V - Vo)` when `V > Vo`. -/
def grateCapture (Q V Vo Eo Rs : Rat) : Rat :=
  let Rf := if V > Vo then 1 - 9/100 * (V - Vo) else 1
  Q * (Rf * Eo + Rs * (1 - Eo))

/-- `getCurbInletCapture` given the efficiency formula's value `E0`. -/
def curbCapture (Q E0 : Rat) : Rat := rmax (rmin E0 1) 0 * Q

/-- **A curb inlet always captures between 0 and the approach flow.** -/
theorem curbCapture_bounds (Q E0 : Rat) (hq : 0 ≤ Q) :
    0 ≤ curbCapture Q E0 ∧ curbCapture Q E0 ≤ Q := by
  unfold curbCapture rmax rmin
  constructor
  · (repeat' split) <;> first | grind | exact Rat.mul_nonneg (by grind) hq
  · (repeat' split)
    · have : E0 * Q ≤ 1 * Q := Rat.mul_le_mul_of_nonneg_right (by grind) hq
      grind
    · grind
    · grind
    · grind

/-- **A grate's capture goes negative when the gutter velocity exceeds the
    splash-over velocity by more than about 11 (ft/s), with the frontal flow
    dominating.** Example: all flow frontal (`Eo = 1`), `V - Vo = 20`: the
    grate "captures" -0.8 of the approach flow. -/
theorem grateCapture_negative : grateCapture 1 21 1 1 0 = -4/5 := by
  decide +kernel

/-- Below that velocity excess, capture is never negative (for `0 ≤ Eo ≤ 1`,
    `Rs ≥ 0`, `Q ≥ 0`). -/
theorem grateCapture_nonneg (Q V Vo Eo Rs : Rat) (hq : 0 ≤ Q) (he0 : 0 ≤ Eo) (he1 : Eo ≤ 1) (hr : 0 ≤ Rs)
    (hv : 9/100 * (V - Vo) ≤ 1) : 0 ≤ grateCapture Q V Vo Eo Rs := by
  unfold grateCapture; dsimp only
  apply Rat.mul_nonneg hq
  have h1 : 0 ≤ Rs * (1 - Eo) := Rat.mul_nonneg hr (by grind)
  split
  · have : 0 ≤ (1 - 9/100 * (V - Vo)) * Eo := Rat.mul_nonneg (by grind) he0
    grind
  · have : 0 ≤ 1 * Eo := by grind
    grind

end SwmmDynwave
