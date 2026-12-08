# SwmmRdii: do the RTK unit hydrograph ordinates sum to R?

EPA SWMM 5.2.4 (`rdii.c`) and OpenSWMM 6.0.0-alpha.4 (`RDII.cpp`). Checked in Lean 4.24 (core only, no Mathlib), then against both compiled engines. 2026-12-08.

## In five points

1. **No, not for every T, K and time step.** Lean proves what the ordinates do add up to. For one unit of excess rain the engine returns `R × S`, with

       S = 1 + d² / (tPeak · t2) − e² / (tBase · t2)        t2 = tBase − tPeak

   where `d` is the distance from the peak to the nearest rain-interval boundary and `e` is the part of the base left after the last whole interval (`tBase mod interval`).
2. **Yes, exactly, when the rain interval divides both `tPeak` and `tBase`.** Then `d = e = 0` and `S = 1`. This is also proved.
3. **The compiled engine agrees.** Thirteen decks run through stock 5.2.4 match the exact values to within 5 × 10⁻⁷, from −69% to +11%. The routing continuity error stays inside ±0.54% in all of them, so it does not see the miscount.

4. **OpenSWMM 6 is the same.** Its ordinate function is proved equal to 5.2.4's, and 6.0.0-alpha.4 writes byte-identical RDII files on all 13 decks. See the SWMM6 section.

5. **There is now a fix, as an OpenSWMM 6 option that is off by default.** `RDII_UH_METHOD CONSERVING` returns exactly R for any T, K ≥ 0 and interval. The patched function is transcribed into Lean and proved to sum to 1. With the option absent, the patched engine's output files are byte-identical to the unpatched engine's. See "The SWMM6 option".

## The lines that cause it

Mid-point sampling of the triangle (rdii.c 1393-1398):

```c
            // --- find mid-point time of UH period in seconds
            t = ((double)(p) - 0.5) * (double)rainInterval;

            // --- convolute rain volume with UH ordinate
            u = getUnitHydOrd(j, m, k, t) * UnitHyd[j].r[m][k];
            rdii += u * v;
```

A mid-point sample equals the interval mean only where the triangle is a straight line across the whole interval. If the peak sits inside an interval, the sample is above the mean and the engine over-counts by `d² / (tPeak · t2)`.

The number of ordinates (rdii.c 1024 and 1386):

```c
        n = (UnitHyd[i].tBase[m][k] / rainInterval) + 1;
...
    while ( p < pMax )
```

Integer division drops the last partial interval. The sliver of triangle past the last whole interval is never sampled, and the engine under-counts by `e² / (tBase · t2)`.

The interval itself is the smaller of the wet step and the two limbs (rdii.c 982-996), so it never exceeds a limb but need not divide one.

## What is proved

68 theorems, all checked by the Lean kernel, all depending only on `propext`, `Classical.choice`, `Quot.sound`. No `sorry`, no `native_decide`.

| Theorem | Says |
|---|---|
| `uhSum_closed` | For all rational `t1 < tB` and `h > 0`: the sum is `1 + d²/(t1·t2) − e²/(tB·t2)` |
| `engine_sum` | The same in the engine's integer seconds, with its ordinate count `tBase / interval` |
| `uhSum_aligned`, `engine_exact_of_dvd` | Interval divides `tPeak` and `tBase` ⇒ the sum is exactly 1 |
| `exact_iff` | The sum is 1 exactly when `d² · tBase = e² · tPeak`. Alignment is sufficient, not necessary |
| `engine_bounds` | `1 − h²/(tBase·t2) < S ≤ 1 + (h/2)²/(tPeak·t2)` |
| `uhSum_K0` | With `K = 0` the sum is `(b·h / tPeak)²` |
| `not_always_one` | The conjecture "sums to R for any T, K, step" is false |
| `ex_*` (15) | Kernel-computed values of the transcribed loop for each engine deck below |
| `uhOrd6_eq` | SWMM6's `uhOrdinate` equals 5.2.4's `getUnitHydOrd` at every `t`, for any `tPeak > 0`, `tBase > 0` |
| `v6_engine_sum`, `v6_exact_of_dvd`, `v6_bounds`, `v6_ex_*` (8) | The same sum, exact case, bounds and deck values for the SWMM6 loop |
| `uhPeriod_eq` | The patched SWMM6 function gives each period exactly the triangle's area over its interval |
| `uhSumPeriod_exact`, `v6_conserving_exact`, `v6c_ex_*` (6) | The patched loop sums to exactly 1 for any `0 < tPeak ≤ tBase` and any interval |
| `cons_eq_mid_rise`, `cons_eq_mid_fall` | On a period lying wholly on one limb, the conserving value equals the mid-point ordinate |
| `uhSumCum_exact`, `engine_cum_exact` | A conserving form (below) sums to exactly 1 for every `t1 ≤ tB` and `h > 0` |

