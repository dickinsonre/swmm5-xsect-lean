# The fixed engine on more of the corpus (December 2026)

Every `.inp` in 1729-SWMM5-Models-2030 under 200 KB that was not in the first 288-model run:
3,246 models (`wider_list.txt`), 1,788 of them XPSWMM imports. Limits, as asked, so nothing
very large runs: 60 s per stock run, 120 s per fixed run, and 41 models were dropped because
their stock `.rpt` or `.out` alone passed 100 MB or 300 MB (`wider_skipped_very_large.txt`).

Stock 5.2.4: 3,104 ran; 118 stopped on input errors, 16 hit the time limit, 6 crashed
(signal 11) and 2 aborted. 3,052 models were compared (`stream_pass.py` runs the fixed
engine, compares the binary `.out` files, then deletes them, so the disk stays small).

## First run: 20 fixes

458 of 3,052 models changed. 98 continuity errors moved toward zero by half a point or more,
many of them dramatic (XPSWMM pump models: −149,327% → 0.000%, −99,998% → 0.018%,
−33,233% → 0.000%). But 21 moved away from zero by half a point or more, and every one was
traced to a single fix (`wider_worse_attribution.txt`):

| Fix | Models made worse | Worst case |
|---|---|---|
| swale outflow (finding 33) | 11 | CON-19_swale: runoff +48.635% → −11,462.166% |
| pumps share a wet well (finding 6) | 6 | TRANSALL: routing −0.264% → −29.374% |
| Green-Ampt Newton step (finding 9) | 3 (one deck in three folders) | runoff47_sw5: routing −0.077% → +5.099% |
| swale fix combined with another fix (alone: −0.016%) | 1 | Exercise2_w_wo_SWALE: runoff −0.015% → −5.222% |

The findings themselves stand; these three test fixes are not general enough. They move to
`patches/experimental/`, beside the slot fix, which made the USEPA #247 deck worse.

## Second run: 17 fixes

The 458 models changed by the 20-fix engine were rerun with the 17 remaining fixes
(`wider_17fix_rerun.tsv`): 244 still change, 214 are back to byte-identical with stock, no
run fails, and **16 continuity errors move toward zero by more than half a point, none away
from it** (this page first said 19; a recount of `wider_17fix_rerun.tsv` gives 16). On the first 288 models the 17-fix engine changes 25.

