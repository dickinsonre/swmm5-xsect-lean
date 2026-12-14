# Dynamic wave: pump caps ignore water already leaving the wet well, so two pumps can pump twice the inflow

<!-- Title for GitHub: [BUG] DYNWAVE getModPumpFlow limits a pump to inflow + stored volume without subtracting the node's other outflows; two pumps on one wet well pump up to twice the inflow. Paste everything below this line as the issue body. -->

**Where:** `src/solver/dynwave.c`, `getModPumpFlow`, v5.2.4 lines 478 and 496 (the same on `develop`):

```c
    if ( Node[j].type == STORAGE ) return node_getMaxOutflow(j, q, dt);
...
         if ( y <= 0.0 ) return Node[j].inflow;
```

**What happens:** a pump on a storage node is limited to inflow + stored volume / dt, and a Type 2-4 pump on a junction that would run dry is handed the junction's whole inflow. Neither subtracts `Node[j].outflow`, the water already leaving the well this step (conduits, pumps handled earlier, losses). With two pumps on one wet well each can take all of it.

**Engine results** (pumps sharing a wet well, inflow 0.02 → 0.10 → 0.01 m³/s, SI):

| Case | Stock | `Node[j].outflow` subtracted in both places |
|---|---|---|
| two pumps, junction wet well | −99.951% (1,600.8 m³ out of 800.4 m³ in) | −0.008% |
| three pumps, junction | −199.895% | −0.036% |
| two pumps, storage wet well | −55.690% | −0.008% |
| one pump, junction (control) | −0.011% | −0.011% |

In a corpus of 393 dynamic wave models with a pump on a storage node the change alters 25 (8 continuity errors better, for example vsp_pump_si_units −11.528% → +0.245%; 2 worse, both a deck at 99.98% non-convergence). On 81 models with Type 2-4 pumps on junctions it alters 4, by 0.001 points. Each pump's share still depends on link order; a proportional rule that removes the order dependence is in `patches/experimental/02-f06_pumps.patch`. OpenSWMM 6 alpha.4 gives −11.528% on vsp_pump_si_units.

**Suggested change:**

```c
    if ( Node[j].type == STORAGE )
        return MAX(0.0, MIN(q, Node[j].inflow - Node[j].outflow +
                               Node[j].oldVolume / dt));
...
         if ( y <= 0.0 ) return MAX(0.0, Node[j].inflow - Node[j].outflow);
```

**Reproduce:** `engine/pumps/caps_results.txt` and `sh engine/pumps/run.sh <swmm>/src/solver` in https://github.com/dickinsonre/swmm5-xsect-lean.

AI use: this analysis, the Lean proof and the test decks were produced with Claude (Anthropic); Bob Dickinson is responsible for what is published.
