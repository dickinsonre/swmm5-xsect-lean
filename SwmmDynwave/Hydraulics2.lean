import SwmmDynwave.Inlets
/-!
# Stage 6e: the rest of the regulators, culverts, inlets and LID layers

Transcribed over exact rationals (`sqrt`, `pow` parameters):

| Lean              | C (tag v5.2.4)                                              |
|-------------------|-------------------------------------------------------------|
| `bottomOrifice`   | link.c `orifice_getInflow` + `orifice_getFlow`, bottom orifice, tailwater above the crest |
| `sideflowExps`    | link.c `weir_getFlow` / `weir_getInflow`, side-flow weir exponents |
| `flapQ`           | link.c `orifice_getFlow`'s flap-gate head loss               |
| `roadwayKt`       | roadway.c `getCd`'s submergence factor at equal levels       |
| `culvertTransition` | culvert.c `getTransitionFlow`                              |
| `sagCurb`         | inlet.c `findOnSagCurbFlows` (vertical throat)               |
| `trenchLimit`     | lidproc.c `trenchFluxRates`, the rate limits                 |
-/
namespace SwmmDynwave

/-! ## Bottom orifice -/

/-- Bottom orifice with the tailwater `h2` above the crest: head `h1 - h2`,
    `f = head / hCrit`, weir equation below `hCrit` with Villemonte's factor
    on top, orifice equation at and above it. `cWeir = cOrif * sqrt(hCrit)`. -/
def bottomOrifice (sqrt : Rat → Rat) (pow : Rat → Rat → Rat) (cOrif hCrit hcrest h1 h2 : Rat) : Rat :=
  let head := h1 - h2
  let f := rmin (head / hCrit) 1
  if head ≤ FUDGE then 0
  else
    let cWeir := cOrif * sqrt hCrit
    let q := if f < 1 then cWeir * pow f (3/2) else cOrif * sqrt head
    if f < 1 then q * villemonte pow (3/2) ((h2 - hcrest) / (h1 - hcrest)) else q

/-- **At `head = hCrit` a submerged bottom orifice drops Villemonte's factor**
    (finding 19): the orifice equation gives `cWeir` exactly, while the weir
    branch just below carries the factor, although its head `h1 - h2` already
    accounts for the tailwater. -/