`uhOrd` in `SwmmRdii/Defs.lean` is `getUnitHydOrd` line for line; `uhSum` is the `while (p < pMax)` loop for one rain interval with `r = 1`.

## Engine check

Stock EPA SWMM 5.2.4 (tag v5.2.4, commit 7952ca8), gcc 13.3. Each deck: one gage, one junction with RDII, 1000 ha, 10 mm/h for one hour, three days, SHORT hydrograph only, R = 0.1, no initial abstraction, SI units. `engine S` is the saved RDII interface file summed at full REAL4 precision, divided by `R × rain volume`.

| Deck | T (h) | K | Wet step | tPeak | tBase | Interval | Exact S (Lean) | Engine S | .rpt RDII (10⁶ L) | Routing continuity |
|---|---|---|---|---|---|---|---|---|---|---|
| A_aligned (control) | 1 | 2 | 5 min | 3600 | 10800 | 300 | 1 | 1.0000004 | 10.000 | 0.160% |
| A2_aligned_1h (control) | 1 | 2 | 1 h | 3600 | 10800 | 3600 | 1 | 1.0000004 | 10.000 | −0.170% |
| B_over_5min | 0.125 | 1 | 5 min | 450 | 900 | 300 | 10/9 | 1.1111116 | 11.111 | −0.119% |
| C_over_1h_K1 | 1.5 | 1 | 1 h | 5400 | 10800 | 3600 | 10/9 | 1.1111116 | 11.111 | −0.124% |
| D_over_1h_K2 | 1.5 | 2 | 1 h | 5400 | 16200 | 3600 | 28/27 | 1.0370375 | 10.370 | −0.081% |
| E_under_1h | 1 | 1.9 | 1 h | 3600 | 10440 | 3600 | 470/551 | 0.8529949 | 8.530 | −0.208% |
| F_under_worst | 0.65834 | 0.5064 | 20 min | 2370 | 3570 | 1200 | 6400/9401 | 0.6807789 | 6.808 | −0.165% |
| G_typical | 1.2 | 2 | 5 min | 4320 | 12959 | 300 | 1.000355 | 1.0003552 | 10.004 | 0.193% |
| H_trunc | 0.15 | 2 | 3 min | 540 | 1619 | 180 | 0.981658 | 0.9816588 | 9.817 | 0.054% |
| I_K0 | 0.15 | 0 | 5 min | 540 | 540 | 300 | 25/81 | 0.3086421 | 3.086 | −0.539% |
| J_sub_divides | 0.5 | 2 | 1 h | 1800 | 5400 | 1800 | 1 | 1.0000004 | 10.000 | −0.243% |
| K_sub_ragged | 0.125 | 1 | 10 min | 450 | 900 | 450 | 1 | 1.0000004 | 10.000 | −0.255% |
| L_negK | 1 | −0.5 | 5 min | 3600 | 1800 | 300 | 1/2 | 0.5000002 | 5.000 | 0.089% |

- **Null control.** Deck A run twice gives byte-identical `.out` (SHA-256 prefix `7bbef51251e7ca57`) and `.rdii` (`53327b9ad817fde6`).
- **Offset.** Engine over exact is 1 + 4.1 to 4.6 × 10⁻⁷ in every deck, the controls included. I did not trace its source.
- **The .rpt already shows it.** "RDII Ratio" prints 0.111 for decks B and C where R is 0.100. Reading that as wrong takes knowing R.

