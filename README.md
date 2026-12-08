# SwmmXsect — SWMM5 cross-section geometry checked in Lean 4

> This repository also holds **SwmmDynwave** ([below](#swmmdynwave--stage-1-of-a-lean-model-of-dynamic-wave-routing)): stage 1 of a Lean model of the dynamic wave solver.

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

**One sentence:** 54 machine-checked theorems show that one routing step of `dynwave_execute` gives the same answer whatever order its loops visit the links and nodes in (with one exception that needs exact arithmetic), that every conduit's `dqdh` and every node's `sumdqdh` stays non-negative, local losses included, and that a surcharged junction therefore always moves with its flow imbalance. The compiled 5.2.4 engine behaves exactly as the theorems predict.

- Engine source: USEPA/Stormwater-Management-Model, tag `v5.2.4` (commit `7952ca8`)
- Prover: Lean 4.24.0, core library only. No `sorry`, no `native_decide`. Axioms: `propext`, `Quot.sound`, and `Classical.choice` only where rationals come in (`check_axioms_dynwave.lean`).
- Scope: every link is a conduit (local losses included) and every node is a junction, free-surface or surcharged (EXTRAN method). Not done: the Preissmann slot, ponding, other link types, outfalls and storage, evaporation and seepage, time-step control.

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

## What this does NOT show

- **Not a verified engine.** The link between the C and the Lean is the read/write table (checked by reading the source, and by `grep` finding no write to `Node[]` or `Xnode[]` in `dwflow.c`) plus the engine checks above. Nothing proves the C compiles to what the Lean says.
- **Not convergence.** The theorems say the answer does not depend on loop order. They say nothing about whether the trial loop converges or whether the answer is close to the Saint-Venant solution.
- **Not true concurrency.** "Any order" means any sequential order. Two threads interleaving inside one pass is covered by the same read/write table, but that argument is not formalised here.
- **`linkFlow` and `initNode` are unchecked against the engine.** Only `momentum` and `junctionDepth` were. `linkFlow` is the short glue before the momentum equation (dwflow.c 99-162).
- **Pumps will not fit.** `getModPumpFlow` reads `Node[j].inflow` and `Node[j].outflow` while `updateNodeFlows` is still adding to them (dynwave.c 493), so a type 2, 3 or 4 pump's flow can depend on link order even in exact arithmetic. This comes from reading the source and has not been tested.

## Reproduce

```bash
lake build                                        # both libraries
lake env lean check_axioms_dynwave.lean           # axioms used
sh engine/dynwave/run.sh <swmm>/src/solver        # engine checks (gcc, OpenMP, python3)
```

## AI use

Claude (Anthropic, Opus 5.5) did the SwmmXsect work end to end at Bob Dickinson's request (2026-11-25). It read `xsect.c`/`xsect.dat`, wrote the table generator, Lean definitions and proofs, the engine probe and the test models, and drafted this README. The Lean kernel checked every theorem. Bob chose the target (cross-section monotonicity) and is reviewing the findings.

Claude (Anthropic, Fable 5.2) did the SwmmDynwave work end to end at Bob's request (2026-12-08): it read `dynwave.c` and `dwflow.c`, wrote the Lean model and proofs, the test networks, the instrumented engine build and the comparison scripts, ran them, and drafted this section. The Lean kernel checked every theorem. Bob chose the target (a Lean model of the dynamic wave solver, order independence first). Claude (Anthropic, Opus 5.5) did the sign theorems in `Bounds.lean` and their engine counters the same way, at Bob's request (2026-12-08). Bob is responsible for what is published.
