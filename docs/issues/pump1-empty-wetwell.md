# Dynamic wave: a Type 1 pump on a junction with no full volume is never limited, so it pumps water out of an empty wet well

<!-- Title for GitHub: [BUG] DYNWAVE Type 1 pump on a zero-depth junction is not limited by node_getMaxOutflow and pumps its curve rate with no inflow. Paste everything below this line as the issue body. -->

**Where:** `src/solver/dynwave.c`, `getModPumpFlow`, v5.2.4 lines 483-486, and `src/solver/node.c`, `node_getMaxOutflow`, lines 427-433 (the same on `develop`):

```c
      // --- for Type1 pump, a volume is computed for inlet node,
      //     so make sure it doesn't go negative
      case TYPE1_PUMP:
        return node_getMaxOutflow(j, q, dt);
...
    double qMax;
    if ( Node[j].fullVolume > 0.0 )
    {
        qMax = Node[j].inflow + Node[j].oldVolume / tStep;
        if ( q > qMax ) q = qMax;
    }
    return MAX(0.0, q);
```

**What happens:** a junction with a maximum depth of 0 and no conduit to raise it has no full volume, so the cap is skipped and the pump runs at its curve rate whatever reaches the well. The water it pumps is created. XPSWMM imports often have such wet wells.

**Engine results** (Type 1 pump, curve 0.05 to 0.10 m³/s, 6 h, 10 s step, SI):

| Wet well | Inflow | Stock | Cap applied whatever the full volume |
|---|---|---|---|
| maximum depth 0 | none | pumps 2.160 ML from nothing | 0.000 ML |
| maximum depth 0 | 0.02 m³/s | routing continuity −400.510% | −0.176% |
| maximum depth 2 m (control) | 0.02 m³/s | −0.176% | −0.176% |

In a corpus of 190 dynamic wave models with a Type 1 pump on a junction, the change alters 68 and moves 65 continuity errors toward zero by more than half a point (for example −23.602% → −0.555%). OpenSWMM 6 alpha.4 already limits the pump (−0.176% on the second deck).

**Suggested change** (in `getModPumpFlow` only, since `node_getMaxOutflow` also limits conduits under kinematic wave):

```c
      case TYPE1_PUMP:
        return MAX(0.0, MIN(q, Node[j].inflow + Node[j].oldVolume / dt));
```

It gives the stock flow whenever the junction has a full volume.

**Reproduce:** `sh engine/pump1/run.sh <swmm>/src/solver` in https://github.com/dickinsonre/swmm5-xsect-lean.

AI use: this analysis, the Lean proof and the test decks were produced with Claude (Anthropic); Bob Dickinson is responsible for what is published.