## OpenSWMM 6

Checked at `swmm6_rel` commit 03becde (2026-12-07), which reports itself as 6.0.0-alpha.4. Built natively with GeoPackage, HDF5, 2D and the GPU plugin off.

**The code is the same three expressions.** Mid-point sampling (RDII.cpp 710-712):

```cpp
                    double t = (static_cast<double>(p) - 0.5) * static_cast<double>(ri);
                    double u = uhOrdinate(uh, m, k, t) * uh.r[m % 12][k];
                    rdii_group += u * v;
```

The ordinate count (RDII.cpp 131):

```cpp
        int n = static_cast<int>(uh.tBase[m][k] / rainInterval) + 1;
```

The truncation to whole seconds (RDII.cpp 232-234), which the file's own comment says is kept on purpose for parity with legacy:

```cpp
        double tBase_hrs = entry.t * (1.0 + entry.k);
        double tPeak_sec = static_cast<double>(static_cast<long>(entry.t * 3600.0));
        double tBase_sec = static_cast<double>(static_cast<long>(tBase_hrs * 3600.0));
```

**The ordinate function differs in three places and none changes the value.** `uhOrdinate` (RDII.cpp 63-84) adds an early return for `tPeak ≤ 0` or `tBase ≤ 0`, a `t2 > 0` guard on the falling limb, and `std::max` for the `MAX` macro. `uhOrd6_eq` proves it equals `getUnitHydOrd` at every `t` whenever `tPeak > 0` and `tBase > 0`, with no assumption on their order.

**K < 0 is accepted knowingly.** SWMMEngine.cpp 11528-11532:

```cpp
                    // Legacy rdii.c:873: a zero base time means the UH does
                    // not exist for this month/term — skipped entirely, no
                    // rsum contribution. Legacy checks ONLY tPeak < 0; a
                    // recession constant K < 0 (tBase < tPeak) is accepted
                    // (e.g. simple-two-pump-model CHES_47_SEP Short K=-0.42).
```

The comment names a model with a negative K; I have not opened it. Deck L (`K = −0.5`) returns half its R in both engines (`ex_negK`, `v6_ex_negK`). There is no general theorem for `K < 0`.

**Engine result.** All 13 decks plus the repeat: the saved `.rdii` file from 6.0.0-alpha.4 is byte-identical to the one from 5.2.4, and every column of the engine table above is the same (rain, RDII produced, ratio, routed RDII, routing continuity). SWMM6's own null control: deck A twice gives byte-identical `.out` (`23a1d0eb939a06f3`).

**What follows.** A conserving form would break SWMM6's parity with legacy by design, so it would have to be an option that is off by default, the way `lookup_fast` is.

## How often, on a grid

Not real models. A grid of 6,496 single-hydrograph inputs (T from 0.25 to 6.00 h by 0.05, K from 0.5 to 6.0 by 0.1), using the engine's own double arithmetic for the seconds.

| Wet step | Off by more than 0.1% | More than 1% | More than 5% | Range |
|---|---|---|---|---|
| 1 min | 5 | 0 | 0 | −0.40% to 0% |
| 5 min | 281 | 25 | 1 | −7.4% to +1.7% |
| 15 min | 1,307 | 266 | 41 | −22.8% to +6.9% |
| 1 h | 4,420 | 1,515 | 310 | −27.0% to +11.1% |

With a 5-minute wet step and both limbs an hour or longer, `engine_bounds` caps the miscount at +0.17% and −0.35%. It grows when a limb is only one or two intervals long.

## Side findings

### R2. `tBase` is truncated to the second, and loses one in 17% of the grid

rdii.c 376-378:

```c
        tBase = t * (1.0 + k);                              // hours
        UnitHyd[j].tPeak[m][i] = (long)(t * 3600.);         // seconds
        UnitHyd[j].tBase[m][i] = (long)(tBase * 3600.);     // seconds
```

