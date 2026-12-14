---
title: "A SWMM5 pump that pumps water out of an empty wet well"
---

# swmm5.org post (draft)

## A SWMM5 pump that pumps water out of an empty wet well

A Type 1 pump in EPA SWMM 5.2.4 can pump water that never reached its wet well. Put the pump on a junction with a maximum depth of 0, give the junction no inflow at all, and the pump still runs at its curve rate for the whole simulation. In my SI test deck it pumped 2.160 million liters out of nothing in six hours.

The cause is one test in node.c. Under dynamic wave, getModPumpFlow (dynwave.c, line 486) hands a Type 1 pump to node_getMaxOutflow, and that function only limits nodes that have a full volume:

```c
double node_getMaxOutflow(int j, double q, double tStep)
{
    double qMax;
    if ( Node[j].fullVolume > 0.0 )
    {
        qMax = Node[j].inflow + Node[j].oldVolume / tStep;
        if ( q > qMax ) q = qMax;
    }
    return MAX(0.0, q);
}
```

A junction with a maximum depth of 0 and no conduit to raise it has a full volume of 0. The cap is skipped. The pump reads its curve at zero volume and keeps going.

### How big is it?

Three runs of the same SI deck (Type 1 curve from 0.05 to 0.10 m³/s, 6 hours, 10 second routing step):

| Wet well | Inflow | Stock 5.2.4 | Cap applied whatever the full volume |
|---|---|---|---|
| maximum depth 0 | none | 2.160 ML pumped | 0.000 ML |
| maximum depth 0 | 0.02 m³/s | −400.510% continuity | −0.176% |
| maximum depth 2 m | 0.02 m³/s | −0.176% | −0.176% |

The 2 m well is the control. It has a full volume, so stock and fixed agree to the last digit.

### Where it shows up

XPSWMM imports. A wet well that was a point in XP often arrives in SWMM5 as a junction with a maximum depth of 0. I ran the 190 dynamic wave models in my 1729 corpus that have a Type 1 pump on a junction. The one-line fix changes 68 of them, and 65 continuity errors move toward zero by more than half a point. XPSWMM/2E-v1 goes from −23.602% to −0.555%. XPSWMM/1019 goes from −26.648% to −1.296%.

Two models get worse, and they are the instructive ones. In SWANWET2 and WINDSOR1 stock pumps 10 cfs for 100% of the run, 6.463 million gallons, from wet wells whose total inflow is zero. That created water was hiding a separate loss somewhere else in those decks. Take away the pump's free water and the other fault shows. A continuity error near zero is not proof a model is right. Sometimes it is two errors cancelling.

### The fix

Apply the same cap in getModPumpFlow without the full volume test:

```c
      case TYPE1_PUMP:
        return MAX(0.0, MIN(q, Node[j].inflow + Node[j].oldVolume / dt));
```

It gives the stock flow whenever the junction has a full volume. I left node_getMaxOutflow itself alone, because under kinematic wave it also limits every conduit, and that is a bigger change than this bug needs.

Caleb Buahin's OpenSWMM 6 (6.0.0-alpha.4) already gets this right. The same deck gives −0.176% there, the same as the fixed SWMM5.

### How I found it

I was not looking for it. I was tracing why a different pump fix (two pumps sharing one wet well) made six corpus models worse. Two of the six were these XPSWMM decks, and when I compared pumped volume against wet well inflow, the pump was taking 6.463 MG out of a well that received none. Then it turned out 19 of that other fix's 23 corpus gains were really this one-line fault.

That is the lesson I keep relearning after 50 years of SWMM. Run the whole corpus, then chase every model that gets worse. The regressions teach more than the improvements.

### Try it

- The SI deck, the patch and the Lean proof: github.com/dickinsonre/swmm5-xsect-lean (engine/pump1, patches/22-f37_pump1empty.patch, SwmmDynwave/Pump1Empty.lean)
- Stock 5.2.4 and the patched engine side by side in your browser: wasm/swmm524-stock-vs-fixed.html in the same repository
- The other 37 findings, with their code and decks: docs/findings/SWMM5 Lean Findings.docx

*AI use: Claude (Anthropic) found and traced this fault, wrote the test deck, the Lean proof, the patch and the corpus runs, and drafted this post. I chose the work, checked the results and edited the text. Bob is responsible for what is published.*

---

# LinkedIn post (draft)

A Type 1 pump in EPA SWMM 5.2.4 can pump water out of an empty wet well.

Put it on a junction with a maximum depth of 0. Give that junction no inflow. The pump still runs at its curve rate all day. My SI test deck: 2.160 million liters pumped from nothing in 6 hours.

The cause is one test in node.c. node_getMaxOutflow only limits nodes with fullVolume > 0. A zero-depth junction has none, so the cap is skipped.

The one-line fix changes 68 of the 190 models in my corpus that have this pump setup. 65 continuity errors move toward zero. XPSWMM/2E-v1: −23.6% to −0.6%.

Two get worse. In both, stock was pumping 6.463 million gallons from a well that received none, and that free water was hiding a different loss. A continuity error near zero can be two errors cancelling.

OpenSWMM 6 already gets it right.

Deck, patch, Lean proof and a browser version of both engines: github.com/dickinsonre/swmm5-xsect-lean

#SWMM #stormwater #hydraulics #OpenSWMM

*AI use: drafted with Claude (Anthropic), which also found the fault and ran the tests. Bob is responsible for what is published.*
