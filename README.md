# SwmmXsect — SWMM5 cross-section geometry checked in Lean 4

**One sentence:** 78 machine-checked theorems about EPA SWMM 5.2.4's cross-section geometry (`xsect.c`, `xsect.dat`). Most confirm that area and depth behave monotonically. Three turn up real defects, and all three were reproduced in the compiled 5.2.4 engine.

**Update 2026-12-08, OpenSWMM 6:** 29 more theorems in `SwmmXsect/V6/`. OpenSWMM 6's opt-in fast table lookup is proved to be the same function as the shipped one, all 41 of its tables are checked, and the result is measured in the compiled engine. See [V6.md](V6.md). The profile that picked that routine is in [profile/PROFILE_5.2.4.md](profile/PROFILE_5.2.4.md).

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

## AI use

Claude (Anthropic, Opus 5.5) did this work end to end at Bob Dickinson's request (2026-11-25). It read `xsect.c`/`xsect.dat`, wrote the table generator, Lean definitions and proofs, the engine probe and the test models, and drafted this README. The Lean kernel checked every theorem. Bob chose the target (cross-section monotonicity) and is reviewing the findings.
