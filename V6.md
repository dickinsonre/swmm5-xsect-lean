# OpenSWMM 6: the fast table lookup, proved equal and then measured

**One sentence:** OpenSWMM 6 already carries a faster, division-free geometry-table lookup that is switched off because it is not bit-identical; Lean now proves it is the same function as the shipped one for every input a caller can pass, and measurement shows the two differ by at most 6 × 10⁻¹⁶ per call.

**One paragraph:** A profile of EPA SWMM 5.2.4 on twelve corpus models showed that no single function dominates, and that the largest one is `lookup()`, the table interpolation in `xsect.c`, at 5 to 33 % of run time on the nine network-dominated dynamic-wave models (`profile/PROFILE_5.2.4.md`). OpenSWMM 6 has two versions of that routine in `XSectLookup.hpp`: `lookup_exact` (three divisions, shipped) and `lookup_fast` (multiplications, opt-in, "NOT bit-exact"). This update transcribes both into Lean and proves 29 theorems. The main ones: the two routines are equal for every `x ≥ 0` on any table; the whole normalize-then-lookup path is equal in both builds; and all 41 OpenSWMM 6 tables are free of the one discontinuity `lookup` can have, so both routines equal one plain piecewise polynomial. Compiled, the two differ by at most 6.1 × 10⁻¹⁶ over 119 million evaluations and are equally close to the true value. The fast one is 1.16 to 1.42 times faster per call and about 3 % faster on whole runs, a gain this machine could resolve on only one of three decks. Whole-model results do move when it is switched on, by as much as they move when every pipe roughness is changed in the 14th digit. That last finding holds on EPA 5.2.4 too.

- Engine source: HydroCouple/openswmm.engine, branch `swmm6_rel`, commit `03becde` (6.0.0-alpha.4, 2026-12-07)
- Prover: Lean 4.24.0, core library only (no Mathlib), same as the 5.2.4 work
- Trust base: the Lean kernel. `#print axioms` shows only `propext`, `Classical.choice`, `Quot.sound` (`check_axioms_v6.lean`). No `sorry`, no `native_decide`.
- Build: `lake build` (about a minute for the whole project)

## What is proven

| File | Theorems | Content |
|---|---|---|
| `SwmmXsect/V6/Tables.lean` | — | The 41 tables of OpenSWMM's `xsect.dat` as exact rationals. `xsect_tables.hpp` holds the same numbers (checked entry by entry). 22 of the 41 differ from EPA 5.2.4: the seven masonry shapes were regenerated in OpenSWMM issue #27. |
| `SwmmXsect/V6/Fast.lean` | 21 | Line-by-line transcriptions of `lookup_exact`, `lookup_fast`, `norm_x`. `lookupFast_eq_exact`: equal for every `x ≥ 0`, any table with two or more entries. `normLookup_fast_eq_exact`: the whole depth → value path is equal in both builds for every depth and every positive full depth. `lookupExact_eq_v5`: the 6.0 exact routine is the 5.2.4 `lookup()`. `quad_guard_redundant` and `lookupExact_eq_smooth`: on a table that passes the low-end slope test, the `if (y2 > 0.0)` guard never changes the value. |
| `SwmmXsect/V6/Data.lean` | 8 | `all_jumpFree`: all 41 tables pass that test. `areaDepth_strictInc`: all 15 area and depth tables strictly increase. `masonryS_peak_49`: the seven regenerated section-factor tables peak at index 49. `v6_lookups_agree`: for every OpenSWMM 6 table and every `x ≥ 0`, exact, fast and the local-coordinate candidate all equal one piecewise polynomial. |

## Findings

### 1. `lookup_fast` is `lookup_exact` (proved, exact arithmetic)

