import SwmmDynwave.LidSnow
/-!
# Stage 6a: orifices and weirs (link.c)

Transcribed over exact rationals, no flap gate:

| Lean            | C (tag v5.2.4)                                           |
|-----------------|----------------------------------------------------------|
| `sideOrifice`   | link.c `orifice_getInflow` + `orifice_getFlow`, side orifice, flow from node 1 |
| `transWeir`     | link.c `weir_getInflow` + `weir_getFlow`, transverse weir that can surcharge |

`sqrt` and `pow` are parameters. `cOrif` and `cWeir` are the coefficients
`orifice_setSetting` stores: `cWeir = cOrif * sqrt(opening / 2)` for a side
orifice. `cSurcharge` is what `weir_validate` stores:
`q(full height) / sqrt(height / 2)`, where `qFull` is the weir equation's flow
at a head equal to the weir height.
-/
namespace SwmmDynwave

/-- Villemonte's submergence factor `(1 - r^p)^0.385`, as the C applies it. -/
def villemonte (pow : Rat → Rat → Rat) (p r : Rat) : Rat := pow (1 - pow r p) (385/1000)

/-- Side orifice, `h1 ≥ h2`, opening `yOpen = setting * yFull`, crest `hcrest`. -/
def sideOrifice (sqrt : Rat → Rat) (pow : Rat → Rat → Rat) (cOrif cWeir hcrest yOpen h1 h2 : Rat) : Rat :=
  let hcrown := hcrest + yOpen
  let hmid := (hcrest + hcrown) / 2
  let f := if h1 < hcrown ∧ hcrown > hcrest then (h1 - hcrest) / (hcrown - hcrest) else 1
  let head := if f < 1 then h1 - hcrest else if h2 < hmid then h1 - hmid else h1 - h2
  if head ≤ FUDGE then 0
  else
    let q := if f ≤ 0 then 0 else if f < 1 then cWeir * pow f (3/2) else cOrif * sqrt head
    if f < 1 ∧ h2 > hcrest then q * villemonte pow (3/2) ((h2 - hcrest) / (h1 - hcrest)) else q

/-- **At the crown a side orifice drops the submergence factor.** With the
    tailwater between the crest and mid-opening, the weir formula used below
    the crown, evaluated at the crown (`f = 1`), is `cWeir` times Villemonte's
    factor; the orifice formula used at the crown gives `cWeir` exactly (it
    is built to match the *unsubmerged* weir). So as the upstream level rises
    through the crown the flow jumps by the factor itself. -/
