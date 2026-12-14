# LID: a vegetative swale's outflow is not tied to its storage change, so a long runoff step creates runoff

<!-- Title for GitHub: [BUG] VEG_SWALE outflow from swaleFluxRates is not limited by the swale's water balance; at 5 to 30 minute wet steps the swale puts out several times the rain (runoff continuity -200% to -630%). Paste everything below this line as the issue body. -->

**Where:** `src/solver/lidproc.c`, `swaleFluxRates` (v5.2.4 lines 1125-1165) and `lidproc_getOutflow` (314-321), the same on `develop`:

```c
            //... use Manning Eqn. to find outflow rate in cfs
            SurfaceOutflow = theLidProc->surface.alpha * flowArea *
                             pow(hydRadius, 2./3.);
        }
    }

    //... net flux rate (dV/dt) in cfs
    dVdT = surfInflow - SurfaceEvap - StorageExfil - SurfaceOutflow;
```

**What happens:** the swale's outflow is Manning's equation at the depth the step ends with, and nothing ties it to how much the swale stored or received during the step. At a 1 minute wet step the two agree. At 5 minutes and longer the swale reports outflow it never had.

**Engine results** (SI swale deck, 50 mm of rain, side slope 1):

| Wet step | Runoff continuity, stock | Outflow kept within the step's balance | Surface runoff, stock / fixed (mm of 50 mm rain) |
|---|---|---|---|
| 1 min | 0.000% | 0.000% | 24.322 / 24.322 |
| 5 min | −203.249% | −0.052% | 125.956 / 24.359 |
| 15 min | −521.504% | −0.763% | 285.045 / 24.676 |
| 30 min | −634.340% | −0.711% | 341.449 / 24.635 |

Side slopes 4 and 8 behave the same. In the corpus: EPA's LID_SI_Units example −693.056% → −17.964%, LID/lid2_vs_steep_slope −946.807% → −0.193%; on the 26 swale models of a 3,052-model run, 3 errors move toward zero and none away.

**Suggested change:** save the swale volume at the start of the step; after the solve, set the outflow to the step's balance (inflow − evaporation − exfiltration − storage change), never below zero, and clip the depth at the rim, since that outflow already holds any water above it (otherwise `getSurfaceOverflowRate` counts it again). A patch is in `patches/16-f33_swale.patch`.

**Reproduce:** `sh engine/swale/run.sh <swmm>/src/solver` in https://github.com/dickinsonre/swmm5-xsect-lean.

AI use: this analysis, the Lean proof and the test decks were produced with Claude (Anthropic); Bob Dickinson is responsible for what is published.