theorem bottomOrifice_at_hCrit (sqrt : Rat → Rat) (pow : Rat → Rat → Rat) (cOrif hCrit hcrest h2 : Rat)
    (hc : FUDGE < hCrit) :
    bottomOrifice sqrt pow cOrif hCrit hcrest (h2 + hCrit) h2 = cOrif * sqrt hCrit := by
  unfold bottomOrifice; dsimp only
  have e : h2 + hCrit - h2 = hCrit := by grind
  have e1 : hCrit / hCrit = 1 := by rw [Rat.div_def]; exact Rat.mul_inv_cancel _ (by unfold FUDGE at hc; grind)
  rw [e, e1]
  unfold rmin; (repeat' split) <;> grind

theorem bottomOrifice_below_hCrit (sqrt : Rat → Rat) (pow : Rat → Rat → Rat) (cOrif hCrit hcrest h1 h2 : Rat)
    (hc : 0 < hCrit) (hF : FUDGE < h1 - h2) (hlt : h1 - h2 < hCrit) :
    bottomOrifice sqrt pow cOrif hCrit hcrest h1 h2 =
      cOrif * sqrt hCrit * pow ((h1 - h2) / hCrit) (3/2) *
        villemonte pow (3/2) ((h2 - hcrest) / (h1 - hcrest)) := by
  have hf : (h1 - h2) / hCrit < 1 := rat_div_lt hc (by grind)
  unfold bottomOrifice; dsimp only
  unfold rmin; (repeat' split) <;> grind

/-! ## Side-flow weir -/

/-- (flow equation's head exponent, Villemonte exponent) for a side-flow
    weir's `q1`: forward flow uses `L^0.83 h^1.67`, reverse flow the
    transverse `L h^1.5`; `weir_getInflow` always corrects with 5/3. -/
def sideflowExps (dir : Rat) : Rat × Rat := (if dir < 0 then 3/2 else 167/100, 5/3)

/-- **In reverse flow a side-flow weir is corrected with the wrong exponent**
    (the second case of finding 18). Forward flow also uses 1.67 against
    5/3, the C's own rounding. -/
theorem sideflow_reverse_mismatch : (sideflowExps (-1)).1 ≠ (sideflowExps (-1)).2 := by
  unfold sideflowExps; decide +kernel

/-! ## Flap gates -/

/-- `orifice_getFlow` with a flap gate (orifice branch): the flow is
    recomputed at the head less the gate loss, floored at 0. -/
def flapQ (q : Rat → Rat) (hLoss head : Rat) : Rat := q (rmax (head - hLoss) 0)

/-- **A flap gate never adds flow**, for any flow law that rises with head
    and any non-negative loss. -/
theorem flapQ_le (q : Rat → Rat) (hm : ∀ a b, 0 ≤ a → a ≤ b → q a ≤ q b) (hLoss head : Rat)
    (hl : 0 ≤ hLoss) (hh : 0 ≤ head) : flapQ q hLoss head ≤ q head := by
  unfold flapQ
  apply hm
  · unfold rmax; split <;> grind
  · unfold rmax; split <;> grind

/-! ## Roadway weir -/

/-- The last point of roadway.c's submergence tables (`htH = 1`). -/
def roadwayKt (paved : Bool) : Rat := if paved then 2/5 else 6/25

/-- **With equal water levels the roadway weir still passes 40% (paved) or
    24% (gravel) of its free flow.** In the engine dynamic wave's sign-flip
    reset (±0.001 cfs) hides it: the flow changes sign every step at that
    size. -/
theorem roadway_equal_levels : roadwayKt true = 2/5 ∧ roadwayKt false = 6/25 ∧
    0 < roadwayKt true ∧ 0 < roadwayKt false := by
  unfold roadwayKt; decide +kernel

/-! ## Culvert transition -/

/-- `getTransitionFlow`: linear between the unsubmerged flow at `y1` and the
    submerged flow at `y2`. -/
def culvertTransition (q1 q2 y1 y2 y : Rat) : Rat := q1 + (q2 - q1) * (y - y1) / (y2 - y1)

/-- **The culvert's transition zone joins both equations**: it equals the
    unsubmerged flow at `0.95 D` and the submerged flow at `y2`. -/
theorem culvertTransition_ends (q1 q2 y1 y2 : Rat) (h : y2 ≠ y1) :
    culvertTransition q1 q2 y1 y2 y1 = q1 ∧ culvertTransition q1 q2 y1 y2 y2 = q2 := by
  unfold culvertTransition
  have hd : y2 - y1 ≠ 0 := by grind
  constructor
  · rw [show y1 - y1 = 0 by grind]; grind
  · rw [Rat.div_def, Rat.mul_assoc, Rat.mul_inv_cancel _ hd]; grind

/-! ## On-sag curb opening -/

/-- `findOnSagCurbFlows` for a depressed gutter (`a > 0`, `L ≤ 12 ft`),
    vertical throat: weir up to `dweir = h + a`, orifice above `dorif = 1.4 h`,
    linear blend between. `weirQ`, `orifQ` are the two equations. -/
def sagCurb (weirQ orifQ : Rat → Rat) (h a d : Rat) : Rat :=
  let dorif := 7/5 * h
  let dweir := h + a
  if d > dorif then orifQ d
  else if d < dweir then weirQ d
  else
    let r := (d - dweir) / (dorif - dweir)
    (1 - r) * weirQ dweir + r * orifQ dorif

/-- **With a gutter depression deeper than 0.4 h there is no blend**: the
    weir equation runs right up to `1.4 h` and the orifice equation takes over
    above it, so the capture jumps from `weirQ(1.4 h)` to `orifQ` there. -/
theorem sagCurb_no_blend (weirQ orifQ : Rat → Rat) (h a d : Rat) (ha : 2/5 * h < a) :
    (d ≤ 7/5 * h → sagCurb weirQ orifQ h a d = weirQ d) ∧
    (d > 7/5 * h → sagCurb weirQ orifQ h a d = orifQ d) := by
  unfold sagCurb; dsimp only
  constructor
  · intro hd
    have h1 : ¬ d > 7/5 * h := by grind
    have e : 7/5 * h = h + 2/5 * h := by
      rw [show (7 : Rat)/5 = 1 + 2/5 by decide +kernel, Rat.add_mul, Rat.one_mul]
    have h2 : d < h + a := by rw [e] at hd; grind
    rw [if_neg h1, if_pos h2]
  · intro hd; rw [if_pos hd]

/-! ## Infiltration trench storage -/

/-- `trenchFluxRates`'s limits on exfiltration, drain flow and inflow
    (storage `S = depth * voidFrac`, room `R = (thickness - depth) * voidFrac`,
    `Sdr` the storage above the drain offset). Returns (inflow, exfil, drain). -/
def trenchLimit (dt S R Sdr inflow evap exfil0 drain0 : Rat) (full : Bool) : Rat × Rat × Rat :=
  let exfil := rmax (rmin exfil0 (inflow - evap + S / dt)) 0
  let drain := if drain0 > 0 then
      rmin drain0 (rmax (-exfil - evap + (if full then inflow else 0) + Sdr / dt) 0) else drain0
  let inflow' := rmin inflow (R / dt + exfil + evap + drain)
  (inflow', exfil, drain)

/-- **The trench's storage stays between empty and full over the step**, as
    long as evaporation does not exceed what is there and the drain sees no
    more than the storage (finding none: the limits hold). -/
theorem trenchLimit_bounds (dt S R Sdr inflow evap exfil0 drain0 : Rat) (full : Bool)
    (hdt : 0 < dt) (hS : 0 ≤ S) (hR : 0 ≤ R) (hSdr : 0 ≤ Sdr) (hSdrS : Sdr ≤ S) (he : 0 ≤ evap)
    (hi : 0 ≤ inflow) (hd0 : 0 ≤ drain0) (hev : evap ≤ inflow + S / dt) (hfull : full = true → R = 0) :
    let o := trenchLimit dt S R Sdr inflow evap exfil0 drain0 full
    0 ≤ S + (o.1 - evap - o.2.1 - o.2.2) * dt ∧ (o.1 - evap - o.2.1 - o.2.2) * dt ≤ R := by
  intro o
  have hSd : S / dt * dt = S := rat_div_mul_cancel (by grind)
  have hSdr' : Sdr / dt * dt = Sdr := rat_div_mul_cancel (by grind)
  have hRd : R / dt * dt = R := rat_div_mul_cancel (by grind)
  have hSdr_le : Sdr / dt ≤ S / dt := by
    rw [Rat.div_def, Rat.div_def]; exact Rat.mul_le_mul_of_nonneg_right hSdrS (Rat.le_of_lt (Rat.inv_pos.mpr hdt))
  generalize S / dt = s at hSd hSdr_le hev
  generalize Sdr / dt = sd at hSdr' hSdr_le
  generalize R / dt = r at hRd
  have hs0 : 0 ≤ s := by
    by_cases h : s < 0
    · have := Rat.mul_lt_mul_of_pos_right h hdt; grind
    · grind
  have hsd0 : 0 ≤ sd := by
    by_cases h : sd < 0
    · have := Rat.mul_lt_mul_of_pos_right h hdt; grind
    · grind
  have hr0 : 0 ≤ r := by
    by_cases h : r < 0
    · have := Rat.mul_lt_mul_of_pos_right h hdt; grind
    · grind
  simp only [o, trenchLimit]
  generalize hx : rmax (rmin exfil0 (inflow - evap + s)) 0 = x
  have hx0 : 0 ≤ x ∧ (x ≤ inflow - evap + s ∨ x = 0) := by
    rw [← hx]; unfold rmax rmin; (repeat' split) <;> grind
  generalize hdr : (if drain0 > 0 then rmin drain0 (rmax (-x - evap + (if full then inflow else 0) + sd) 0) else drain0) = dr
  have hdr0 : 0 ≤ dr ∧ (dr ≤ -x - evap + (if full then inflow else 0) + sd ∨ dr = 0) := by
    rw [← hdr]; unfold rmin rmax; (repeat' split) <;> grind
  generalize hin : rmin inflow (r + x + evap + dr) = i2
  have hi2 : i2 ≤ r + x + evap + dr ∧ (i2 = inflow ∨ i2 = r + x + evap + dr) := by
    rw [← hin]; unfold rmin; split <;> grind
  have key1 : 0 ≤ s + (i2 - evap - x - dr) := by
    cases full <;> simp at hdr0 <;> grind
  have key2 : i2 - evap - x - dr ≤ r := by grind
  constructor
  · have := Rat.mul_le_mul_of_nonneg_right key1 (Rat.le_of_lt hdt)
    rw [Rat.add_mul] at this; grind
  · have := Rat.mul_le_mul_of_nonneg_right key2 (Rat.le_of_lt hdt); grind

end SwmmDynwave