`0.15 * (1.0 + 2.0) * 3600.` is 1619.9999999999998 in doubles, so `tBase` becomes 1619, not 1620. In 1,134 of the 6,496 grid pairs `tBase` comes out one second short. Deck H shows the cost where it bites: with 1620 the hydrograph is aligned at a 3-minute step and exact (`ex_trunc_intended`); with 1619 the last ordinate is dropped and 1.83% of R is lost (`ex_trunc`, engine 0.9816588). Rounding instead of truncating would remove it. Measured in doubles, not a Lean theorem.

### R3. `K = 0` and `K < 0` are accepted

`validateRdii` (rdii.c 836-852) checks only these:

```c
                if ( UnitHyd[j].tPeak[m][k] < 0.0 )
...
                if ( UnitHyd[j].r[m][k] < 0.0 )
```

Nothing checks K. Deck I (`K = 0`) runs clean and returns 31% of R. Deck L (`K = −0.5`) runs clean and returns 50% of R. Neither writes a warning.

## The SWMM6 option: `RDII_UH_METHOD CONSERVING`

A patch against `swmm6_rel` commit 03becde: `swmm6-option/rdii-uh-method-conserving.patch`, 11 files, 411 lines added, 6 removed. It is a patch file only. Nothing has been pushed or proposed upstream.

```
[OPTIONS]
RDII_UH_METHOD  MIDPOINT     ;; default: legacy, parity with EPA SWMM 5
RDII_UH_METHOD  CONSERVING   ;; interval-area ordinates that sum to R
```

**What CONSERVING does.** Period `p` gets the area of the unit triangle between `(p−1)·h` and `p·h`, and the loop runs to `⌈tBase / h⌉` periods instead of `⌊tBase / h⌋`. The new function, `RDIISolver::uhPeriodOrdinate`:

```cpp
    const double t0 = static_cast<double>(period - 1) * ri;
    const double t1 = static_cast<double>(period) * ri;
    if (t0 >= tBase)
        return 0.0;
    if (t1 <= tp || (t0 >= tp && t1 <= tBase))
        return uhOrdinate(uh, month, response, tMid);
    ...
    return (area(t1) - area(t0)) * 3600.0 / ri;
```

On a period that lies wholly on one limb it calls the legacy ordinate with the legacy argument, because a straight line's mean is its mid-point value (`cons_eq_mid_rise`, `cons_eq_mid_fall`). Only the period holding the peak and the one holding the end of the base are integrated. `SwmmRdii/V6Option.lean` transcribes this function and proves `uhPeriod_eq` and `v6_conserving_exact`.

**What it leaves alone.** A response with `K < 0` keeps the legacy ordinates and the legacy period count. The truncation of `tBase` to whole seconds stays; under CONSERVING it moves the base by at most a second and loses no volume.

### Tests written first, then the code

18 GoogleTest cases were added before the engine was changed. The 9 that assert new behaviour were run and seen to fail first: CONSERVING returned the legacy 10/9, 470/551, 0.98166 and 25/81, and the key was not parsed. The other 9 are guards that hold before and after, such as the default still returning 10/9.

| Suite | Before patch | After patch |
|---|---|---|
| `test_engine_rdii` | 89 pass | 100 pass (11 new) |
| `test_engine_options` | 75 pass | 79 pass (4 new) |
| `test_engine_inp_writer_roundtrip` | 56 pass | 59 pass (3 new) |
| `test_engine_rdii_cursor_parity` | 2 pass | 2 pass |

The whole unit suite was then built and run against the patched engine: 230 test programs, 224 passed. The 6 that did not are caused by my build, which has the 2D module, HDF5 and GeoPackage switched off:

- 3 do not compile or link without the 2D module (`test_engine_frozen_ground`, `test_engine_2d_lazy_landing`, `test_engine_2d_infil_memory`).
- 3 fail on 17 cases that need GeoPackage, HDF5 or 2D (`test_engine_restart_records`, `test_engine_inlets`, `test_flowtrace`). The same 17 cases fail on an unpatched checkout built the same way.

So the suite has not been run with those modules on.

### Deck results, patched engine

