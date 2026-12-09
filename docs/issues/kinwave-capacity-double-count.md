# Kinematic wave: a conduit above full flow passes its whole inflow on while the node also floods the excess

<!-- Title for GitHub: [BUG] KINWAVE conduit at capacity solves continuity with the uncapped inflow, so the excess is both flooded and routed (continuity about -2%). Paste everything below this line as the issue body. -->

**Where:** `src/solver/kinwave.c`, `kinwave_execute`, v5.2.4 lines 111-153 (the same on `develop` at commit 07c371f):

```c
    // --- use full area when inlet flow >= full flow
    if ( qin >= 1.0 ) ain = 1.0;
...
        C2   = C2 + (1.0 - WX) / WX * dq - qin;      // qin still uncapped here
...
        qout = Beta1 * xsect_getSofA(pXsect, aout*Afull);
        if ( qin > 1.0 ) qin = 1.0;                  // capped only after the solve
```

**What happens:** the conduit books an inflow of `Qfull` (`Conduit.q1`), and `flowrout.c` floods the rest at the upstream node. But the continuity equation was solved with the uncapped inflow. At a steady state its solution is `q2 = WX·qin + (1 − WX)·q1`, so the conduit sends on `WX·(qin − 1)·Qfull` more than it took in, while that same excess is reported as flooding.

**Engine results** (five KW conduits of different shapes, 200 m each, SI):

| Inflow peak | Flow routing continuity, stock | `qin` capped before the solve |
|---|---|---|
| 0.5 m³/s (no conduit full, control) | 0.226% | 0.226% |
| 0.8 m³/s (egg conduit at capacity) | −2.033% | 0.077% |
| 1.8 m³/s (first conduit at capacity) | −2.000% | −0.056% |

A per-conduit ledger at the 0.8 m³/s peak shows the egg conduit putting out 189 m³ more than it took in, while every other conduit is within 6 m³. At steady state the engine's normalised outflow is 1.0344. The formula gives 0.6 × 1.0575 + 0.4 = 1.0345.

**Suggested change:** `if ( qin >= 1.0 ) { ain = 1.0; qin = 1.0; }`

**Reproduce:** `sh engine/kinwave/run.sh <swmm>/src/solver` in https://github.com/dickinsonre/swmm5-xsect-lean (branch `stage1-dynwave-order-independence`).

AI use: this analysis, the Lean proof and the test decks were produced with Claude (Anthropic); Bob Dickinson is responsible for what is published.