```cpp
/* XSectLookup.hpp 77-83, shipped */
    const double delta = 1.0 / static_cast<double>(n - 1);
    int i = static_cast<int>(x / delta);
    ...
    double y = t[i] + (x - x0) * (t[i + 1] - t[i]) / delta;

/* XSectLookup.hpp 127-137, opt-in */
    const double inv_delta = static_cast<double>(n - 1);
    ...
    int i = static_cast<int>(x * inv_delta);
    ...
    double y = t[i] + (x - x0) * (t[i + 1] - t[i]) * inv_delta;
```

Over the rationals these are the same function for `x ≥ 0`, including `x > 1` (both return the last entry). They are not the same for `x < 0`: fast clamps to 0, exact extrapolates. The header already tells callers to guard that case, and `norm_x` does.

### 2. The 5.2.4 egg-shape jump is gone in OpenSWMM 6

The 5.2.4 finding (`egg_getSofA_jump`) came from `S_Egg` failing the low-end slope test. The regenerated 6.0 `S_Egg` passes it, and so does every other table (`all_jumpFree`). The 5.2.4 table still fails (`v5_S_Egg_not_jumpFree`). Consequence: in OpenSWMM 6 `lookup` has no discontinuity anywhere, so a last-digit change in its input can only cause a last-digit change in its output.

### 3. In `double`: at most 6.1 × 10⁻¹⁶ apart, and equally accurate (measured, not proved)

`engine/v6/dev.cpp`, all 41 tables, 119,010,962 evaluations per variant, including every table node and its 16 neighbouring doubles on each side:

| | max abs difference from `lookup_exact` | bit-identical | worst case as a fraction of the engine's own gate (abs 1e-8 + rel 1e-7) |
|---|---|---|---|
| `lookup_fast` | 6.1 × 10⁻¹⁶ | 95.2 % | 1.4 × 10⁻⁸ |
| local candidate | 1.6 × 10⁻¹⁵ | 65.0 % | 1.6 × 10⁻⁷ |

The two routines pick different segments at 650 of those points (always at a table node, where both segments give the same value). Against the exact real-number value of the polynomial (`engine/v6/truth.py`, 54,000 points, 9 tables, exact rational arithmetic), the worst error is 5.5 × 10⁻¹⁶ for exact and 5.3 × 10⁻¹⁶ for fast, and the mean errors are 0.398 and 0.396 units of 2⁻⁵³. Neither is "the right bits". They are two equally good roundings of one function.

### 4. Speed

Per call (`engine/v6/bench.cpp`, gcc 13.3 `-O2 -ffp-contract=off`, x86-64, 9 interleaved repeats, medians). This is a microbenchmark, not run time.

| | exact | fast | local | exact/fast |
|---|---|---|---|---|
| independent calls | 3.5 ns | 3.0 ns | 2.8 ns | 1.16× |
| each call depends on the last | 23.5 ns | 16.5 ns | 13.8 ns | 1.42× |

Whole run, OpenSWMM 6 stock against `-DOPENSWMM_FAST_XSECT_LOOKUP=ON` (the Manning `pow` switch left off), one thread, four concurrent pairs per deck, user CPU seconds:

| Deck | stock / fast, each pair | median | resolved? |
|---|---|---|---|
| 12267_Nodes, first 1 h | 1.014, 1.054, 0.989, 1.070 | 1.03 | no, straddles 1.0 |
| DR6, first 18 h | 1.022, 1.051, 1.035, 1.079 | 1.04 | yes, every pair above 1 |
| 3000_NodeModel, first 12 h | 1.054, 1.028, 0.981, 1.033 | 1.03 | no, straddles 1.0 |

### 5. Whole-model results move, and they move just as much for a 14th-digit roughness change

`out-diff.js` (the corinne-testing script), every one-minute reporting period, conduits above a 1 L/s peak, each difference as a fraction of that conduit's own peak. Each build is byte-identical run to run.

