# SwmmXsect — SWMM5 cross-section geometry checked in Lean 4

> This repository also holds **SwmmDynwave** ([below](#swmmdynwave--stage-1-of-a-lean-model-of-dynamic-wave-routing)): stage 1 of a Lean model of the dynamic wave solver.

## Start here (December 2026)

| What | Where |
|---|---|
| All 40 findings, newest first, with the offending C code, test decks and fixes | `docs/findings/SWMM5 Lean Findings.docx` (built from `findings.js`) |
| How to rerun every check | `docs/REPRODUCE.md` |
| 25 test-fix patches against EPA SWMM 5.2.4 (one more experimental) | `patches/` and `patches/README.md` |
| Stock 5.2.4 and the patched engine in the browser (WebAssembly), side by side | `wasm/swmm524-stock-vs-fixed.html` |
| The patches run on 3,052 corpus models under 200 KB, every regression traced | `engine/corpus/WIDER.md` |
| USEPA issue checks, branch by branch | `engine/upstream/README.md`, `engine/usepa/` |
| OpenSWMM 6 alpha.4: which faults it carries | `engine/swmm6/README.md` |

The newest findings: 37, a Type 1 pump on a junction with no full volume pumps water out of an
empty wet well (`engine/pump1`); 38, a conduit's starting volume is booked differently from the
way the dynamic wave solver books it, so the first step creates water (`engine/start`); 39, a
junction drained only by outlets freezes and loses its inflow (`engine/frozen`; Caleb Buahin's
NUM-09, found again here); 40, water a conduit books at its outfall end moves with the outfall
stage with no booked flow (`engine/wedge`, booking fix experimental).
Of the 40 findings, 39 are still in every branch of the USEPA repository (master, develop and
all development branches, checked 14 December 2026); only finding 35 (#144) is fixed, on five
unreleased branches (`engine/upstream/findings_by_branch.tsv`).
Nothing here has been posted to the USEPA repository.

**One sentence:** 78 machine-checked theorems about EPA SWMM 5.2.4's cross-section geometry (`xsect.c`, `xsect.dat`). Most confirm that area and depth behave monotonically. Three turn up real defects, and all three were reproduced in the compiled 5.2.4 engine.

- Engine source: USEPA/Stormwater-Management-Model, commit `07c371f` (Build 5.2.4)
- Prover: Lean 4.24.0, core library only (no Mathlib)
- Trust base: the Lean kernel. Every data theorem is closed by `decide +kernel`, and none uses `native_decide`. `#print axioms` shows only `propext`, `Classical.choice` and `Quot.sound` for every theorem checked.
- Build: `lake build` (about 15 s). The table file is regenerated from `xsect.dat` by `gen_tables.py`.

## What is proven

| File | Theorems | Content |
|---|---|---|
| `Tables.lean` | — | 41 tables from `xsect.dat` as exact rationals (each C decimal literal is copied exactly) |
| `Defs.lean` | — | `StrictInc`, `PeakAt`, a line-by-line transcription of `lookup()` (xsect.c 1474-1506), and the low-end slope test |
| `Data.lean` | 31 | All 15 area/depth tables that `lookup`/`invLookup`/`locate` invert are strictly increasing. Peak location of every section-factor table. The `sMax` constants compared with the table peaks. |
| `Lookup.lean` | 35 | A general lemma: the low-end quadratic in `lookup()` is monotone on a segment iff both end slopes are ≥ 0 (sufficiency proved for all rationals; necessity as `segQ_dips`). Certificates for 29 tables. The egg-shaped counterexample, evaluated on the transcribed `lookup`. |
| `Analytic.lean` | 12 | Rectangular, triangular, trapezoidal and rect-triangular areas are strictly increasing in depth, for **every** input `xsect_setParams` accepts. The rect-triangular `aFull` consistency finding. |

## Findings

### 1. Egg-shaped section factor is not monotone near empty (real defect, small)

`lookup()` adds a quadratic correction on the first two table segments:

```c
/* xsect.c 1499-1504 */
    if ( i < 2 )
    {
        y2 = y + (x - x0) * (x - x1) / (delta*delta) *
             (table[i]/2.0 - table[i+1] + table[i+2]/2.0) ;
        if ( y2 > 0.0 ) y = y2;
    }
```

With the first entries of `S_Egg`

```c
/* xsect.dat 104-105 */
double S_Egg[51] =
{0.0, 0.00295, 0.01331, ...
```

the left-end slope on segment 0 is d − c = −151/200000 < 0 (`lowEnd_S_Egg_fails`), so the quadratic starts out negative. Below A/Afull = 151/37050 ≈ 0.004076 the code falls back to the linear value. Above that point it switches to the quadratic, which starts at zero.

- `egg_getSofA_jump`: S/Sfull = 8909/14820000 ≈ 6.01e-4 at the jump point, and below 1e-9 just past it.
- `egg_getSofA_not_monotone`: S/Sfull(0.004) = 5.9e-4 > S/Sfull(0.005) = 4.28e-5.
- Section factor falls below its pre-jump value for A/Afull from about 0.00408 to 0.0103.
- **Engine check:** the compiled 5.2.4 `xsect_getSofA` gives 6.01147e-4 at A/Afull = 0.0040755735 and 1.9e-12 at 0.0040755736, matching Lean to every digit (`engine/probe.c`).
- Every other A, Y, S and R table passes the slope test.
- **Impact:** full-flow-relative flows of about 6e-4 at nearly empty egg sewers (kinematic wave and normal-flow limiting call `xsect_getSofA`). The values are tiny, but the function has a discontinuity, which is exactly the kind of thing that makes an iteration chatter.

### 2. Rect-triangular: triangle taller than the section is accepted with wrong geometry (real defect)

```c
/* xsect.c 392, 407 */
        if ( p[1] <= 0.0 || p[2] <= 0.0 ) return FALSE;
        ...
        xsect->aFull = xsect->wMax * (xsect->yFull - xsect->yBot / 2.0);
```

Nothing checks that the triangle height `yBot` is at most `yFull`.

- `rt_aFull_consistent`: if yBot ≤ yFull, the formula equals the code's own area at full depth.
- `rt_aFull_too_small`: if yFull < yBot, A(yFull) − aFull = sBot·(yBot − yFull)² > 0, so aFull is always too small.
- `rt_aFull_zero_at_twice`: the formula reaches 0 at yBot = 2·yFull, which is the only point where ERROR 119 starts to catch it.
- **Engine check:** with yFull = 1 ft, top width 2 ft and triangle height 1.5 ft, 5.2.4 runs with no warning. It reports Full Area 0.50 ft², while its own `getAofY(yFull)` is 0.667 ft² and `getWofY(yFull)` is 1.333 ft against wMax = 2.00 ft. Max/Full Flow comes out 1.54 for a 1 cfs inflow. At heights of 2.0 and 3.0 ft it stops with ERROR 119 (`engine/rt_*.inp`).
- **Fix:** reject `yBot > yFull`, or clamp it.

### 3. The comment on `invLookup()` is wrong for semi-elliptical, and three `sMax` constants differ from their tables

```c
/* xsect.c 1520-1522 */
//  Notes:   This function assumes that the geometry table has either strictly
//           increasing entries or that the maximum entry is always third
//           from the last (which is true for all section factor tables).
```

- True for circular, egg, horseshoe, gothic, baskethandle and semicircular (`*_peak`, index 48).
- Catenary has a flat top: entries 48 and 49 are both 1.05, so there is no strict peak (`S_Catenary_no_strict_peak`).
- Semi-elliptical peaks at index 49 (`S_SemiEllip_peak`, `S_SemiEllip_not_48`).

The code still works, because its actual test (`table[n-3] > table[n-1]`) holds for all eight tables (`S_tables_tail_test`). It doesn't misbehave because semi-elliptical's `sMax` is set below entry 48:

```c
/* xsect.c 300, 310, 340 */
        xsect->sMax  = 1.065 * xsect->sFull;   // EGGSHAPED: table peak 1.06517
        xsect->sMax  = 1.077 * xsect->sFull;   // HORSESHOE: table peak 1.07694
        xsect->sMax  = 1.045 * xsect->sFull;   // SEMIELLIPTICAL: table peak 1.05, entry 48 = 1.04543
```

The other four tabulated shapes match their peaks exactly (`sMax_equal`). Egg and semi-elliptical cap maximum flow slightly low (0.016% and 0.48%); horseshoe caps 0.006% above its table.

### 4. Linux Release build aborts on every run (found while building the engine)

```c
/* swmm5.c 1593 */
            realpath(fname, absPath);
```

`absPath` is `InpDir[MAXFNAME+1]`, 260 bytes, but `realpath()` needs a buffer of `PATH_MAX` (4096) on Linux. With glibc `_FORTIFY_SOURCE` (on by default in CMake Release builds here), `runswmm` aborts with "buffer overflow detected" before reading the model. The Debug build runs.

## What this does NOT show

- The proofs are over exact rationals. The C code runs in `double`, so rounding near table knots is not covered. The engine probe confirms that the findings survive floating point.
- For the tabulated shapes, Lean proves the facts `lookup()` depends on: increasing tables, and the slope test on the two quadratic segments. The global statement "`lookup` is monotone on [0,1]" for the passing tables, which would also need continuity at the knots, is not yet a Lean theorem. It is the next rung.
- Not covered: circular/force-main closed forms (they need trigonometry), parabolic and power-function shapes (non-integer powers), mod-basket, rect-round, irregular, custom and street sections. All of these need Mathlib's real analysis, which could not be downloaded in this sandbox.
- No claim is made about hydraulic radius or top width being monotone. They are not, for closed shapes, and are not meant to be.

## Reproduce

```bash
lake build                                  # all 78 theorems
lake env lean check_axioms.lean             # axioms used
python3 gen_tables.py                       # regenerate Tables.lean from xsect.dat
gcc -I<swmm>/src/solver -I<swmm>/src/solver/include engine/probe.c <swmm>/src/solver/*.c -fopenmp -lm -o probe && ./probe
```

# SwmmDynwave — stage 1 of a Lean model of dynamic wave routing

**One sentence:** 154 machine-checked theorems about SWMM 5.2.4 flow routing, subcatchment runoff, RDII, groundwater, water quality, LID, snow, regulators, culverts, control rules and street inlets show where loop order does and does not matter, that the key signs and depths never go negative and no infiltration method takes more water than is there, and turn up eighteen defects in this part of the engine (continuity errors under 1 ft³ printed as 0.000%, NaN Hargreaves evaporation above the Arctic Circle, negative evaporation from a monthly adjustment, submerged bottom orifices counting the tailwater twice, PID control running on the routing step when RULE_STEP is set, partly open V-notch weirs using the wrong submergence exponent, grate inlets capturing negative flow on steep streets, mitered culverts with ten times HDS-5's slope term, TIME control premises that never fire between rule evaluations, submerged orifices and weirs losing their submergence factor at the crown, the slot area, pump overdraw, a first step below `MINIMUM_STEP`, evaporation plus infiltration booked against the same ponded water, Green-Ampt's early Newton exit, RDII's rain resampling, groundwater's end-of-step booking, and a rooftop LID that never drains when its roughness is 0). The compiled 5.2.4 engine confirms each one.

- Engine source: USEPA/Stormwater-Management-Model, tag `v5.2.4` (commit `7952ca8`)
- Prover: Lean 4.24.0, core library only. No `sorry`, no `native_decide`. Axioms: `propext`, `Quot.sound`, and `Classical.choice` only where rationals come in (`check_axioms_dynwave.lean`).
- Scope: one routing step of `dynwave_execute` with all five of its loops and every node type; the variable time step; the kinematic wave and steady flow loop; subcatchment runoff (`getSubareaRunoff`, `updatePondedDepth`, Horton, Green-Ampt, curve number) and the order of the runoff loops; RDII (`createRdiiFile` end to end for one triangle); groundwater fluxes and their booking. Weirs, orifices, outlets, pump curves, the kinematic wave per-link solve, the runoff and groundwater ODE solvers, cross-section geometry, `exp`, `pow` and `log` are parameters. Stage 5 (water quality, LID, snow) is a first pass; see below.

## The two theorems

`dynwave_execute` is seven loops inside a `while`. For each loop, the table in `Trial.lean` records which array it writes and which it reads, read off the C source. Two shapes cover all of them.

| Shape | C | Lean | Order matters? |
|---|---|---|---|
| Each pass rewrites its own element from its own old value | the two `#pragma omp for` loops (dynwave.c 389-394, 611-622), `initNodeStates`, `initRoutingStep`, `findBypassedLinks` | `sweep` | Never (`sweep_perm`). No property of the numbers is used. |
| Each pass adds into its two end nodes | `updateNodeFlows` (dynwave.c 398-401, 528-589), serial in the engine | `scatter2` | Not if the additions commute (`scatter2_perm`) |

```c
/* dynwave.c 546-547, 575, 579: the only place where one loop pass writes to another's data */
        Node[n1].outflow += q;
        Node[n2].inflow  += q;
    ...
    Xnode[Link[i].node1].newSurfArea += Link[i].surfArea1 * barrels;
    Xnode[Link[i].node1].sumdqdh += Link[i].dqdh;
```

1. **Thread-count form** (`execute_parallel_indep`, `stage1_thread_independent`). Keep the engine's serial order in `updateNodeFlows`, run every other loop in any order: same state, same number of trials, same convergence flag. The proof never uses a property of the numbers, so it holds equally when the fields are IEEE doubles.
2. **Link-numbering form** (`execute_sched_indep`, `stage1_order_independent`). Reorder `updateNodeFlows` as well: still the same, provided the additions commute. `acc_commuting` proves they do over exact rationals. Floating-point addition is not associative, so this form does not carry over to doubles.

Both are proved for any number of links and nodes, any time step, any starting state and any `MaxTrials`, including steps that do not converge.

## Engine check

`sh engine/dynwave/run.sh <swmm>/src/solver` builds 5.2.4 with OpenMP and runs a looped 20-junction grid (surcharging and flooding, 4.4% of steps not converging), the same grid with larger pipes (free surface throughout) and an unbranched 14-junction chain. Every node depth and link flow at every routing step is compared as an exact hex float.

| Change to the model | Theorem says | Grid | Free-surface grid | Chain |
|---|---|---|---|---|
| `THREADS 1` to 8 | identical | bit-identical | bit-identical | bit-identical |
| Junction lines shuffled in the .inp | identical | bit-identical | bit-identical | bit-identical |
| Conduit lines shuffled in the .inp | identical only in exact arithmetic | 75% of values differ, up to 1.8e-10 relative | 63% differ, up to 7.0e-10 | bit-identical |

The same grid with `[LOSSES]` on 80% of its conduits behaves the same way: shuffling the conduit lines changes 74% of values, by at most 4.3e-11 relative.

- 116,640 values per grid run and 64,800 per chain run. The machine has 2 cores, so the 8 threads were oversubscribed.
- The chain result fits the theorem: with at most two conduits at a junction, each sum in `updateNodeFlows` has at most two terms from the links, and a two-term floating-point sum does not depend on order. This is an observation on one model, not a proof.
- The first difference on the grid is one unit in the last place of a node depth. The largest relative difference in these three-hour runs was 7.0e-10.

**What this means for a modeller:** renumbering or re-exporting the links of a model changes EPA SWMM results in about the tenth significant digit. That is harmless, but it means two .out files from "the same" model cannot be expected to match bit for bit unless the link order is the same.

## The stage 1 arithmetic, and its check

`Stage1.lean` transcribes `dwflow_findConduitFlow` (the momentum equation with local losses, dwflow.c 164-292, and `findLocalLosses`, 556-574), `updateNodeFlows` and both branches of `setNodeDepth` for a junction (free-surface and EXTRAN surcharged) over exact rationals. Parts that are not rational functions or belong to later stages are parameters (`Prims`): `pow(x, 1.33333)`, `exp(-15 f)`, cross-section area and hydraulic radius, the Froude number, `findSurfArea` and `checkNormalFlow`.

`engine/dynwave/instrument.py` adds print statements to copies of `dwflow.c` and `dynwave.c`. `check_engine.lean` then runs the Lean functions on the recorded inputs, reading each double as the exact rational it is.

| Lean function | Engine calls compared | Values | Largest relative difference | Flag mismatches |
|---|---|---|---|---|
| `momentum` | 11,113 | 44,452 | 5.3e-16 | 0 |
| `junctionDepth` | 13,863 | 34,000 | 1.9e-16 | 0 |

The four runs are the grid, the free-surface grid, the grid with variable step, and the grid with local losses (2,313 of its sampled conduit calls carry losses). The differences are the engine's own rounding. 7,589 of the `junctionDepth` calls were surcharged; for those Lean computes the whole update itself and takes only `exp(-15 f)` from the engine. The upstream-terminal factor 0.6 is the rational 3/5 in Lean, which differs from the double by 2e-17 relative.

## Signs: `dqdh`, the friction denominator and the surcharged node (`Bounds.lean`)

`dqdh` is how much a conduit's flow changes per foot of head at its ends. Each node adds up its conduits' values, and a surcharged node divides its flow imbalance by that sum:

```c
/* dwflow.c 239, 243 */
    denom = 1.0 + dq1 + dq5;
    Link[j].dqdh = 1.0 / denom  * GRAVITY * dt * aWtd / length * barrels;

/* dynwave.c 725-735 (surcharged node) */
        denom = Xnode[i].sumdqdh;
        if ( yLast < 1.25 * yCrown )
        {
            f = (yLast - yCrown) / yCrown;
            denom += (Xnode[i].oldSurfArea/dt -
                      Xnode[i].sumdqdh) * exp(-15.0 * f);
        }
        if ( denom == 0.0 ) dy = 0.0;
        else dy = corr * dQ / denom;
```

The C guards only `denom == 0.0`. A negative `denom` would send the head the wrong way. These theorems show it cannot happen in stage 1.

| Theorem | Says |
|---|---|
| `lossTerm_nonneg` | The local losses term `dq5` is never negative (the input reader rejects negative loss coefficients, link.c 290-291) |
| `froudeWeight_*`, `upWeight_mem` | The Froude weight `sigma` and upstream weight `rho` are in [0, 1] for every Froude number and flow state |
| `rWtd_pos` | `pow(rWtd, 1.33333)` is always taken of a positive number, so it never gives a NaN or a division by zero |
| `denom_ge_one` | `1 + dq1 + dq5` is at least 1 for every velocity and Froude number |
| `momentum_dqdh_bounds` | For every input, dry or wet, any damping, any normal-flow setting: `0 ≤ dqdh ≤ GRAVITY · dt · max(a1, aMid) / length · barrels`. Friction only shrinks the slope |
| `execute_signInv` | Through a whole routing step (any schedule, any `MaxTrials`, converged or not), every link `dqdh`, node `sumdqdh` and node `oldSurfArea` stays ≥ 0 |
| `surchargedDy_sign` | With `sumdqdh ≥ 0`, `oldSurfArea ≥ 0` and `0 ≤ exp(-15f) ≤ 1`, the denominator above is ≥ 0, so the depth change has the sign of the flow imbalance |
| `junctionDepth_surcharged_direction`, `trial_surcharged_direction` | In every trial, after every clamp in `setNodeDepth` (crown, zero, flooding), a surcharged junction with inflow ≥ outflow ends at or above `min(yLast, yMax)`, and one with outflow ≥ inflow does not rise |

The assumptions (`MomentumOk`, `NetOk`, `PrimsOk`) are physical: the time step and roughness are not negative, length is positive, areas are not negative, hydraulic radius is positive at depths of at least FUDGE, `findSurfArea` never returns a depth below FUDGE (dwflow.c 448-522), and `yFull ≥ FUDGE`. `exp(-15f)` is left as a parameter in [0, 1], which holds because a surcharged node has `f > 0`.

**Engine check:** `count_signs.py` adds counters to `dwflow.c` and `dynwave.c` that run on every call, not a sample.

| Run | Conduit calls | `dqdh < 0` | Smallest `denom` | `rWtd ≤ 0` | Surcharged updates | `denom < 0` | Moved against `dQ` |
|---|---|---|---|---|---|---|---|
| Grid | 150,330 | 0 | 1 | 0 | 73,306 | 0 | 0 |
| Grid, variable step | 150,955 | 0 | 1 | 0 | 73,810 | 0 | 0 |
| Free-surface grid | 138,291 | 0 | 1 | 0 | 0 | 0 | 0 |
| Chain | 65,068 | 0 | 1 | 0 | 55,996 | 0 | 0 |
| Grid with local losses | 149,511 | 0 | 1 | 0 | 72,943 | 0 | 0 |

The smallest denominator is exactly 1, at calls with zero velocity, which matches the bound.

What the sign theorems do not cover: evaporation and seepage (`dq6`, numerator only, so it cannot change the denominator's sign), the Preissmann slot, ponded nodes and storage nodes. The upstream-terminal factor `corr` is 0.6 or 1 and enters only as a non-negative number.

## Stage 3: the Preissmann slot (`SURCHARGE_METHOD SLOT`)

The model now carries a `slot` flag. With it, conduit depths are not capped at full depth (dwflow.c 125-129) and `setNodeDepth` has no surcharged branch (dynwave.c 677-691). Every earlier theorem holds under both methods, and `junctionDepth_slot` proves that under SLOT a junction never divides by `sumdqdh`: its surface area is always at least `MIN_SURFAREA`.

Engine check of a SLOT run of the grid: thread count and junction order are bit-identical; shuffling conduits changes values by at most 8.3e-10 relative; Lean `momentum` and `junctionDepth` match the engine to 6.3e-16 and 1.6e-16 relative over 2,631 and 3,051 sampled calls. The sign counters over all 139,487 conduit calls found no negative `dqdh`.

### Finding 5: the slot's area falls while the head rises

```c
/* dwflow.c 575-590, 618-619 */
double getSlotWidth(TXsect* xsect, double y)
{
    double yNorm = y / xsect->yFull;
    if (SurchargeMethod != SLOT || xsect_isOpen(xsect->type) ||
    yNorm < CrownCutoff) return 0.0;
    if (yNorm > 1.78) return 0.01 * xsect->wMax;
    return xsect->wMax * 0.5423 * exp(-pow(yNorm, 2.4));
}
    if ( y >= xsect->yFull ) return xsect->aFull + (y - xsect->yFull) * wSlot;
```

The area above the crown is the slot's width at the current depth times the height above the crown, not the integral of the width. The Sjoberg width falls fast, so this product falls with depth from 1.29 to 1.78 full depths. `slotArea_falls` proves that for any closed conduit the area at 1.7 full depths is below the area at 1.3 full depths. It assumes only `exp(-1.3^2.4) ≥ 0.15` and `exp(-1.7^2.4) ≤ 0.03`, which `slot_area.py` checks to 15 digits (0.15305 and 0.02806).

| y / yFull | Slot area above crown, fraction of `wMax · yFull` | Circular pipe, % of `aFull` |
|---|---|---|
| 1.29 | 0.0249 (peak) | 3.2 |
| 1.50 | 0.0192 | 2.4 |
| 1.78 | 0.0078 | 1.0 |
| 3.49 | 0.0249 (back to the peak) | 3.2 |

This area is `aMid` and `aWtd` in the momentum equation and `Link[j].newVolume = Conduit[k].a1 * length * barrels` (dwflow.c 177), so stored conduit volume falls by about 2% of a full pipe as surcharge rises from 0.3 to 0.8 pipe depths. In the SLOT grid run, 1,804 of the sampled full-conduit calls were at 1.29 full depths or more. How much this moves results is not measured here.

## Stage 4: the non-conduit loop and pumps (`Stage4.lean`)

After the conduits, `findLinkFlows` runs a third loop, serially, that computes each non-conduit link's flow and adds it into its end nodes before the next link:

```c
/* dynwave.c 403-411 */
    for ( i = 0; i < Nobjects[LINK]; i++)
    {
        if ( !isTrueConduit(i) )
        {
            if ( !Link[i].bypassed ) findNonConduitFlow(i, dt);
            updateNodeFlows(i);
        }
    }
```

`computeScatter_perm` proves this loop is order independent (in exact arithmetic) whenever each link's flow is blind to the running `inflow` and `outflow` sums, as weirs, orifices and outlets are: they read node depths. Pumps of type 2, 3 and 4 on a non-storage node are not blind:

```c
/* dynwave.c 487-493 (getModPumpFlow) */
      case TYPE2_PUMP:
      case TYPE4_PUMP:
      case TYPE3_PUMP:
         newNetInflow = Node[j].inflow - Node[j].outflow - q;
         netFlowVolume = 0.5 * (Node[j].oldNetInflow + newNetInflow ) * dt;
         y = Node[j].oldDepth + netFlowVolume / Xnode[j].newSurfArea;
         if ( y <= 0.0 ) return Node[j].inflow;
```

### Finding 6: pump order matters, and two pumps can take twice the inflow

`Node[j].outflow` already holds every earlier pump's flow from the same wet well, and when the well would run dry each pump returns the node's whole `inflow`.

- `pump_order_matters` (exact arithmetic, checked by `decide`): an empty wet well gets 0.10 m3/s; pump A wants 0.08, pump B 0.05. A first gives (0.08, 0.10); B first gives (0.10, 0.05).
- `pumps_overdraw`: in both orders the two pumps take more than the 0.10 coming in, 0.18 or 0.15.

Engine check (`pumps.py`, SI units, one wet-well junction fed by a pipe, two pumps to two outfalls, 4 hours):

| Model | Flow routing continuity error | External inflow → outflow (ha·m) |
|---|---|---|
| One pump, flat type 4 curve | −0.013% | 0.080 → 0.074 |
| Two pumps, flat type 4 curves | **−99.95%** | 0.080 → 0.160 |
| Two pumps, flat type 4, startup/shutoff depths set | −1.60% | 0.080 → 0.081 |
| One pump, type 3 head curve | −0.037% | 0.080 → 0.074 |
| Two pumps, type 3 head curves | **−99.95%** | 0.080 → 0.160 |
| Two pumps, type 3, startup/shutoff depths set | −1.06% | 0.080 → 0.080 |

With both pumps able to run at an empty wet well, each pump settles at the full inflow every step and the model pumps out twice what comes in. Startup and shutoff depths keep the pumps off most of that time, but the error is still 80 times the one-pump value. Swapping the two `[PUMPS]` lines (wet well starting 1 m deep) changes the pump flows in 117 of 2,881 steps by up to 3.7e-3 relative, far beyond rounding; 1 and 8 threads stay bit-identical because this loop is serial. A storage-unit wet well goes through `node_getMaxOutflow` instead, which also limits each pump separately; its two-pump run gave −55.7% (a one-off run, not yet in `run.sh`). I found no report of this in one web search, which is not a thorough check.

## The whole trial (`Routing.lean`, `Nodes.lean`)

`fullTrial` adds the last two loops of a trial: the serial non-conduit loop, and `link_setOutfallDepth`, which overwrites each outfall's depth from its link (dynwave.c 605). The outfall loop would let the last link win, but SWMM rejects an outfall with more than one link (ERROR 141), and with that `overwrite_perm` proves its order does not matter.

| Theorem | Says |
|---|---|
| `fullTrial_parallel_indep` | With the engine's two serial loops kept in order, every other loop may run in any order. No property of the numbers is used, so it holds for doubles. |
| `fullTrial_sched_indep` | In exact arithmetic, if no non-conduit link reads the running node sums (no pumps on a shared wet well), every loop may run in any order. |

`Nodes.lean` transcribes all of `setNodeDepth` and `getFloodedDepth` (storage units, closed storage, ponding, both surcharge methods) and `outfall_setOutletDepth` (free, normal, and staged outfalls with the stage given). `setNodeDepth_nonneg` and `setNodeDepth_overflow_nonneg` prove that no node depth or overflow is ever negative, for every node type; `outfallDepth_nonneg` does the same for outfalls.

Engine check on four variants of the grid (storage units, one closed with a 1.5 m surcharge depth, ponded junctions, free, normal and fixed outfalls, both surcharge methods):

| Lean function | Calls | Values | Largest relative difference | Flag mismatches |
|---|---|---|---|---|
| `setNodeDepth` | 31,233 (3,460 storage, 4,624 ponding, 15,295 surcharged, 2,086 overflowing) | 124,932 | 2.4e-13 | 0 |
| `outfallDepth` | 2,899 | 2,899 | 0 (exact) | — |

The largest differences come from ponded overflow, `(v - max(oldVolume, fullVolume)) / dt`, where the engine subtracts two nearly equal volumes. `exp(-15 f)` and `node_getVolume` are taken from the engine. A Lean proof that `setNodeDepth` agrees with the earlier `junctionDepth` on junctions is not done; both match the engine.

## Stage 2: the variable time step and kinematic wave order (`TimeStep.lean`, `KinWave.lean`)

**Variable step.** `getVariableStep` takes the smallest Courant step over conduits and the smallest depth-change step over nodes, then raises it to `MinRouteStep`; `dynwave_getRoutingStep` rounds it down to a whole millisecond. Each element's candidate step is a parameter.

| Theorem | Says |
|---|---|
| `variableStep_perm` | The step does not depend on the order links and nodes are examined (it is a minimum, exact even in floating point). |
| `variableStep_bounds` | `MinRouteStep ≤ step ≤ ROUTING_STEP`, given `MinRouteStep ≤ ROUTING_STEP` (dynwave.c 184 enforces it). |
| `routingStep_bounds` | Rounding to a millisecond lowers the step by less than 1 ms. |
| `routingStep_below_min` | …which can take it below `MinRouteStep`. |

### Finding 7: the first variable step can be below `MINIMUM_STEP`

```c
/* dynwave.c 213-226 */
    if ( VariableStep == 0.0 )
    {
        VariableStep = MinRouteStep;
    }
    else VariableStep = getVariableStep(fixedStep);
    VariableStep = floor(1000.0 * VariableStep) / 1000.0;
```

When `MINIMUM_STEP` is not a whole number of milliseconds, the rounding takes the step below it. With `MINIMUM_STEP 0.0015` the engine's first step is 0.001 s (`dump.c` timestamps), and the report's Minimum Time Step line says 0.03 s, so the 0.001 s step does not appear there. Small: it needs an unusual `MINIMUM_STEP`, and costs at most 1 ms.

**Kinematic wave and steady flow.** `flowrout_execute` visits links in a topological order and each link reads its upstream node's accumulated `inflow`. `kwRun_swapEq` proves that two link orders that differ by swapping neighbouring links that don't feed each other give the same flows and node sums in exact arithmetic, which covers any two topological orders. Engine check (`kwtree.py`, a branching tree in SI units, conduit lines shuffled two ways): bit-identical under both KINWAVE and STEADY.

## Stage 3: subcatchment runoff (`Runoff.lean`)

`subareaStep` transcribes `getSubareaRunoff` with `updatePondedDepth` and `findSubareaRunoff` (the ODE solver and `pow(x, 5/3)` are parameters); `hortonRate` is `horton_getInfil` when water is available; `curveNumber` is all of `curvenum_getInfil`.

| Theorem | Says |
|---|---|
| `pondedDepth_time_pos` | The time over which runoff occurs is always positive, so `xDepth / tRunoff` (Manning's n = 0) never divides by zero. |
| `subareaStep_nonneg` | Ponded depth and runoff are never negative, whatever the ODE solver returns. |
| `hortonRate_bounds` | Horton infiltration is between 0 and the water available, whatever the exponentials evaluate to. |
| `curveNumber_bounds` | Curve number infiltration is between 0 and the water available, and `S` stays in [0, `Smax`]. |
| `runoffExecute_perm` | The order of the `[SUBCATCHMENTS]` lines does not change runoff (exact arithmetic): runon uses last step's runoff. |

Engine checks (`engine/runoff/run.sh`, eight subcatchments in SI units, upper row draining onto the lower row, 3 days with 5 mm/day evaporation): shuffling the subcatchment lines is bit-identical under Horton, Green-Ampt and curve number; the Lean `curveNumber` matches all 4,040 engine calls, rate and six state values, to 1.2e-12 relative.

### Finding 8: evaporation and infiltration can both be charged for the same ponded water

```c
/* subcatch.c 938-962 (getSubareaRunoff) */
    surfMoisture = subarea->depth / tStep;
    surfEvap = MIN(surfMoisture, evap);
    if ( i == PERV ) infil = getSubareaInfil(j, subarea, precip, tStep);
    ...
    Vevap += surfEvap * area * tStep;
    ...
    Vinfil += infil * area * tStep;
    ...
    if ( surfEvap + infil >= surfMoisture )
    {
        subarea->depth = 0.0;
    }
/* infil.c 419 (horton_getInfil) */
    fa = irate + depth / tstep;
```

Evaporation is taken from the ponded depth, and the infiltration routine also counts the whole ponded depth as available. When a pervious area's last ponded water drains, both are booked in full, the depth is set to zero, and the extra goes into the loss totals. `losses_double_count`: 0.003 ft of ponded water with 1e-5 ft/s evaporation books 0.006 ft³ of losses per ft². `losses_overcount_bound`: the extra is never more than that step's evaporation.

| Infiltration | Steps affected | Extra loss booked | Runoff continuity error | With the extra taken back off evaporation |
|---|---|---|---|---|
| Horton | 16 | 3.42 m³ | −0.153% | −0.130% |
| Green-Ampt | 17 | 3.46 m³ | −0.150% | −0.127% |
| Curve number | 0 | 0 | −0.125% | −0.125% |

Small, but it is about 15% of the runoff continuity error in these runs and always has the same sign. Curve number is not affected here because its no-rain branch reuses the previous rate rather than the ponded depth.

## Green-Ampt in full, RDII and groundwater (`GreenAmpt.lean`, `Rdii.lean`, `GWater.lean`)

**Green-Ampt.** `gaInfil` transcribes `grnampt_getInfil` with both branches and `grnampt_getF2` with its Newton loop; `log` is a parameter. `gaInfil_bounds`: in every branch the rate is between 0 and the water available (`irate + depth/tstep`), for any `log`. Against the engine (`engine/greenampt`, `log` from the same C library through `Float.log`): 3,304 calls from the runoff test models, 57,600 from four clay subcatchments and 51,840 (every 10th) from a clay-lined pond's seepage, all to within 3e-11 relative.

### Finding 9: Green-Ampt drops the suction term when a step's increment is under 0.00001 ft

The Newton loop starts at `f2 = f1`, where its first correction is exactly the explicit Green-Ampt step `ks(1 + c1/f1)ts`: the two `log` terms cancel whatever `log` returns (`getF2_tolerance_exit`). The loop tests that correction before applying it:

```c
/* infil.c 846-856 (grnampt_getF2) */
    c2 = c1 * log(f1 + c1) - ks * ts;
    for ( i = 1; i <= 20; i++ )
    {
        df2 = (f2 - f1 - c1 * log(f2 + c1) + c2) / (1.0 - c1 / (f2 + c1) );
        if ( fabs(df2) < 0.00001 )
        {
            return MAX(f2, f2min);
        }
        f2 -= df2;
    }
    return f2min;
```

So when a whole step's infiltration is under 0.00001 ft (0.003 mm), `getF2` returns `f1 + ks*ts`, saturated conductivity alone. It takes Ksat × step under 0.003 mm with the step at 10 s or more (shorter steps use the direct form once F > c1/100). Storage seepage runs at the routing step:

| Clay-lined pond, 2 m, 30 days, Ksat 0.5 mm/hr | Seepage (10⁶ L): stock | step taken before the test | 1e-13 reference |
|---|---|---|---|
| Routing step 5 s | 1.624 | 1.624 | 1.624 |
| 9 s | 1.626 | 1.625 | 1.625 |
| **10 s** | **1.237** | 1.626 | 1.626 |
| **12 s** | **1.393** | 1.627 | 1.627 |
| 15 s | 1.628 | 1.628 | 1.628 |
| 30 s | 1.635 | 1.635 | 1.635 |

At 10 s the stock engine seeps 24% less than the reference while the flow routing continuity error reads 0.002%. Moving `f2 -= df2` above the test fixes it. Four clay subcatchments at a 30 s wet step changed by under 0.01%.

**RDII.** `rdiiRun` transcribes the whole `createRdiiFile` loop for one triangle: `getRainfall`, `applyIA`, `updateDryPeriod`, the ring buffer, `getUnitHydConvol`, the `lastDate` hold and the `ZERO_RDII` cutoff. On nine decks (`engine/rdii`) it matches node 0's RDII flow at every RDII step to the engine's REAL4 rounding and both totals behind the RDII Ratio to 5e-16. `applyIA_split`: IA passes on exactly the rain it does not absorb.

### Finding 10: RDII resamples rain on a grid set by the shortest RTK limb, and the ratio hides it

```c
/* rdii.c 982-996 (getRainInterval) */
    ri = WetStep;
    ...
                tLimb = UnitHyd[i].tPeak[m][k];
                ri = MIN(ri, tLimb);
                tLimb = UnitHyd[i].tBase[m][k] - tLimb;
                if ( tLimb > 0 ) ri = MIN(ri, tLimb);
/* rdii.c 1200 (getRainfall) */
            rainDepth = Gage[g].rainfall * (double)rainInterval / 3600.0;
```

The RDII routine samples the gage every `ri` seconds and books intensity × `ri`. `sampledRain_exact`: when `ri` divides the gage interval it sees exactly the gage's rain. When it does not, it does not: `rdii_hourly_example` (kernel evaluation of `rdiiRun`) books 1.5 times the rain of a one-hour storm on an hourly gage with T = 0.75 h, K = 1, and makes 1.5 times R × rain. The convolution is also evaluated once per WET_STEP and held, which matters when `ri` does not divide WET_STEP. The report's RDII Ratio divides by the resampled rain, so the resampling cancels out of it.

| One triangle, R = 0.1, 10 mm/hr | RDII / (R × gage rain) | Report RDII ratio |
|---|---|---|
| T 1 h, K 2; 5-min gage and step (control) | 1.000 | 0.100 |
| T 0.75 h, K 1; hourly gage and step; 1-h storm | **1.500** | 0.100 |
| T 0.75 h, K 1; hourly; 6-h storm | 1.000 | 0.100 |
| T 0.2 h, K 1.5; 15-min gage and step; 15-min storm | **1.467** | 0.092 |
| T 0.05 h, K 1; 5-min; 10-min storm | 1.250 | 0.104 |
| T 0.1 h, K 1; 5-min; 1-h storm (peak off the grid) | 0.972 | 0.097 |

Long storms average out. The last row is the midpoint-sum result from the earlier RTK work, S = 1 + d²/(tPeak·t2) − e²/(tBase·t2), reproduced by the whole-loop model.

**The Quiet Failure question.** The Quiet Failure bench saw its continuity error improve when RDII was halved (−0.052% to −0.027%). On a six-junction trunk sewer with DWF and three-triangle RTK at three nodes (`cont_model.py`): RDII produced 98,496.0374 m³ and routing received 98,496.0373 m³; the same flows given as `[INFLOWS]` time series give the same −0.0095%. RDII carries no continuity error of its own. Halving R moved the error to −0.0114% here and removing RDII to −0.0184%: the routing residual stays between 14.7 and 16.9 m³ while the inflow it is divided by changes. The percentage moves for reasons unrelated to RDII being right, in either direction. The RDII errors that do exist (findings 10 and the midpoint sum) happen before routing, so the routing continuity error cannot see them.

**Groundwater.** `GWater.lean` transcribes `getFluxes`, `getUpperPerc`, `getGWFlow`, `getEvapRates` and the booking in `updateMassBal`, with `exp`, `pow` and the ODE solver as parameters.

### Finding 11: groundwater books end-of-step fluxes, not what the ODE solver moved

```c
/* gwater.c 566, 584 */
    odesolve_integrate(x, 2, 0, tStep, GWTOL, tStep, getDxDt);
    ...
    getFluxes(GW->theta, GW->lowerDepth);
/* gwater.c 620-624 (updateMassBal) */
    vInfil     = Infil * ft2sec;
    vUpperEvap = UpperEvap * ft2sec;
    vLowerEvap = LowerEvap * ft2sec;
    vLowerPerc = LowerLoss * ft2sec;
    vGwater    = 0.5 * (GW->oldFlow + GW->newFlow) * ft2sec;
```

`gwStep_booked_end_state`: the booked volume depends only on the end state and the previous flow. `gwStep_residual`: so of two steps ending alike from different stored water, at least one books a volume different from its change in storage. In the engine (`engine/gwater`, 20 ha aquifer, 20 days) no state was ever clamped, and the residual falls in proportion to the step:

| Lateral flow a1 (b1 1.5) | Runoff step | Groundwater continuity error |
|---|---|---|
| 0.001 | 1 h | 0.013% |
| 0.05 | 1 h | 0.642% |
| 1 | 1 h | 6.463% |
| 1 | 15 min | 2.732% |
| 1 | 5 min | 1.037% |
| 1 | 1 min | 0.218% |

Unlike findings 9 and 10, this one shows in the report.

## Stage 5: water quality, LID and snow, first pass (`Quality.lean`, `LidSnow.lean`)

**Water quality.** `mixedQual` (`getMixedQual`), `reactedQual` (`getReactedQual`) and the washoff cap in `landuse_getWashoffLoad`. `mixedQual_average`: mixing is a weighted average of the old and inflow concentrations, so its `MIN`/`MAX` clamps never act, and the result times `v1 + qIn*tStep` is exactly the old mass plus the inflow mass. `reactedQual_books`: decay books exactly the mass it removes. `washoffCap_conserves`: with a buildup function, washoff never exceeds buildup, and washoff plus what remains equals what was there. The Lean matches the first 200,000 engine calls exactly, to within rounding (`engine/quality`). A pond with evaporation, seepage, TSS and a decaying BOD closes quality continuity to 0.002%.

**Snow.** `reduceCold` (`reduceColdContent`) and `routeMelt` (`routeSnowmelt`). `reduceCold_balance`: the melt spent warming the pack equals the cold content removed. `routeMelt_conserves`: snow plus free water plus rain caught equals what is left plus what is released, with nothing negative. The Lean matches 898,516 engine calls over four runs with and without plowing (`engine/snow`), and runoff continuity is −0.005% or better in all four.

**LID.** All eight types (BC, RG, GR, IT, PP, RB, RD, VS) close their own balance to 0.00–0.02% over 10 days (`engine/lid`), and the runoff continuity error is the same with or without them. In Lean: `roofFlux` (`roofFluxRates`) with `overflowRate` (`getSurfaceOverflowRate`).

### Finding 12: rooftop disconnection with roughness 0 never drains or overflows

```c
/* lidproc.c 481-485 (roofFluxRates) */
    if ( theLidProc->surface.alpha > 0.0 )
      SurfaceOutflow = getSurfaceOutflowRate(surfaceDepth);
    else getSurfaceOverflowRate(&surfaceDepth);
    StorageDrain = MIN(theLidProc->drain.coeff/UCF(RAINFALL), SurfaceOutflow);
    SurfaceOutflow -= StorageDrain;
/* lid.c 1084 */
        case ROOF_DISCON: LidProcs[j].surface.canOverflow = FALSE; break;
```

Roughness 0 makes `alpha` 0 (lid.c 1053). The overflow rate is computed and discarded, `SurfaceOutflow` stays at the 0 it starts each step with, and the drain takes `MIN(capacity, 0)`. Because `canOverflow` is FALSE for roofs, nothing adds the overflow later (unless the LID width is 0). `roofFlux_no_roughness`: the roof's storage then rises at inflow less evaporation, at any depth.

| Roof, 50 mm surface, 10 days, 1,649 mm in | Surface outflow | Drain | Final storage | LID continuity |
|---|---|---|---|---|
| Roughness 0.1 | 1,553.8 mm | 16.4 mm | 40.2 mm | 0.00% |
| Roughness 0.01 | 1,556.0 mm | 14.6 mm | 39.9 mm | 0.00% |
| **Roughness 0, stock** | **0.0 mm** | **0.0 mm** | **1,610.5 mm** | 0.00% |
| Roughness 0, fixed | 1,556.3 mm | 14.3 mm | 39.9 mm | 0.00% |

The fix assigns the discarded value: `else SurfaceOutflow = getSurfaceOverflowRate(&surfaceDepth);`. Decks with roughness above 0, including the eight-LID deck, are byte-identical with and without it.

## Stage 6a: orifices, weirs and force mains (`Regulators.lean`)

`sideOrifice` transcribes `orifice_getInflow` and `orifice_getFlow` for a side orifice, and `transWeir` transcribes `weir_getInflow` for a transverse weir that can surcharge. `sqrt`, `pow` and the weir equation are parameters. `fricFactor_joins`: the Darcy-Weisbach friction factor (`forcemain_getFricFactor`) is continuous at Re = 2000 and Re = 4000.

### Finding 13: orifices and surcharging weirs drop the submergence factor at the crown

```c
/* link.c 1928-1932 (orifice_getInflow) */
    if ( f < 1.0 && h2 > hcrest )
    {
        ratio = (h2 - hcrest) / (h1 - hcrest);
        q *= pow( (1.0 - pow(ratio, 1.5)), 0.385);
    }
/* link.c 2157-2161 (weir_validate) */
    head = Link[j].xsect.yFull;
    weir_getFlow(j, k, head, 1.0, FALSE, &q1, &q2);
    q = q1 + q2;
    head = head / 2.0;
    Weir[k].cSurcharge = q / sqrt(head);
```

Below the crown the flow is the weir equation times Villemonte's factor V. At the crown it is an orifice equation built to match the *unsubmerged* weir. With the tailwater between the crest and mid-opening, `sideOrifice_crown_jump` gives exactly `cWeir` at the crown, while `sideOrifice_below_crown` gives `cWeir × f^1.5 × V` just below it. `transWeir_crown` shows the same for the surcharging weir. So the flow jumps by 1/V.

| Level rising through the crown, 1 s steps | Crown crossings | Time within 2 mm of crown | Flow there (m³/s) |
|---|---|---|---|
| Side orifice, tailwater 0.16 m above crest | **635** | **37.5 min** | 0.454–0.518 |
| Side orifice, tailwater below crest | 1 | 4.4 min | 0.511–0.518 |
| Surcharging weir, tailwater 0.16 m above crest | **555** | **32.8 min** | 0.412–0.468 |
| Surcharging weir, tailwater below crest | 1 | 4.0 min | 0.462–0.468 |

The upstream level sticks at the crown while the flow flips between the two formulas. Continuity is unaffected; the hydrograph is not.

## Stage 6b: culverts and control rules (`Culvert.lean`, `Controls.lean`)

### Finding 14: mitered culverts use ten times HDS-5's slope correction

```c
/* culvert.c 207-210 (culvert_getInflow) */
    case 5:
    case 37:
    case 46: culvert.scf = -7.0 * Conduit[k].slope; break;
    default: culvert.scf = 0.5 * Conduit[k].slope;
```

FHWA HDS-5 uses −0.5S, and +0.7S for mitered inlets; in SWMM's convention that is `scf = -0.7 S`. `culvertScf_mitered`: the code's term is ten times that. `submerged_mitered_shift`: a mitered culvert then needs 6.3 × S × D more headwater for the same submerged flow, for any `sqrt`.

| Code 5, 0.9 m, 30 m | Headwater at 1.5 m³/s, stock | with −0.7S | difference | 6.3 S D |
|---|---|---|---|---|
| Slope 0.5% | 1.551 m | 1.523 m | 0.028 m | 0.028 m |
| Slope 2% | 1.646 m | 1.532 m | 0.113 m | 0.113 m |
| Slope 5% | 1.835 m | 1.551 m | 0.284 m | 0.284 m |

Build 5.1.013 corrected the C coefficient for these inlets; the slope term was left.

### Finding 15: a `TIME =` premise between rule evaluations never fires

```c
/* routing.c 279-283 */
    if (RuleStep == 0 || fabs(NewRoutingTime - NewRuleTime) < 1.0)
    {  
        controls_evaluate(currentDate, currentDate - StartDateTime,
            routingStep / SECperDAY);
    }
/* controls.c 1273 (evaluatePremise) */
        return compareTimes(lhsValue, p->relation, rhsValue, tStep/2.0);
```

Rules run every RULE_STEP, but a `SIMULATION TIME` or `CLOCK TIME` premise is matched within half a *routing* step. `rule_time_missed`: with a 5-minute rule step and 5 s routing, `SIMULATION TIME = 0.1` (360 s) is false at every evaluation.

| Rule step, premise (5 s routing) | Actions taken | Warnings |
|---|---|---|
| every step, TIME = 0.1 h | 1, at 00:06:00 | 0 |
| 5 min, TIME = 0.1 h | **0** | 0 |
| 5 min, TIME = 0.25 h | 1, at 00:15:00 | 0 |
| 1 min, TIME = 0.1 h | 1, at 00:06:00 | 0 |
| 1 min, TIME = 0.11 h | **0** | 0 |

The PID controller gets the same routing step; see finding 17.

## Stage 6c: street inlets and the bio-retention cell (`Inlets.lean`, `LidSnow.lean`)

### Finding 16: a grate inlet can capture negative flow on steep streets

```c
/* inlet.c 1462-1468 (getGrateInletCapture) */
    if (V > Vo) Rf = 1.0 - 0.09 * (V - Vo);                //HEC-22 Eq(4-18)
    if (Eo < 1.0)
    {
        Rs = 1.0 / (1.0 + (0.15 * pow(V, 1.8) /
            Sx / pow(Lg, 2.3)));                          //HEC-22 Eq(4-19)
    }
    return Q * (Rf * Eo + Rs * (1.0 - Eo));                //HEC-22 Eq(4-21)
```

`Rf` has no floor, so once the gutter velocity exceeds the splash-over velocity by about 11 ft/s (3.4 m/s) the grate's capture can be negative. `getCurbInletCapture` clamps its efficiency to [0, 1]; `curbCapture_bounds` proves its capture stays between 0 and the approach flow. `grateCapture_nonneg` shows the grate is safe while `0.09 (V − Vo) ≤ 1`, and `grateCapture_negative` gives −0.8 of the approach flow at `V − Vo = 20` with all flow frontal.

| On-grade grate, flow to 1.5 m³/s, 1 s steps | Negative-capture steps | Captured volume | Flow continuity |
|---|---|---|---|
| 2% street, P-BAR-50 | 0 | 1,766 m³ | −0.18% |
| 20% street, P-BAR-50 | 0 | 1,823 m³ | −0.21% |
| **20% street, generic grate, splash velocity 0.3 m/s** | **1,865** | **140 m³** | **−0.85%** |
| same, `Rf` floored at 0 | 0 | 207 m³ | −0.17% |

**Bio-retention cell.** `biocellFull_balance`: in the branch of `biocellFluxRates` where the soil is saturated and the storage layer is full, soil percolation equals exfiltration plus drain flow, and surface infiltration is held to that rate.

## Stage 6d: PID timing and V-notch weirs

### Finding 17: PID control runs on the routing step when rules run every RULE_STEP

```c
/* controls.c 1146-1150 (getPIDSetting) */
    p = (e0 - a->e1);
    if ( a->ki == 0.0 ) i = 0.0;
    else i = e0 * dt / a->ki;
    d = a->kd * (e0 - 2.0*a->e1 + a->e2) / dt;
    update = a->kp * (p + i + d);
```

`dt` is the routing step passed at routing.c 281 (finding 15), not the time since the last rule evaluation. `pid_dt_scaling`: with rule step `n·h`, the integral term is `n` times too small and the derivative term `n` times too large.

| PID kp −0.5, ki 10 min, setpoint 2 m, 5 s routing | Depth at 3 h / 12 h, stock | with the rule-step time passed |
|---|---|---|
| RULE_STEP 0 | 2.095 / 2.024 m | identical |
| RULE_STEP 1 min | 1.480 / 2.000 m | 2.061 / 1.997 m |
| RULE_STEP 5 min | **0.839 / 1.533 m** | 2.031 / 1.999 m |
| RULE_STEP 15 min | **0.575 / 1.131 m** | 2.077 / 1.999 m |

### Finding 18: a partly open V-notch uses the triangle's submergence exponent for its rectangular centre

```c
/* link.c 2360-2361 (weir_getFlow) */
    if ( wType == VNOTCH_WEIR &&
         Link[j].setting < 1.0 ) wType = TRAPEZOIDAL_WEIR;
/* link.c 2309 (weir_getInflow) */
        q1 *= pow( (1.0 - pow(ratio, weirPower[Weir[k].type])), 0.385);
```

`vnotch_exponents`: the two exponents for `q1` agree only when the weir is fully open. Submerged at 10.9 m upstream: setting 0.75 passes 9.8% too much, setting 0.6 passes 11.8% too much; fully open is unchanged.

## Stage 6e: the rest of stage 6 (`Hydraulics2.lean`)

### Finding 19: a submerged bottom orifice counts the tailwater twice

```c
/* link.c 1859-1867 (orifice_getInflow, bottom orifice) */
        hcrest = Node[n1].invertElev + Link[j].offset1;
        if (h1 < hcrest) head = 0.0;
        else if (h2 > hcrest) head = h1 - h2;
        else head = h1 - hcrest;
        f = head / Orifice[k].hCrit;
/* link.c 1928-1932 */
    if ( f < 1.0 && h2 > hcrest )
    {
        ratio = (h2 - hcrest) / (h1 - hcrest);
        q *= pow( (1.0 - pow(ratio, 1.5)), 0.385);
    }
```

The head is already `h1 − h2`, and Villemonte's factor is applied on top below `hCrit`. At `hCrit` the orifice equation takes over without it (`bottomOrifice_at_hCrit`, `bottomOrifice_below_hCrit`). With the tailwater 0.2 m above the crest, the head crosses `hCrit` 305 times and sits within 2 mm of it for 22 minutes; without the extra factor it crosses once.

**Also proved here.**
- `sideflow_reverse_mismatch`: in reverse flow a side-flow weir's `q1` follows `L h^1.5` but is corrected with 5/3 (the second case of finding 18; not run).
- `flapQ_le`: a flap gate never adds flow.
- `culvertTransition_ends`: the culvert transition zone meets both equations.
- `trenchLimit_bounds`: an infiltration trench's storage stays between empty and full over each step.
- Observations, not counted as defects: `roadway_equal_levels` (a roadway weir passes 40% or 24% of free flow at equal levels; in the engine the sign-flip reset in dynamic wave holds it to ±0.001 cfs and it flips every step), and `sagCurb_no_blend` (an on-sag curb opening with a gutter depression deeper than 0.4 h has no weir-orifice blend).

## Stage 7: gages, inflows, climate and the continuity error (`Climate.lean`, `MassBal.lean`)

**Rain gages and inflows (no defect).** A gage holds each time-series entry for exactly one recording interval, so an hourly gage with three sparse entries (WARNING 09) delivers exactly 3.000 mm, and `runoff_getTimeStep` cuts each step to land on the next rain change, so a 7-minute wet step still delivers exactly 288.000 mm. Dry weather flow patterns integrate to their nominal volume (80,026.6 m³ against 80,028.0 m³ over 10 days).

### Finding 20: a monthly evaporation adjustment can make evaporation negative

```c
/* climate.c 910 (setEvap) */
    Evap.rate += Adjust.evap[mon-1];
```

No floor. Storage units and conduits skip a rate that is not positive; subcatchments, LIDs and groundwater do not. With 1 mm/day and a −3 adjustment, evaporation books −6.000 mm and runoff rises from 37.099 to 42.681 mm (+15%), continuity −0.128% (`negative_evap_adds_water`).

### Finding 21: Hargreaves evaporation is NaN above the Arctic Circle near the solstices

```c
/* climate.c 998 (getTempEvap) */
    double omega = acos(-tan(phi)*tan(del));     //sunset hour angle (rad)
```

`updateTempTimes` clamps the same argument; `getTempEvap` does not. `sunset_arg_out_of_domain`: about −1.19 at 70° in June. Engine, 18–21 June: latitude 60° gives 3.201 mm evaporation; latitude 70° gives **nan** evaporation, 0.000 mm runoff, a **nan** continuity error and no message.

### Finding 22: any continuity imbalance under 1 ft³ is reported as 0.000%

```c
/* massbal.c 888-892 (massbal_getFlowError; also 732 runoff, 840 groundwater) */
    FlowTotals.pctError = 0.0;
    if ( fabs(totalInflow - totalOutflow) < 1.0 )
    {
        FlowTotals.pctError = TINY;
    }
```

A lab flume (three 2 m, 50 mm pipes, 0.5 L/s for 5 minutes) takes in 0.1500 m³ and accounts for 0.1392 m³, a **7.2%** imbalance, and reports **0.000%** (`pctError_small_model`; the same totals ×100 report 7.2%, `pctError_scaled`). The volume table prints 0.000 in every row at this scale too.

**Kinematic wave and dividers (read).** The per-link Newton solve is bracketed, and a failed solve stops the run with an error; the weir divider is continuous at `qMax`. Not transcribed.

## Review tests (December 2026)

Two outside reviews asked for independent checks. They are in `engine/`. Each folder's `run.sh` builds stock and patched engines from the v5.2.4 source and prints both, and `results.txt` keeps the last output. `docs/REPRODUCE.md` gives one command per priority finding and the results to expect.

- `engine/pumps`: shared wet wells (junction and storage, either order, a gravity weir, three pumps), with a per-step water ledger.
- `engine/slot`: stock, integrated, and storage-only Preissmann slot areas on a surcharged chain, compared with a hand Manning drop.
- `engine/rdii`: gage rain, booked rain, hand R × rain and RDII made, side by side; findings 23 (month tag) and 25 (`rdii/`, RTK sum).
- `engine/culvert/handcheck.py`: HDS-5 headwater worked by hand for codes 1, 5, 37 and 46.
- `engine/ledger`: water ledgers in m³ for findings 8, 11 and 12, traced to the percentage the report prints.
- `engine/controls`: PID with a derivative term, and CLOCKTIME across midnight (finding 24).
- `engine/gwater`: deep-loss cap and per-step residuals. `engine/regulators`: a side-flow weir in reverse, and outlet dq/dh.

Lean for findings 23 and 24 is in `SwmmDynwave/MonthClock.lean`.

Second review list: `engine/hotstart` (restart against a continuous run), `engine/report` (report against the binary output, with `engine/common/swmmout.py`), `engine/benchmark` (dynamic wave against Manning and the standard step method; Lean `linkFlow` and `initNode` against the engine), `engine/kinwave` (Newton solve, dividers, finding 28), `engine/snow` (redistribution, areal depletion, finding 29), `engine/quality/bt_run.sh` (buildup, treatment, finding 30), `engine/inlets` (on-grade and on-sag designs, finding 31), and the proportional pump rule in `engine/pumps` (`dynwave_p.c`). Lean: `KwCapacity.lean`, `SnowPlow.lean`, `QualBT.lean`, `SagInlet.lean`, and `shareN` in `Stage4.lean`.

## What this does NOT show

- **Not a verified engine.** The link between the C and the Lean is the read/write table (checked by reading the source, and by `grep` finding no write to `Node[]` or `Xnode[]` in `dwflow.c`) plus the engine checks above. Nothing proves the C compiles to what the Lean says.
- **Not convergence.** The theorems say the answer does not depend on loop order. They say nothing about whether the trial loop converges or whether the answer is close to the Saint-Venant solution.
- **Not true concurrency.** "Any order" means any sequential order. Two threads interleaving inside one pass is covered by the same read/write table, but that argument is not formalised here.
- **`linkFlow` and `initNode` are unchecked against the engine.** Only `momentum` and `junctionDepth` were. `linkFlow` is the short glue before the momentum equation (dwflow.c 99-162).
- **Pumps are the exception.** See Stage 4: order independence fails for pumps sharing a wet well, proved by counterexample and seen in the engine.
- **Stage 7 is a first pass.** The kinematic wave per-link solve and flow dividers are read, not transcribed; hotstart files and the report writer are not covered.
- **Stage 6 is a first pass.** Still read but not transcribed: the Form 1 culvert root-finding, inlet flow spread and on-grade Eo, on-sag grates, control rules beyond TIME and PID timing, and the pavement and green roof limits (those close their balance in the engine). Outlets never set `dqdh`, so they add nothing to a surcharged node's `sumdqdh` (effect not measured).
- **Stage 5 is a first pass.** Bio-retention, pavement and trench layer fluxes, snow redistribution and areal depletion, buildup functions and treatment are checked only through the engine's continuity tables.
- **RDII is one triangle with fixed monthly parameters**, and groundwater fluxes are checked against the engine through the continuity residual, not call by call. `lowerLoss_cap_above_storage` (the deep-loss cap exceeds the water the lower zone can release) is a reading of the code; no test step reached it.

## Reproduce

```bash
lake build                                        # both libraries
lake env lean check_axioms_dynwave.lean           # axioms used
sh engine/dynwave/run.sh <swmm>/src/solver        # engine checks (gcc, OpenMP, python3)
sh engine/runoff/run.sh <swmm>/src/solver
sh engine/greenampt/run.sh <swmm>/src/solver
sh engine/rdii/run.sh <swmm>/src/solver
sh engine/gwater/run.sh <swmm>/src/solver
sh engine/quality/run.sh <swmm>/src/solver
sh engine/lid/run.sh <swmm>/src/solver
sh engine/snow/run.sh <swmm>/src/solver
sh engine/regulators/run.sh <swmm>/src/solver
sh engine/culvert/run.sh <swmm>/src/solver
sh engine/controls/run.sh <swmm>/src/solver
sh engine/inlets/run.sh <swmm>/src/solver
sh engine/climate/run.sh <swmm>/src/solver
sh engine/massbal/run.sh <swmm>/src/solver
```

## AI use

Claude (Anthropic, Opus 5.5) did the SwmmXsect work end to end at Bob Dickinson's request (2026-11-25). It read `xsect.c`/`xsect.dat`, wrote the table generator, Lean definitions and proofs, the engine probe and the test models, and drafted this README. The Lean kernel checked every theorem. Bob chose the target (cross-section monotonicity) and is reviewing the findings.

Claude (Anthropic, Fable 5.2) did the SwmmDynwave work end to end at Bob's request (2026-12-08): it read `dynwave.c` and `dwflow.c`, wrote the Lean model and proofs, the test networks, the instrumented engine build and the comparison scripts, ran them, and drafted this section. The Lean kernel checked every theorem. Bob chose the target (a Lean model of the dynamic wave solver, order independence first). Claude (Anthropic, Opus 5.5) did the sign theorems in `Bounds.lean`, local losses, the surcharged branch, the slot (`Slot.lean`), stage 4 (`Stage4.lean`), the full trial (`Routing.lean`), every node type (`Nodes.lean`), the time step (`TimeStep.lean`), kinematic wave order (`KinWave.lean`) and runoff (`Runoff.lean`) with their engine checks the same way, at Bob's request (2026-12-08), and Green-Ampt, RDII and groundwater (`GreenAmpt.lean`, `Rdii.lean`, `GWater.lean`) and the first pass of water quality, LID and snow (`Quality.lean`, `LidSnow.lean`) and orifices, weirs, force mains, culverts, control rule timing and street inlets (`Regulators.lean`, `Culvert.lean`, `Controls.lean`, `Inlets.lean`) on 2026-12-09. Claude (Opus 5.5) also wrote the patch series, the corpus runs and their tracing, the later findings (35 to 38 among them), the USEPA and OpenSWMM 6 checks, the WebAssembly builds and the findings document (2026-12-10 to 2026-12-14). Bob is responsible for what is published.
