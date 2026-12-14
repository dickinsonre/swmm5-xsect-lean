# Test fixes as a patch series

Each test fix from this work as a unified diff against EPA SWMM 5.2.4 (`src/solver`, tag
v5.2.4), applied in order with `patch -p1`. Instrumentation and probes are left out; the
diffs carry only the change to the engine.

| # | Patch | File | Finding / USEPA issue | Applies to 5.2.4 | develop | bug_fixes |
|---|---|---|---|---|---|---|
| 01 | f05_slot | dwflow.c | 5 (slot area in momentum; cf. USEPA #231) | yes | yes | 3 of 4 hunks; 4th by hand |
| (02) | f06_pumps, experimental | dynwave.c | 6 (pumps share a wet well's water) | yes | yes | yes |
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
| 22 | f37_pump1empty | dynwave.c | 37 (Type 1 pump on a junction with no full volume is never limited) | yes | yes | yes |
| 23 | f38_startvolume | dwflow.c, flowrout.c | 38 (starting conduit volume booked differently from the solver) | yes | yes | yes |
| 24 | f06b_pumpcaps | dynwave.c | 6, conserving part (pump caps subtract what already leaves the wet well) | yes | yes | yes |
| 25 | f39_num09 | dynwave.c | 39 = Caleb Buahin's NUM-09 (outlet-only junction frozen); his fix, ported | yes | yes | by hand: bug_fixes exempts storage units only |
| 26 | rv_io34 | controls.c | Caleb Buahin's IO-34 (rule settings outside their range); his fix, ported | yes | yes | by hand: still present |

**Two patches are out of the default series** (`patches/experimental/`):

- **Pumps (finding 6).** In the wider corpus run it made 6 models worse; all are now explained
  (engine/corpus/WIDER.md, third pass): one is noise (TRANSALL, which stock itself moves by
  29 points with a 1% step change), two had stock creating water at an empty wet well
  (finding 37), two are a deck at 99.98% non-convergence, and one (LONGDA3, +3.1 points) is a
  real small cost: pumped volumes match stock within 1% but the pumps start more often. 19 of
  its 23 corpus gains turned out to be finding 37, which patch 22 fixes on its own. On top of
  the series its remaining gains split into two faults: the pump caps ignore what already
  leaves the wet well (patch 24 fixes this, conserving water but keeping the order
  dependence) and pump settings outside 0 to 1 (Caleb's IO-34, not patched here). Its
  only remaining real cost is LONGDA3's junction cap, so the proportional rule stays here.

- **Outfall-end booking (finding 40, 27).** Books the change in the water a conduit holds at its
  outfall end as flow through the outfall. It changes no hydraulic result, only the continuity
  table and the system series of external inflow, lateral inflow and outfall flow, so it is a
  bookkeeping choice. 315 models with stage outfalls: 94 change, 8 better, none worse; a random
  150 others: 48 change, 6 better, 1 worse (174_Nodes, +0.54 points, noise ±0.23).

**Back in the series after the regressions were traced** (engine/corpus/WIDER.md):

- **Swale (16):** the regressions came from two faults in the test patch (an unset work array
  and a double-counted rim overflow), both fixed.
- **Green-Ampt (04):** its only regression is one deck, in three folders, whose routing error
  is noise: stock goes from −0.077% to +6.014% when the routing step changes by 1%, and 5.6% of
  its steps do not converge. Across 242 Green-Ampt models it changes 40, by a median of 0.001
  points of runoff continuity.
- **Slot (01):** on the 52 SLOT models it changes 42, 11 errors better, 2 worse. The 2 are
  extran3_noInflow decks that start with every node 6 ft deep. initLinkDepths clamps the
  starting conduit depths at the crown, so the slot holds water that was never booked; the
  integrated slot area holds a little more of it (−25.283% → −26.346%; with EXTRAN the same
  start gives −23.759%, and started below the crowns both engines give −7.883%). On the
  USEPA #247 deck neither engine converges (84% of steps), and a 1% step change moves stock
  from −22.657% to −32.492%.

`apply_and_test.sh` applies the 25 numbered patches in `patches/`.

Findings without a patch here either have no single-line cause (for example the dynamic
wave loop-order findings), were fixed only as experiments (finding 34's carried
`oldSurfArea` needs a hotstart format change), or are reports, not engine changes.

## Combined engine (25 patches)

On the 3,052 further models of the wider run (all under 200 KB), counted as route and runoff
continuity errors that move toward or away from zero by more than half a point:

- the 17 earlier patches: 16 better, none worse (the commit before this one said 19; that
  count was wrong);
- the corrected swale fix (16): 3 more better, none worse;
- finding 37 (22): 65 more better, 2 worse, and both of those are decks where stock pumps
  6.463 MG out of a wet well that receives no water and so hides a separate loss
  (SWANWET2_v2.2 −4.397% → +13.277%, WINDSOR1 −12.033% → +21.700%).
- the slot fix (01): 11 more better, none worse;
- the Green-Ampt fix (04): none better, 3 worse, all one noisy deck in three folders.

- finding 38 (23): 66 more better, 5 worse (Master_Extran_RTC and EXAM2_WITH_TIDE in two
  folders, TIA in two versions), each a loss that stock's start-up water creation had hidden.

- patch 24 (finding 6's conserving part): 8 more better, 2 worse (air_release_valve in two
  folders, a deck at 99.98% non-convergence that creates water under every engine).

- patches 25 and 26 (NUM-09 and IO-34): on the 188 dynamic wave models with outlets or control
  rules, 7 better and none worse (EPA High_Low_Flow +5.848% → −0.751%).

In all, 169 better and 12 worse in the wider run with 23 patches, each explained; patches 25 and
26 add 7 better on the models they can touch. In the first 288 models finding 38 makes 9
better and 1 worse, and it clears the slot fix's two extran3_noInflow regressions
(−26.346% → −1.766%).

On the first 288 corpus models the 17 earlier patches change 25 (`corpus_combined.tsv`).
An earlier 21-patch run on the
288 models showed that the changes are exactly the union of the single fixes' changes, each
byte-identical where only one fix applies.

The series applies to `develop` unchanged and to `bug_fixes` with one hand edit (`j` renamed
`subcatchIndex` in snow.c); there #144 and #140 are already fixed.

Spot checks of the combined 5.2.4 engine: the 2.0 m custom ellipse carries 6.16 m3/s
(stock 4.44), the CN 90 second storm infiltrates 28.22 mm (stock 0.00), and the hotstart
restart at a 15-minute step loses 0.00 m3 (stock 43.29).
