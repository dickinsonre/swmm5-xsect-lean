import SwmmDynwave.GreenAmpt
/-!
# Stage 4b: RDII, the RTK unit hydrographs (rdii.c)

Transcribed over exact rationals, for one unit hydrograph group with one
triangle (the SHORT response) and parameters that do not change by month.
Times are whole seconds, as in the C (`tPeak`, `tBase`, `rainInterval`,
`RdiiStep` are `long`/`int` there).

| Lean            | C (tag v5.2.4)                                   |
|-----------------|--------------------------------------------------|
| `applyIA`       | rdii.c `applyIA`                                 |
| `uhOrd`         | rdii.c `getUnitHydOrd`                           |
| `convol`        | rdii.c `getUnitHydConvol`                        |
| `rainStep`      | rdii.c `getRainfall` + `updateDryPeriod`, one gage interval |
| `rdiiStep`      | one pass of the `createRdiiFile` loop: `getRainfall`, `getUnitHydRdii`, `getNodeRdii` |
| `rainInterval`  | rdii.c `getRainInterval`                         |
| `sampledRain`   | the rain depths `getRainfall` adds up            |

The rain gage is an intensity step function `rain : Nat → Rat` over gage
intervals of `gi` seconds; `gage_setState` at second `t` gives `rain (t / gi)`.
-/
namespace SwmmDynwave

/-! ## Initial abstraction -/

/-- `applyIA`: (net rain depth, new IA used). `dt` in seconds, `iaRecov` per day. -/
def applyIA (iaMax iaRecov iaUsed dt rainDepth : Rat) : Rat × Rat :=
  let ia := rmax (iaMax - iaUsed) 0
  if rainDepth > 0 then
    let net := rmax (rainDepth - ia) 0
    (net, iaUsed + (rainDepth - net))
  else (0, rmax (iaUsed - dt / 86400 * iaRecov) 0)

/-- **Initial abstraction splits the rain exactly**: the net rain is between 0
    and the rain, and what is not passed on is exactly what IA used gains. -/
