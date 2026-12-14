# Dynamic wave: a conduit's starting volume is booked differently from the way the solver books it, so the first step creates water

<!-- Title for GitHub: [BUG] DYNWAVE initial conduit volume uses the area at the mean end depth (capped at the crown), but dwflow books the mean of the end areas, so a run that starts with water in sloped or surcharged pipes creates water on the first step. Paste everything below this line as the issue body. -->

**Where:** `src/solver/flowrout.c`, `initLinkDepths` (v5.2.4 lines 409-418) and `initLinks` (492-500), against `src/solver/dwflow.c` (288-291), the same on `develop`:

```c
/* initLinkDepths */
            y1 = MIN(y1, Link[i].xsect.yFull);
            ...
            y = 0.5 * (y1 + y2);
/* initLinks */
            Conduit[k].a1 = xsect_getAofY(&Link[i].xsect, Link[i].newDepth);
                Link[i].newVolume = Conduit[k].a1 * link_getLength(i) *
                                    Conduit[k].barrels;
/* dwflow_execute, every step after */
    aMid = (a1 + a2) / 2.0;
    Link[j].newVolume = aMid * link_getLength(j) * barrels;
```

**What happens:** start-up books the area at the mean of the end depths; every step after books the mean of the end areas, and above the crown under SLOT it includes the slot. The two agree only for a level pipe below the crown. Otherwise the first step finds water that was never booked.

**Engine results** (water at rest: two 0.6 m pipes, outfall held at the water level, no inflow, SI):

| Case | Stock | Start-up booked as dwflow books it |
|---|---|---|
| level pipes, started 2.0 m deep, EXTRAN | 0.000% | 0.000% |
| pipes dropping 0.5 m, started 1.0 m deep, EXTRAN | −2.629% | 0.000% |
| level pipes, started 2.0 m deep, SLOT | −2.971% | 0.000% |
| OWA EXAM2 with a fixed-stage outfall | −99.965% | 0.000% |

On every model checked, the corrected starting volume equals what the solver books after one routing step (EXAM2 with a tidal outfall: 432,001 against 431,996 ft³; stock books 216,001). In a corpus run of 434 models whose starting volume changes, 75 continuity errors move toward zero by more than half a point and 6 move away; in each of those 6, stock's start-up creation had been hiding a separate loss. OpenSWMM 6 alpha.4 gives the same −2.629% and −99.965%.

**Suggested change:** book the starting volume in `initLinks` with `dwflow_execute`'s own formula (end depths from the node heads, `getArea` with the slot width, mean of the end areas times the length), for conduits started from node depths under dynamic wave. A patch is in `patches/23-f38_startvolume.patch`.

**Reproduce:** `sh engine/start/run.sh <swmm>/src/solver` in https://github.com/dickinsonre/swmm5-xsect-lean.

AI use: this analysis, the Lean proof and the test decks were produced with Claude (Anthropic); Bob Dickinson is responsible for what is published.