| Comparison | conduits moving > 10 % at their worst instant | time-averaged > 10 % | largest peak change |
|---|---|---|---|
| 3000_NodeModel 12 h, OpenSWMM 6: stock vs fast lookup | 11.8 % | 0.47 % | 100 % |
| same deck, OpenSWMM 6 stock: every Manning n × (1 + 10⁻¹⁴) | 11.1 % | 0.47 % | 100 % |
| same deck, **EPA 5.2.4**: every Manning n × (1 + 10⁻¹⁴) | 10.4 % | 0.26 % | 135 % |
| 12267_Nodes 1 h, OpenSWMM 6: stock vs fast lookup | 2.7 % | 0.00 % | 8.5 % |
| same deck, OpenSWMM 6 stock: every n × (1 + 10⁻¹⁴) | 0.97 % | 0.00 % | 0.74 % |
| same deck, **EPA 5.2.4**: every n × (1 + 10⁻¹⁴) | 7.5 % | 0.00 % | 24 % |
| DR6 18 h, OpenSWMM 6: stock vs fast lookup | 0.23 % | 0.00 % | 0.19 % |

So the differences the fast lookup causes are the model's own sensitivity to last-digit noise, not an error in the lookup. EPA 5.2.4 reports flow routing continuity of −0.26 % on the 3000-node deck while one conduit in ten is undetermined to 10 % at its worst instant. Changing one conduit's roughness (the first in the file) by 10⁻¹⁴ left all three outputs byte-identical, so the control is the all-conduit one.

This is why the bit-exact rule exists and what the proof adds. A `.out` comparison cannot tell a harmless reordering from a real change on decks like these, because both scatter the result equally. A proof can.

### 6. The local-coordinate candidate: proved equal, a little faster, a little less accurate

`engine/v6/lookup_local.hpp` writes the interpolation as `f = x·(n-1) - i; y = t[i] + f·d`, which is the `segQ` form the 5.2.4 monotonicity lemma already uses. Lean proves it equal (`lookupLocal_eq_exact`). It is 1.1 to 1.2 times faster per call than `lookup_fast`, but its worst rounding error is about twice as large (1.0 × 10⁻¹⁵, near a full pipe). With lookup at 5 to 33 % of run time that is a gain of 1 to 4 % at best. `lookup_fast` is the better form; the candidate is here as a checked alternative, not a recommendation.

### 7. Side finding: the regenerated section-factor tables peak one row above where `invLookup` cuts them

```cpp
/* XSectKernels.hpp 677-684, same logic as legacy xsect.c 1620-1628 */
        // Truncate item count if last 2 entries are decreasing (section-factor tables)
        if (table[n - 3] > table[n - 1])
            n = n - 2;

        int i;
        if (n < n_items && y > table[n_items - 1]) {
            if (y >= table[n_items - 3])
                return static_cast<double>(n - 1) * dx;
```

Every value above the last entry ends up at `(n-3)/(n-1)` = 0.96, because the indices chosen for the falling rows are both `≥ n - 1` after truncation. In 5.2.4 that was the peak row for six of the eight tables. In OpenSWMM 6 the seven masonry tables peak at index 49 (`masonryS_peak_49`), the test still fires (`masonryS_tail_test`), and 0.96 is one row below the peak.