theorem sideOrifice_crown_jump (sqrt : Rat → Rat) (pow : Rat → Rat → Rat) (cOrif hcrest yOpen h2 : Rat)
    (hmid : h2 < hcrest + yOpen / 2) (hf : FUDGE < yOpen / 2) :
    let cWeir := cOrif * sqrt (yOpen / 2)
    sideOrifice sqrt pow cOrif cWeir hcrest yOpen (hcrest + yOpen) h2 = cWeir := by
  intro cWeir
  have e2 : (hcrest + (hcrest + yOpen)) / 2 = hcrest + yOpen / 2 := by
    rw [Rat.div_def, Rat.div_def]; grind
  have e3 : hcrest + yOpen - (hcrest + yOpen / 2) = yOpen / 2 := by
    rw [Rat.div_def]; grind
  have hval : sideOrifice sqrt pow cOrif cWeir hcrest yOpen (hcrest + yOpen) h2 = cWeir := by
    unfold sideOrifice; dsimp only
    rw [e2]
    (repeat' split) <;> grind
  exact hval

/-- Below the crown with the same tailwater the flow is `cWeir * f^1.5 * V`:
    the factor `V` multiplies the weir formula. -/
theorem sideOrifice_below_crown (sqrt : Rat → Rat) (pow : Rat → Rat → Rat) (cOrif cWeir hcrest yOpen h1 h2 : Rat)
    (hy : 0 < yOpen) (hlo : hcrest < h2) (hle : h2 ≤ h1) (hup : h1 < hcrest + yOpen) (hF : FUDGE < h1 - hcrest) :
    sideOrifice sqrt pow cOrif cWeir hcrest yOpen h1 h2 =
      cWeir * pow ((h1 - hcrest) / (hcrest + yOpen - hcrest)) (3/2) *
        villemonte pow (3/2) ((h2 - hcrest) / (h1 - hcrest)) := by
  unfold sideOrifice; dsimp only
  have hf1 : (h1 - hcrest) / (hcrest + yOpen - hcrest) < 1 := by
    apply rat_div_lt (by grind); grind
  have hf0 : 0 < (h1 - hcrest) / (hcrest + yOpen - hcrest) := rat_div_pos (by grind) (by grind)
  (repeat' split) <;> grind

/-- Transverse weir that can surcharge, `h1 ≥ h2`, flow from node 1.
    `weirQ head` is `weir_getFlow`'s q1 (the weir equation). -/
def transWeir (sqrt : Rat → Rat) (pow : Rat → Rat → Rat) (weirQ : Rat → Rat) (cSurcharge hcrest yFull h1 h2 : Rat) : Rat :=
  let hcrown := hcrest + yFull
  let head := h1 - hcrest
  if head ≤ FUDGE then 0
  else if h1 ≥ hcrown then
    let y := (hcrest + hcrown) / 2
    let hd := if h2 < y then h1 - y else h1 - h2
    cSurcharge * sqrt hd
  else
    let q := weirQ head
    if h2 > hcrest then q * villemonte pow (3/2) ((h2 - hcrest) / (h1 - hcrest)) else q

/-- **The surcharged weir has the same jump.** `cSurcharge` matches the
    unsubmerged weir at the crown, so at the crown the flow is `weirQ yFull`,
    while just below it the weir equation carries Villemonte's factor. -/
theorem transWeir_crown (sqrt : Rat → Rat) (pow : Rat → Rat → Rat) (weirQ : Rat → Rat) (hcrest yFull h2 : Rat)
    (hy : FUDGE < yFull) (hmid : h2 < hcrest + yFull / 2)
    (hsq : sqrt (yFull / 2) ≠ 0) :
    let cSurcharge := weirQ yFull / sqrt (yFull / 2)
    transWeir sqrt pow weirQ cSurcharge hcrest yFull (hcrest + yFull) h2 = weirQ yFull := by
  intro cS
  unfold transWeir; dsimp only
  rw [if_neg (by grind), if_pos (by grind)]
  have e2 : (hcrest + (hcrest + yFull)) / 2 = hcrest + yFull / 2 := by
    rw [Rat.div_def, Rat.div_def]; grind
  have e3 : hcrest + yFull - (hcrest + yFull / 2) = yFull / 2 := by
    rw [Rat.div_def]; grind
  rw [e2, if_pos hmid, e3]
  exact rat_div_mul_cancel hsq

/-! ## V-notch weirs that are partly open -/

/-- The exponent of `weir_getFlow`'s equation for the central flow `q1` of a
    V-notch weir: a partly open notch (`setting < 1`) is treated as a
    trapezoid, whose central section is rectangular (`h^1.5`). -/
def vnotchFlowExp (setting : Rat) : Rat := if setting < 1 then 3/2 else 5/2

/-- The exponent `weir_getInflow` uses in Villemonte's correction of `q1`:
    `weirPower[Weir[k].type]`, 2.5 for every V-notch. -/
def vnotchSubmergeExp (_setting : Rat) : Rat := 5/2

/-- **A partly open V-notch corrects its rectangular centre with the
    triangle's exponent.** The two exponents agree only when the weir is
    fully open. -/
theorem vnotch_exponents (setting : Rat) :
    vnotchFlowExp setting = vnotchSubmergeExp setting ↔ ¬ setting < 1 := by
  unfold vnotchFlowExp vnotchSubmergeExp
  split
  · rename_i h; simp only [h, not_true_eq_false, iff_false]; decide +kernel
  · rename_i h; simp only [h, not_false_eq_true, iff_true]

/-! ## Force mains (forcmain.c) -/

/-- `forcemain_getFricFactor`; `sjFactor e hrad re` is the Swamee-Jain branch
    (`0.25 / log10(...)^2`, a parameter). The recursion for the transition
    zone is unfolded once, as in the C. -/
def fricFactor (sjFactor : Rat → Rat → Rat → Rat) (e hrad re0 : Rat) : Rat :=
  let re := if re0 < 10 then 10 else re0
  if re ≤ 2000 then 64 / re
  else if re < 4000 then 32/1000 + (sjFactor e hrad 4000 - 32/1000) * (re - 2000) / 2000
  else sjFactor e hrad re

/-- **The Darcy-Weisbach friction factor is continuous where its formula
    changes**: laminar `64/Re` reaches 0.032 at Re = 2000, where the
    transition line starts, and the transition line reaches the Swamee-Jain
    value at Re = 4000, whatever that value is. -/
theorem fricFactor_joins (sjFactor : Rat → Rat → Rat → Rat) (e hrad : Rat) :
    fricFactor sjFactor e hrad 2000 = 32/1000 ∧
    32/1000 + (sjFactor e hrad 4000 - 32/1000) * (4000 - 2000) / 2000 = sjFactor e hrad 4000 ∧
    fricFactor sjFactor e hrad 4000 = sjFactor e hrad 4000 := by
  refine ⟨?_, ?_, ?_⟩
  · unfold fricFactor; simp only [show ¬ ((2000 : Rat) < 10) by decide, show ((2000 : Rat) ≤ 2000) by decide, if_false, if_true]
    decide +kernel
  · have : (sjFactor e hrad 4000 - 32/1000) * (4000 - 2000) / 2000 = sjFactor e hrad 4000 - 32/1000 := by
      rw [Rat.div_def]; grind
    grind
  · unfold fricFactor; simp only [show ¬ ((4000 : Rat) < 10) by decide, show ¬ ((4000 : Rat) ≤ 2000) by decide,
      show ¬ ((4000 : Rat) < 4000) by decide, if_false]

end SwmmDynwave
