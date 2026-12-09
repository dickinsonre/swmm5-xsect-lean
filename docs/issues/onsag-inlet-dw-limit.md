# On-sag inlets under dynamic wave can capture more water than reaches them

<!-- Title for GitHub: [BUG] On-sag inlet capture is not limited to the available water under dynamic wave (continuity -37% to -45%). Paste everything below this line as the issue body. -->

**Where:** `src/solver/inlet.c`, `inlet_findCapturedFlows`, v5.2.4 lines 607-638 (the same on `develop` at commit 07c371f):

```c
        // --- find flow captured by on-sag inlet
        else
        {
            q = Node[j].inflow;
            inlet->flowCapture = getOnSagCapturedFlow(inlet, q, Node[j].newDepth);
        }
...
        // --- for on-sag placement under non-DW routing, captured flow
        //     is limited to inlet's share of bypass node's inflow plus
        //     any stored volume
        if (RouteModel != DW && getInletPlacement(inlet, j) == ON_SAG)
        {
            q = Node[j].newVolume / tStep;
            q += MAX(Node[j].inflow, 0.0);
            if (InletFlow[j] > q)
                inlet->flowCapture *= q / InletFlow[j];
        }
```

**What happens:** an on-sag inlet's capture comes from the HEC-22 weir/orifice equations at the bypass node's depth. Under dynamic wave the limit above is skipped. The capture is subtracted from the bypass node as negative lateral flow and added in full to the capture node. When it is more than the bypass node holds, that node's depth is clamped at zero and the difference is created.

**Engine results** (street conduit ramped to 1.0 m³/s into a sag, 1 s routing step, 2 h, SI):

| Inlet, street | Most captured, stock | Flow routing continuity, stock | With the limit also applied under DW |
|---|---|---|---|
| P_BAR-50 grate, two-sided street | 2.027 m³/s | −37.185% | −0.128% |
| Grate + curb, one-sided street | 2.903 m³/s | −44.685% | −0.103% |
| Curb opening, two-sided street | 0.870 m³/s | −2.380% | −0.110% |
| Same grate deck under KINWAVE (limit applies) | 0.274 m³/s | −0.016% | |
| Same grate deck, ALLOW_PONDING with 100 m² ponded area | 2.027 m³/s | −36.912% | |

On-grade inlets are limited by the approach flow and were clean in every design tried.

**Suggested change:** apply the limit under dynamic wave too. For a junction, the stored water under DW can be taken as depth × surface area:

```c
        if (getInletPlacement(inlet, j) == ON_SAG)
        {
            q = Node[j].newVolume / tStep;
            if (RouteModel == DW && Node[j].type != STORAGE)
                q = Node[j].newDepth * node_getSurfArea(j, Node[j].newDepth) / tStep;
            q += MAX(Node[j].inflow, 0.0);
            ...
```

**Reproduce:** `sh engine/inlets/run.sh <swmm>/src/solver` in https://github.com/dickinsonre/swmm5-xsect-lean (branch `stage1-dynwave-order-independence`); deck generator `engine/inlets/inlet2_model.py GRATE ON_SAG TWO`. Build flags: `-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0`.

AI use: this analysis, the Lean statement and the test decks were produced with Claude (Anthropic); Bob Dickinson is responsible for what is published.
