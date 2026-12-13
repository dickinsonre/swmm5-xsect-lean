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
run fails, and **19 continuity errors move toward zero by half a point or more, none away
from it**. On the first 288 models the 17-fix engine changes 25.

Several of the decks it improves come from the OpenSWMM code review folder
(`OpenSWMM_Code_Review_2026`), where Caleb Buahin's review had already named the same
faults: CON-06 snow plowing (finding 29), NUM-32 evaporation and infiltration on the same
water (finding 8), NUM-18 kinematic wave capping (finding 28), NUM-53 rule step (finding 17),
CON-17 custom ellipse (finding 35 / USEPA #144).

AI use: Claude (Anthropic) ran the corpus, traced the regressions and wrote this summary.
Bob Dickinson is responsible for what is published.