Several of the decks it improves come from the OpenSWMM code review folder
(`OpenSWMM_Code_Review_2026`), where Caleb Buahin's review had already named the same
faults: CON-06 snow plowing (finding 29), NUM-32 evaporation and infiltration on the same
water (finding 8), NUM-18 kinematic wave capping (finding 28), NUM-53 rule step (finding 17),
CON-17 custom ellipse (finding 35 / USEPA #144).

## Third pass: the swale and pump regressions traced (14 December 2026)

**Swale (finding 33), fixed and back in the default series.** The regressions came from two
faults in the test patch, not from the finding:

1. It read the swale's starting volume from `xOld`, a local work array that
   `lidproc_getOutflow` never fills (stock copies the old levels into the global `Xold`),
   so the starting volume was whatever was on the stack. It happened to be right on the
   test decks and wrong on others. Now it reads `x` before the solve.
2. After the balance step the stock code still adds `getSurfaceOverflowRate`, which counts
   water above the swale's rim a second time. The balanced outflow already holds it, so the
   patch now clips the depth at the rim.

On the 26 swale models of this run the 18-patch engine (17 + the corrected swale fix) moves
3 runoff errors toward zero (EPA LID_SI_Units −693.056% → −17.964% in two folders,
CON-19_swale +48.635% → 0.000%) and none away; all 31 swale decks of both runs are in
`engine/swale/rework.tsv`. The corrected fix also does better on its own suite: −0.711% at
a 30-minute wet step, against −4.224% before (`engine/swale/results.txt`). Models without
a vegetative swale cannot change, so with 18 patches the wider total is **19 better, none
worse**; adding finding 37 (below) gives **84 better and 2 worse**, both explained.

**Pumps (finding 6), still experimental, every regression explained**
(`engine/pumps/rework.tsv`, `engine/pumps/noise_floor.tsv`):

| Deck | Stock | Fix | What happened |
|---|---|---|---|
| TRANSALL | −0.264% | −29.374% | Noise: 99.79% of stock's steps do not converge, and stock itself gives −29.393% with the routing step changed by 1% |
| SWANWET2_v2.2 | −4.397% | +13.277% | Stock pumps 10 cfs for 100% of the run (6.463 MG) from a wet well that receives no water; the fix pumps 0. Stock's created water hid a separate loss |
| WINDSOR1 | −12.033% | +21.700% | The same at pump HAWKDR: 6.463 MG from an empty well |
| LONGDA3 | 2.937% | 6.018% | Real but small: pumped volumes match stock within 1%, but pump 535 starts 10 times instead of 4 |
| air_release_valve (2 folders) | −84.200% | −89.415% | A deck where 99.98% of steps do not converge |

A shared-wet-well-only version removed the regressions and the gains with them: the gains
come from single-pump wells too. Using the node's booked volume as the wet well's water
fixed LONGDA3 but lost water in the finding 6 suite (imbalance 26.947 m3 on the three
small pumps), so the patch keeps depth × surface area for junctions.

**New: finding 37.** SWANWET2 and WINDSOR1 show a fault of their own: a Type 1 pump on a
junction with no full volume is never limited, because `node_getMaxOutflow` limits only
nodes with `fullVolume > 0`. It has its own SI deck, Lean statement and patch
(`engine/pump1`). On the 190 models in the corpus with a Type 1 pump on a junction, its
one-line fix changes 68: 65 better, 2 worse (SWANWET2 and WINDSOR1 themselves, where stopping
the created water uncovers the separate loss), 1 within half a point. 19 of the pump-sharing
fix's 23 gains are this fault. It is patch 22 in the default series.

## Fourth pass: Green-Ampt and slot traced, both back in the series (14 December 2026)

**Green-Ampt (finding 9).** Its only regression was Session15_runoff47_sw5 (three copies),
routing −0.077% → +5.099%. That is noise: 5.6% of the deck's steps do not converge, and
stock itself gives +6.014% when the routing step changes by 1% (the fix gives +6.015%).
Runoff continuity there moves from −4.347% to −4.345%. Across the 242 Green-Ampt models
under 200 KB (two long-term runs skipped as very large, `engine/greenampt/corpus_skipped_longterm.txt`)
the fix changes 40, by a median of 0.001 points of runoff continuity and at most 0.013.
Finding 9's own pond deck is where it matters: 24% less seepage on stock at a 10 s step.

**Slot (finding 5).** On the 52 SLOT models it changes 42: 11 errors better (Storage test
model +1.812% → −0.074% in five folders, PhantomStorage +3.028% → +0.414% in four,
CON-18 +5.769% → 0.000%, Storage units vs junctions +1.969% → +0.222%) and 2 worse, the two
extran3_noInflow decks (−25.283% → −26.346%, −6.354% → −7.492%). Those decks have no inflow
and start with every node 6 ft deep, above the 4 ft pipes. initLinkDepths clamps the
starting conduit depths at the crown,

    y1 = MIN(y1, Link[i].xsect.yFull);

so the starting volume leaves the slot out and the first steps fill it with water that was
never booked. The integrated slot area holds a little more. EXTRAN creates water from the same
start too (−23.759%), and started below the crowns both engines give −7.883%, so the starting
state is the fault. On the USEPA #247 deck neither engine converges on 84% of steps; stock
moves from −22.657% to −32.492% with a 1% step change. Several slot decks flood a little
more with the fix, as finding 5 expects: the slot stores water but no longer carries it.

**21 patches.** On the 82 models these two fixes touch, the combined engine's routing
continuity matches the single-fix runs within 0.001 (`wider_21fix_touched.tsv`). Wider
run totals: 95 better, 5 worse (SWANWET2, WINDSOR1, and the three copies of the noisy deck).
Only the pump-sharing fix stays experimental.

## Fifth pass: finding 38, the starting volume (14 December 2026)

The slot fix's two regressions led to a fault of their own. Under dynamic wave, start-up books a
conduit as the area at the mean of its end depths (capped at the crown); every step after books
the mean of the end areas (slot included under SLOT). Water at rest in sloped or surcharged
pipes creates water on the first step: −2.629% (EXTRAN, pipes dropping 0.5 m) and −2.971% (SLOT,
started above the crown) on `engine/start`'s SI deck, 0.000% with the fix.

A start-up-only probe found 436 corpus models whose starting volume changes; 2 are 1000-year runs,
skipped. Of the 434 run, 288 change: 75 errors better (66 in this run, 9 in the first 288), among
them EXAM2_WITH_Fixed_Stage −99.965% → 0.000% and Clocktime_Pump_Rules −7.737% → −0.673%; and 6
worse, 3 models in more than one folder. In each of those the fixed starting volume equals what
the solver books after one step, and stock's created water had hidden a loss: on EXAM2_WITH_TIDE
the mean of end areas spreads 8 ft of tide along a steep 4,500 ft channel, and that booked water
disappears as the tide falls. OpenSWMM 6 alpha.4 carries the fault under EXTRAN.

With patch 23 the slot fix's extran3_noInflow decks go from −26.346% to −1.766% and from −7.492%
to −1.030% (`wider_22fix_slot_check.tsv`). Wider run totals with 22 patches: 161 better, 10 worse,
each explained.

## Sixth pass: what is left of the pump-sharing fix (14 December 2026)

On top of the 22-patch series the proportional pump rule changes 18 of the 69 pump models it
touched before: 4 better, 4 worse. Its remaining gains come from two faults. getModPumpFlow caps
a pump on a storage node at inflow + stored volume / dt, and hands a Type 2-4 pump on a junction
that would run dry the junction's whole inflow; neither subtracts the water already leaving the
well. Patch 24 subtracts it. On 393 storage-well pump models it changes 25 (8 better, 2 worse,
both air_release_valve); on 81 junction-pump models it changes 4 by 0.001 points. The other gain
(two IO-34 decks) is pump settings outside 0 to 1, Caleb's IO-34. The proportional rule's only
remaining real cost is LONGDA3, from its junction cap, so it stays experimental; patch 24 keeps
water balanced but not order-independent.

Wider run totals with 23 patches: 169 better, 12 worse, each explained.

AI use: Claude (Anthropic) ran the corpus, traced the regressions and wrote this summary.
Bob Dickinson is responsible for what is published.