| Deck | MIDPOINT (legacy) S | CONSERVING S | RDII volume change | Output vs unpatched |
|---|---|---|---|---|
| A_aligned | 1.0000004 | 1.0000004 | 0 | byte-identical |
| A2_aligned_1h | 1.0000004 | 1.0000004 | 0 | byte-identical |
| B_over_5min | 1.1111116 | 1.0000004 | −10.0% | changed |
| C_over_1h_K1 | 1.1111116 | 1.0000004 | −10.0% | changed |
| D_over_1h_K2 | 1.0370375 | 1.0000004 | −3.6% | changed |
| E_under_1h | 0.8529949 | 1.0000004 | +17.2% | changed |
| F_under_worst | 0.6807789 | 1.0000004 | +46.9% | changed |
| G_typical | 1.0003552 | 1.0000004 | −0.04% | changed |
| H_trunc | 0.9816588 | 1.0000004 | +1.9% | changed |
| I_K0 | 0.3086421 | 1.0000004 | +224% | changed |
| J_sub_divides | 1.0000004 | 1.0000004 | 0 | byte-identical |
| K_sub_ragged | 1.0000004 | 1.0000004 | 0 | byte-identical |
| L_negK | 0.5000002 | 0.5000002 | 0 | byte-identical |

Every triangle deck now returns the same 1.0000004 as the controls.

**Null controls.**
- Option absent: all 14 `.out`, 14 `.rdii` and 14 `.rpt` files from the patched engine are byte-identical to the unpatched engine's (the `.rpt` apart from its run-time lines), and the `.rdii` files are byte-identical to EPA 5.2.4's.
- `RDII_UH_METHOD MIDPOINT` written explicitly: the same 28 `.out` and `.rdii` files, byte-identical.
- CONSERVING on the four aligned decks and the `K < 0` deck: `.out` and `.rdii` byte-identical to the unpatched engine.
- Same deck twice with CONSERVING: byte-identical.

**The report.** With CONSERVING the Analysis Options block gains one line, `RDII UH Method ........... CONSERVING`. Without it the report is unchanged.

**Other engines.** EPA SWMM 5.2.4 refuses a deck carrying the key: `ERROR 205: invalid keyword RDII_UH_METHOD`. An unpatched OpenSWMM 6 does not refuse it. It stores unknown `[OPTIONS]` keys and carries on, so it would run such a deck with the legacy method and say nothing.

### Not done in the patch

- **GeoPackage.** `GeoPackageReader.cpp` and `GeoPackageWriter.cpp` are not changed, so a `.gpkg` model does not carry the option. My build has GeoPackage off, so I could not compile that code.
- **Python bindings and the GUI** are untouched. The C options API (`swmm_options_get` / `swmm_options_set`) does know the key.
- **Licence.** The changed files are Apache-2.0. Offered upstream as a patch this needs nothing more. A redistributed fork must mark each changed file as changed (§4(b)).

## What this does NOT show

- **Doubles.** The theorems are over exact rationals. Agreement with the engine's doubles is measured on 13 decks, not proved.
- **One hydrograph, same every month.** With monthly sets, `maxPeriods` and the interval are taken across all months and all three hydrographs. `uhSum_closed` still applies with the right `b`, but `engine_sum` assumes the single-set count.
- **Interval shorter than the wet step.** Then the engine reads several rain intervals per RDII step and convolves once. Two decks cover it (J and K, both exact). There is no theorem about that path.
- **Rain convolution.** Lean models the response to one interval of rain. That a storm is the sum of such responses is read from the loop, not proved.
- **Initial abstraction**, the 0.0001 cfs `ZERO_RDII` cut-off, and responses cut off by the end of the simulation are outside the model. The decks avoid all three.
- **No real models.** The grid is a grid. I could not reach the 1729 corpus from this session, so there is no census of real `[HYDROGRAPHS]` sections.
- **No observed flow.** This is a bookkeeping claim, not an accuracy claim. R is calibrated; a model calibrated at one wet step has the factor S inside its R. The miscount moves the answer when R is carried to a different wet step or taken from measurements.
- **The conserving form** is proved to sum to 1, and to equal the mid-point ordinate on every one-limb period. That `uhCum` is the area under `uhOrd` is hand calculus.
- **CONSERVING in doubles.** Lean covers exact rationals. In the engine's doubles the solver-level tests hold the returned fraction within 10⁻¹² of 1 on five cases, and the 12 triangle decks match the controls.
- **CONSERVING is not validated against flow data.** It makes the volume equal R times the rain. Whether that fits a monitored sewershed better is a separate question; a model calibrated under MIDPOINT has the factor S inside its R and would need R looked at again.
- **Hydrograph shape.** CONSERVING changes the ordinate of the period that holds the peak. The decks use one hour of constant rain, so their peak-flow changes are not a general statement about peaks.
- **SWMM6** was checked at one commit of `swmm6_rel`, on the same 13 decks. Its `[RDII_DECAY]` exponential initial abstraction, which 5.2.4 does not have, was not exercised.