theorem applyIA_split (iaMax iaRecov iaUsed dt rainDepth : Rat) (h : rainDepth > 0) :
    let o := applyIA iaMax iaRecov iaUsed dt rainDepth
    0 ≤ o.1 ∧ o.1 ≤ rainDepth ∧ o.1 + (o.2 - iaUsed) = rainDepth := by
  intro o; simp only [o, applyIA, if_pos h]
  refine ⟨?_, ?_, ?_⟩
  · unfold rmax; (repeat' split) <;> grind
  · unfold rmax; (repeat' split) <;> grind
  · grind

/-- IA used never goes negative, and never passes `iaMax` from below. -/
theorem applyIA_used (iaMax iaRecov iaUsed dt rainDepth : Rat)
    (h0 : 0 ≤ iaUsed) (hm : iaUsed ≤ iaMax) (hr : 0 ≤ dt / 86400 * iaRecov) :
    let o := applyIA iaMax iaRecov iaUsed dt rainDepth
    0 ≤ o.2 ∧ o.2 ≤ iaMax := by
  intro o; simp only [o, applyIA]
  split
  · dsimp only; unfold rmax; (repeat' split) <;> grind
  · dsimp only; unfold rmax; split <;> grind

/-! ## The unit hydrograph and the convolution -/

/-- `getUnitHydOrd` (per hour, as the C returns it). -/
def uhOrd (tPeak tBase : Nat) (t : Rat) : Rat :=
  if t ≥ tBase then 0
  else
    let qPeak : Rat := 2 / (tBase : Rat) * 3600
    let f : Rat := if t ≤ tPeak then t / tPeak
      else 1 - (t - tPeak) / ((tBase : Rat) - tPeak)
    rmax f 0 * qPeak

/-- `getRainInterval` for one triangle: the wet step, cut to the shorter limb. -/
def rainInterval (wetStep tPeak tBase : Nat) : Nat :=
  let ri := if tPeak > 0 then min wetStep tPeak else wetStep
  if tPeak > 0 ∧ tBase - tPeak > 0 then min ri (tBase - tPeak) else ri

/-- `getMaxPeriods`. -/
def maxPeriods (tBase ri : Nat) : Nat := tBase / ri + 1

structure UHState where
  pastRain : List Rat     -- the ring buffer, `maxPeriods` long
  period : Nat
  drySeconds : Nat
  hasPastRain : Bool
  iaUsed : Rat

def ringGet (l : List Rat) (i : Nat) : Rat := l.getD i 0

/-- `getUnitHydConvol`: `p` runs from 1 to `pMax - 1`; `i` walks backwards
    through the ring buffer. `fuel` counts the remaining periods. -/
def convolLoop (R : Rat) (tPeak tBase ri pMax : Nat) (buf : List Rat) : Nat → Nat → Nat → Rat
  | 0, _, _ => 0
  | fuel + 1, p, i =>
    if p < pMax then
      let v := ringGet buf i
      let term := if v > 0 then uhOrd tPeak tBase (((p : Rat) - 1/2) * ri) * R * v else 0
      let i' := if i = 0 then pMax - 1 else i - 1
      term + convolLoop R tPeak tBase ri pMax buf fuel (p + 1) i'
    else 0

def convol (R : Rat) (tPeak tBase ri : Nat) (u : UHState) : Rat :=
  let pMax := maxPeriods tBase ri
  let i := if u.period = 0 then pMax - 1 else u.period - 1
  convolLoop R tPeak tBase ri pMax u.pastRain pMax 1 i

/-- One gage interval of `getRainfall` for one unit hydrograph:
    IA, `updateDryPeriod`, then the ring-buffer write. -/
def rainStep (iaMax iaRecov : Rat) (tBase ri : Nat) (u : UHState) (rainDepth : Rat) : UHState :=
  let mP := maxPeriods tBase ri
  let a := applyIA iaMax iaRecov u.iaUsed ri rainDepth
  let excess := a.1
  let u1 : UHState :=
    if excess > 0 then
      let u0 := if u.drySeconds ≥ ri * mP then { u with pastRain := List.replicate mP 0, period := 0 } else u
      { u0 with drySeconds := 0, hasPastRain := true }
    else
      let d := u.drySeconds + ri
      { u with drySeconds := d, hasPastRain := decide (d < ri * mP) }
  let i := if u1.period ≥ mP then 0 else u1.period
  { u1 with pastRain := u1.pastRain.set i excess, period := i + 1, iaUsed := a.2 }

structure RdiiParams where
  R : Rat
  tPeak : Nat
  tBase : Nat
  iaMax : Rat
  iaRecov : Rat
  ri : Nat              -- the group's rain interval (`getRainInterval`)
  rdiiStep : Nat        -- `RdiiStep = WetStep`
  gi : Nat              -- the rain gage's recording interval
  rain : Nat → Rat      -- gage intensity for each gage interval
  areaOverUcf : Rat     -- node sewer area / UCF(RAINFALL)

structure RdiiState where
  u : UHState
  gageDate : Nat
  lastDate : Nat
  rdii : Rat
  rainTotal : Rat       -- TotalRainVol / area
  rdiiTotal : Rat       -- TotalRdiiVol

/-- `getRainfall`'s while loop: process every gage interval that starts before `t`. -/
def rainLoop (P : RdiiParams) (t : Nat) : Nat → RdiiState → RdiiState
  | 0, s => s
  | fuel + 1, s =>
    if s.gageDate < t then
      let depth := P.rain (s.gageDate / P.gi) * P.ri / 3600
      let s1 := { s with u := rainStep P.iaMax P.iaRecov P.tBase P.ri s.u depth,
                         rainTotal := s.rainTotal + depth, gageDate := s.gageDate + P.ri }
      rainLoop P t fuel s1
    else s

def ZERO_RDII : Rat := 1/10000

/-- One pass of the `createRdiiFile` loop at elapsed second `t`: returns the
    new state and node 0's RDII flow (cfs) for the step. -/
def rdiiStep (P : RdiiParams) (t : Nat) (s : RdiiState) : RdiiState × Rat :=
  let s1 := rainLoop P t (t / P.ri + 2) s
  let s2 := if t < s1.lastDate then s1
    else { s1 with lastDate := s1.gageDate,
                   rdii := if s1.u.hasPastRain then convol P.R P.tPeak P.tBase P.ri s1.u else 0 }
  let q0 := s2.rdii * P.areaOverUcf
  let q := if q0 < ZERO_RDII then 0 else q0
  ({ s2 with rdiiTotal := s2.rdiiTotal + q * P.rdiiStep }, q)

def initState (P : RdiiParams) (iaInit : Rat) : RdiiState :=
  let mP := maxPeriods P.tBase P.ri
  { u := { pastRain := List.replicate mP 0, period := mP + 1, drySeconds := mP * P.ri + 1,
           hasPastRain := false, iaUsed := iaInit },
    gageDate := 0, lastDate := 0, rdii := 0, rainTotal := 0, rdiiTotal := 0 }

/-- The whole `createRdiiFile` loop: `n` RDII steps at `0, rdiiStep, 2 rdiiStep, ...`;
    returns the final state and the flows, in order. -/
def rdiiRun (P : RdiiParams) (iaInit : Rat) (n : Nat) : RdiiState × List Rat :=
  (List.range n).foldl (fun (acc : RdiiState × List Rat) k =>
    let r := rdiiStep P (k * P.rdiiStep) acc.1
    (r.1, acc.2 ++ [r.2])) (initState P iaInit, [])

/-! ## The rain the RDII routine sees

`getRainfall` samples the gage at every `ri` seconds and books
`intensity * ri / 3600`. -/

/-- Total rain (intensity × seconds) booked over the first `n` samples. -/
def sampledRain (gi ri : Nat) (rain : Nat → Rat) : Nat → Rat
  | 0 => 0
  | n + 1 => sampledRain gi ri rain n + rain (n * ri / gi) * ri

/-- Total rain over the first `m` gage intervals. -/
def gageRain (gi : Nat) (rain : Nat → Rat) : Nat → Rat
  | 0 => 0
  | m + 1 => gageRain gi rain m + rain m * gi

theorem block_div (gi ri q k i : Nat) (hq : gi = q * ri) (hr : 0 < ri) (hi : i < q) :
    (k * q + i) * ri / gi = k := by
  have hqr : 0 < q * ri := Nat.mul_pos (by omega) hr
  rw [hq, Nat.add_mul, Nat.mul_assoc, Nat.add_comm, Nat.mul_comm k (q * ri),
    Nat.add_mul_div_left _ _ hqr, Nat.div_eq_of_lt (Nat.mul_lt_mul_of_pos_right hi hr), Nat.zero_add]

theorem sampled_step (gi ri q k i : Nat) (rain : Nat → Rat) (hq : gi = q * ri) (hr : 0 < ri) (hi : i < q) :
    sampledRain gi ri rain (k * q + (i + 1)) = sampledRain gi ri rain (k * q + i) + rain k * ri := by
  rw [← Nat.add_assoc, sampledRain, block_div gi ri q k i hq hr hi]

theorem sampled_block (gi ri q : Nat) (rain : Nat → Rat) (hq : gi = q * ri) (hr : 0 < ri) :
    ∀ k i, i ≤ q → sampledRain gi ri rain (k * q + i) = gageRain gi rain k + i * (rain k * ri) := by
  intro k
  induction k with
  | zero =>
    intro i hi
    induction i with
    | zero => simp [sampledRain, gageRain]; grind
    | succ i ih =>
      rw [sampled_step gi ri q 0 i rain hq hr hi, ih (by omega)]
      grind
  | succ k ihk =>
    intro i hi
    induction i with
    | zero =>
      have e : (k + 1) * q + 0 = k * q + q := by rw [Nat.add_zero, Nat.succ_mul]
      rw [e, ihk q (Nat.le_refl q), gageRain, hq]
      grind
    | succ i ih =>
      rw [sampled_step gi ri q (k + 1) i rain hq hr hi, ih (by omega)]
      grind

/-- **When the rain interval divides the gage interval, the RDII routine sees
    exactly the gage's rain**, over any whole number of gage intervals. -/
theorem sampledRain_exact (gi ri q : Nat) (rain : Nat → Rat) (hq : gi = q * ri) (hr : 0 < ri) (m : Nat) :
    sampledRain gi ri rain (m * q) = gageRain gi rain m := by
  have := sampled_block gi ri q rain hq hr m 0 (Nat.zero_le _)
  rw [Nat.add_zero] at this
  rw [this]; grind

/-- **Otherwise it can see half as much again.** Hourly gage, one hour of rain;
    an RTK triangle with `T = 0.75 h, K = 1` has 2700 s limbs, so `ri = 2700`
    under a one-hour wet step. The samples at 0 s and 2700 s both fall in the
    wet hour, and the routine books 5400 s of rain for a 3600 s storm. -/
theorem sampledRain_hourly_example :
    let rain : Nat → Rat := fun k => if k = 0 then 10 else 0
    rainInterval 3600 2700 5400 = 2700 ∧
    sampledRain 3600 2700 rain 2 = 3 / 2 * gageRain 3600 rain 1 ∧
    sampledRain 3600 2700 rain 4 = 3 / 2 * gageRain 3600 rain 3 := by
  decide +kernel

/-- The deck behind `sampledRain_hourly_example`, run through the whole RDII
    loop (`rdiiRun`) for six hourly RDII steps: R = 0.1, one hour of 10 mm/hr.
    The RDII produced (mm/hr x s) is 1.5 times R times the gage's rain, and so
    is the rain the routine booked, so their ratio, the report's RDII Ratio,
    still reads exactly R. -/
def hourlyDeck : RdiiParams :=
  { R := 1/10, tPeak := 2700, tBase := 5400, iaMax := 0, iaRecov := 0, ri := 2700,
    rdiiStep := 3600, gi := 3600, rain := fun k => if k = 0 then 10 else 0, areaOverUcf := 1 }

theorem rdii_hourly_example :
    (rdiiRun hourlyDeck 0 6).1.rdiiTotal = 3/2 * (1/10 * gageRain 3600 hourlyDeck.rain 1) ∧
    (rdiiRun hourlyDeck 0 6).1.rainTotal * 3600 = 3/2 * gageRain 3600 hourlyDeck.rain 1 := by
  decide +kernel

end SwmmDynwave