- **Engine check** (`engine/v6/probe6.c`, OpenSWMM's legacy engine at this commit): for an egg section `xsect_getAofS` returns A/Afull = 0.96 for every S/Sfull from 1.000001 to `sMax` (1.06321), while S/Sfull is 1.05706 at 0.96 and 1.06316 at 0.98. The same holds for horseshoe, gothic, catenary, semi-elliptical, basket-handle and semicircular.
- **Size:** the returned area carries a section factor 0.25 to 0.8 % below the table peak, depending on shape (egg 0.57 %). It only matters above full-flow section factor.
- The circle is unaffected (`S_Circ_peak`, index 48).

### 8. Seen along the way, not investigated

`Greenville_all_SWMM5_Features.inp` (both unit versions) stops in 6.0.0-alpha.4 with `ERROR 119: invalid cross section for Link 1307 (Geom1-4: 9.84252 0 0 0)`, a `VERT_ELLIPSE` with Geom2 = 0. EPA 5.2.4 runs the same file.

## What this does NOT show

- The proofs are over exact rationals. They say the routines are one function; they do not bound the `double` rounding. The 6.1 × 10⁻¹⁶ figure is measured on 119 million points, not proved. A rounding model in Lean is the next rung.
- Transcription is by hand. `lookupExact_eq_v5` ties the 6.0 transcription to the 5.2.4 one; nothing machine-checks the transcription against the C++.
- The fused circular kernel in `XSectBatch.cpp` repeats the fast arithmetic inline. It was read, not transcribed.
- Timing is one machine (2-core x86-64 cloud VM, gcc 13.3), one thread, four pairs per deck. Two of three whole-run ratios are not resolved.
- The sensitivity result uses the first 1 to 18 hours of three decks, so start-up is included, on one engine build each. It says those hours of those decks are sensitive, not that every model is.
- No observed data anywhere. Nothing here says which answer is closer to a real sewer.
- `OPENSWMM_FAST_MANNING_POW` (cbrt in place of `pow`) was not examined.

## Reproduce

```bash
lake build                                   # 78 + 29 theorems
lake env lean check_axioms_v6.lean           # axioms used
python3 gen_tables_v6.py <openswmm.engine>/src/legacy/engine/xsect.dat 03becde
H=<openswmm.engine>/src/engine/hydraulics
g++ -O2 -std=c++20 -fno-fast-math -ffp-contract=off -I$H engine/v6/dev.cpp   -o dev   && ./dev
g++ -O2 -std=c++20 -fno-fast-math -ffp-contract=off -I$H engine/v6/bench.cpp -o bench && ./bench 9
g++ -O2 -std=c++20 -fno-fast-math -ffp-contract=off -I$H engine/v6/dump.cpp  -o dump  && ./dump > dump.txt
python3 engine/v6/tables_probe.py $H/xsect_tables.hpp tables.json      # table literals for truth.py
python3 engine/v6/truth.py dump.txt tables.json
engine/v6/cfg.sh build-default OFF OFF && engine/v6/cfg.sh build-fastx ON OFF   # two engine builds
engine/v6/ab.sh <id> <deck.inp> 4 build-default/bin/Release/openswmm build-fastx/bin/Release/openswmm out
python3 engine/v6/perturb_all.py <deck.inp> <perturbed.inp> 1e-14
```

Decks are from SWMMBobSWMM6/1729-SWMM5-Models-2030 (commit `eb6e08d`): `SWMM5_NCIMM/12267_Nodes.inp`, `SWMM5_NCIMM/DR6.INP`, `SWMM5_NCIMM/3000_NodeModel.inp`, shortened with `engine/v6/truncate_inp.py` (END_DATE/END_TIME and REPORT_STEP 00:01:00 only).

## License and attribution

`SwmmXsect/V6/Tables.lean` and the transcriptions in `SwmmXsect/V6/Fast.lean` are derived from OpenSWMM Engine, Copyright 2026 HydroCouple Developers (`XSectLookup.hpp` and `xsect_tables.hpp`: Copyright 2026 Caleb Buahin), licensed under the Apache License, Version 2.0. The license text and the upstream NOTICE are reproduced in `third_party/openswmm/`. Source: https://github.com/HydroCouple/openswmm.engine, branch `swmm6_rel`, commit `03becde`. Portions derive from the USEPA Storm Water Management Model, which is in the public domain under 17 USC § 105. Neither the USEPA nor HydroCouple endorses this work. `engine/v6/lookup_local.hpp` is new code and is not part of OpenSWMM.

## AI use

Claude (Anthropic, Fable 5.2) did this update end to end at Bob Dickinson's request on 2026-12-08: the 5.2.4 profile that picked the target, the reading of the OpenSWMM 6 source, the Lean transcriptions and all 29 proofs, the C++ and Python checks, the two engine builds and the runs, and this write-up. The Lean kernel checked every theorem. Bob chose the question (can the proved-equivalent-speedup idea be used for SWMM) and the engine (OpenSWMM 6), and is reviewing the findings.
