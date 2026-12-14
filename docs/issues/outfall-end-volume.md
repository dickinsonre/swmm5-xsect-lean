# Dynamic wave: the water a conduit books at its outfall end moves with the outfall stage, and no flow is booked to match

<!-- Title for GitHub: [DISCUSSION] DYNWAVE books conduit volume as the mean of the end areas; at an outfall the downstream area follows the imposed stage, so a tide or stage curve creates or removes booked water with no flow (89% and −1,391% continuity errors on a one-conduit deck). Paste everything below this line as the issue body. Opened as a discussion, not a bug: the tested fix changes only the bookkeeping. -->

**Where:** `src/solver/dwflow.c`, `dwflow_execute` (v5.2.4 lines 288-291), the same on `develop`:

```c
    aMid = (a1 + a2) / 2.0;
    Link[j].newVolume = aMid * link_getLength(j) * barrels;
```

`a2` comes from the downstream node's depth. When that node is an outfall, its depth is set by the outfall type (TIDAL, TIMESERIES, FIXED, NORMAL, FREE), not by any node continuity. `massbal.c` counts the change in `Link[j].newVolume` as stored water, but nothing counts the matching flow.

**What happens:** when the outfall stage rises, half of the downstream end's area change times the conduit length appears in storage with no inflow. When it falls, that water leaves storage with no outflow. A junction between the conduit and the outfall removes most of the error, because the junction's continuity then covers the end.

**Engine results** (one 1000 m, 0.6 m-diameter conduit, no inflow at all, stage-series outfall, SI):

| Case | Stock 5.2.4 | Junction before the outfall |
|---|---|---|
| drop 10 m, stage 1.2 → 0.2 m | +89.378% | +2.089% |
| drop 10 m, stage 0.2 → 1.2 m | −1,390.757% | −6.602% |
| drop 0.1 m, stage 1.2 → 0.2 m | +43.761% | −0.899% |
| drop 0.1 m, stage 0.2 → 1.2 m | −72.276% | −0.475% |

In the first case the conduit carries no flow at any step, yet its booked water drops from 660 to 70 m³. OpenSWMM 6 alpha.4 gives the same +89.378% and +43.761%.

**One way to close it** (tested, not proposed as the only answer): each routing step, in `removeOutflows` under DYNWAVE, book ½ × (a2 − a2,old) × length × barrels for every conduit ending at an outfall, as outfall flow when the end loses water and as external inflow when it gains. Together with the start-up volume fix (separate issue), the steep cases close to +0.006% and −0.005%.

- 315 corpus models with tidal, time-series or fixed outfalls: 94 continuity errors change, 8 move toward zero by more than half a point, none move away. OWA EXAM2 with a tide goes from +12.089% to +0.692%.
- A random 150 other models: 48 change, 6 better, 1 worse (174_Nodes, +0.54 points; its own error moves 0.23 points when the routing step changes by 1%).
- No node, link or subcatchment result changes. Only the continuity table and the system series for external inflow, total lateral inflow and outfall flow change.

**Why this is a discussion:** with the booking, the system "outfall flow" no longer equals the sum of the flows into the outfall nodes. The alternative is to leave the numbers as they are and report the booked change at outfall ends as its own line in the continuity table. Either is a reporting choice for USEPA and the OpenSWMM team.

**Reproduce:** `sh engine/wedge/run.sh <swmm>/src/solver` in https://github.com/dickinsonre/swmm5-xsect-lean. The tested block is `patches/experimental/27-f40_outfallend.patch`; the step-by-step ledger is `engine/wedge/ledger_steep_falling.txt`.

AI use: this analysis, the Lean proof and the test decks were produced with Claude (Anthropic); Bob Dickinson is responsible for what is published.