## Reproduce

```
cd rdii
lake build                              # Lean 4.24.0, 68 theorems
lake env lean check_axioms.lean         # every line: [propext, Classical.choice, Quot.sound]
python3 model.py                        # closed form vs loop on 561,740 integer triples: 0 mismatches
python3 census.py                       # the grid table
cd engine
./build_engine.sh /path/to/Stormwater-Management-Model ./swmm524
python3 gen_decks.py . && python3 run_check.py ./swmm524
# SWMM6: cmake -S openswmm.engine -B build6 -DCMAKE_BUILD_TYPE=Release -DOPENSWMM_WITH_GEOPACKAGE=OFF \
#        -DOPENSWMM_WITH_HDF5=OFF -DOPENSWMM_BUILD_2D=OFF -DOPENSWMM_BUILD_GPU_PLUGIN=OFF
#        cmake --build build6 --target openswmm -j2
#        python3 run_check.py build6/bin/Release/openswmm     # then cmp the .rdii files
# The option: git -C openswmm.engine apply swmm6-option/rdii-uh-method-conserving.patch   (at 03becde)
#        rebuild, then: python3 gen_decks.py . CONSERVING && python3 run_check.py build6/bin/Release/openswmm CONSERVING
#        unit tests need GoogleTest: add -DOPENSWMM_BUILD_UNIT_TESTS=ON, then
#        ctest -R "test_engine_rdii|test_engine_options$|test_engine_inp_writer_roundtrip$"
```

## Files

- `SwmmRdii/Defs.lean`: `getUnitHydOrd` and the convolution loop, transcribed
- `SwmmRdii/Sum.lean`: the closed form, the aligned case, `exact_iff`, `K = 0`
- `SwmmRdii/Engine.lean`: integer seconds, the engine's ordinate count, the bounds
- `SwmmRdii/Examples.lean`: kernel-computed values for each deck
- `SwmmRdii/Fix.lean`: the conserving form
- `SwmmRdii/V6.lean`: SWMM6's `uhOrdinate`, proved equal to 5.2.4's
- `SwmmRdii/V6Option.lean`: the patched `uhPeriodOrdinate`, proved to sum to 1
- `swmm6-option/rdii-uh-method-conserving.patch`: the OpenSWMM 6 patch, with its tests
- `model.py`, `census.py`, `census.json`: exact-fraction transcription and the grid
- `engine/`: deck generator, 13 decks, runner, `results.json` (5.2.4), `results_v6.json` (6.0.0-alpha.4 unpatched), `results_v6_patched_default.json` and `results_v6_conserving.json` (patched)

This folder is its own Lake project, so it does not touch `SwmmXsect` or the top-level `lakefile.toml`.

## AI use

Claude (Anthropic, Fable 5.2) did this work end to end at Bob Dickinson's request (2026-12-08). It read `rdii.c` and OpenSWMM 6's `RDII.cpp`, wrote the Lean definitions and proofs, the Python transcription, the test decks and the runner, built and ran both engines, wrote the OpenSWMM 6 patch and its unit tests, and drafted this README. The Lean kernel checked every theorem. Bob chose the target (does the RTK unit hydrograph sum to R), asked for SWMM6 to be checked before any fix, chose SWMM6 as the place for the fix, and is reviewing the findings.
