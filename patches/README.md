# Test fixes as a patch series

Each test fix from this work as a unified diff against EPA SWMM 5.2.4 (`src/solver`, tag
v5.2.4), applied in order with `patch -p1`. Instrumentation and probes are left out; the
diffs carry only the change to the engine.

| # | Patch | File | Finding / USEPA issue | Applies to 5.2.4 | develop | bug_fixes |
|---|---|---|---|---|---|---|
| (01) | f05_slot, now in `experimental/` | dwflow.c | 5 (slot area in momentum; cf. USEPA #231) | yes | yes | 3 of 4 hunks; 4th by hand |
| 02 | f06_pumps | dynwave.c | 6 (pumps share a wet well's water) | yes | yes | yes |
| 03 | f08_evap | subcatch.c | 8 (evaporation booked beyond the water available) | yes | yes | yes |
| 04 | f09_greenampt | infil.c | 9 (Green-Ampt Newton step one iteration late) | yes | yes | yes |
| 05 | f12_roof | lidproc.c | 12 (roof disconnection overflow) | yes | yes | yes |
| 06 | f14_culvert | culvert.c | 14 (mitered culvert slope term) | yes | yes | yes |
| 07 | f16_grate | inlet.c | 16 (negative grate splash-over factor) | yes | yes | yes |
| 08 | f17_pid | routing.c | 17 (PID uses the routing step) | yes | yes | yes |
| 09 | f18_weir | link.c | 18 (end-contraction / submergence exponent) | yes | yes | yes |
| 10 | f19_orifice | link.c | 19 (side orifice partial-submergence) | yes | yes | yes |
| 11 | f23_rdiimonth | rdii.c | 23 (RDII month of the rain period) | yes | yes | yes |
| 12 | f28_kwcap | kinwave.c | 28 (kinematic wave capacity counted twice) | yes | yes | yes |
| 13 | f29_snowplow | snow.c | 29 (plowed snow scaled by area fractions only) | yes | yes | yes, with `j` renamed `subcatchIndex` |
| 14 | f31_saginlet | inlet.c | 31 (on-sag inlet under dynamic wave) | yes | yes | yes |
| 15 | f32_pump3dqdh | link.c | 32 (rising Type 3 pump curve, negative dq/dh) | yes | yes | yes |
| 16 | f33_swale | lidproc.c | 33 (swale outflow not tied to storage change) | yes | yes | yes |
| 17 | f34_hsgw | gwater.c | 34 (hotstart loses groundwater inflow) | yes | yes | yes |
| 18 | f35_ellipse | xsect.c | 35 = USEPA #144 (custom ellipse area) | yes | yes | already fixed there |
| 19 | f36_cn206 | infil.c | 36 = USEPA #206 (CN inter-event time) | yes | yes | yes |
| 20 | i140_hotstart | hotstart.c | USEPA #140 (develop's own fix) | yes | already fixed there | already fixed there |
| 21 | i242_capturepond | dynwave.c | USEPA #242 (the issue's suggested fix) | yes | yes | yes |

**The slot patch is out of the default series.** On the USEPA #247 deck (SLOT with
VARIABLE_STEP 0.75) it turns a −22.657% routing error into +27.649%, and it already made
routing continuity slightly worse on several slot decks. It stays in `patches/experimental/`
as a record of finding 5's test; `apply_and_test.sh` applies only the 20 numbered patches
in `patches/`.

Findings without a patch here either have no single-line cause (for example the dynamic
wave loop-order findings), were fixed only as experiments (finding 34's carried
`oldSurfArea` needs a hotstart format change), or are reports, not engine changes.

## Combined engine (20 patches) on the 288 small corpus models

All 20 patches on 5.2.4 (`apply_and_test.sh`): 101 of 288 models change, exactly the union of
the models that each fix changes alone. Of those, 96 are changed by one fix only, and for
every one of them the combined engine's binary `.out` is byte-identical to that single fix's
`.out`: the fixes do not interact. The other 5 are touched by two fixes:

| Model | Stock | Fix A | Fix B | Combined |
|---|---|---|---|---|
| extran7_type3_high_pump_rate | −220.034% | pumps −0.078% | pump3 dq/dh −0.106% | −0.075% |
| exam1 | −0.053% | pumps −0.054% | pump3 dq/dh +0.005% | +0.005% |
| lid_multi_lids_one_subcatch (runoff) | −3.203% | Green-Ampt −3.203% | swale −0.134% | −0.134% |
| w_wo_GR_2Subcatchments (runoff) | −0.053% | evap −0.031% | Green-Ampt −0.053% | −0.031% |
| extran7_rules | +0.026% | pumps +0.025% | pump3 dq/dh +0.026% | +0.024% |

(flow routing continuity unless marked runoff; the full list is in `corpus_combined.tsv`).

The 21-patch series with the slot patch gave the same picture (113 changes, all the union, the single-fix ones byte-identical) on 5.2.4 and on `develop`. On `bug_fixes` it builds and runs
(after the two hand edits above), but that branch's own washoff regression changes every
water-quality result, so its corpus comparison is against `bug_fixes` stock only.

Spot checks of the combined 5.2.4 engine: the 2.0 m custom ellipse carries 6.16 m3/s
(stock 4.44), the CN 90 second storm infiltrates 28.22 mm (stock 0.00), and the hotstart
restart at a 15-minute step loses 0.00 m3 (stock 43.29).
