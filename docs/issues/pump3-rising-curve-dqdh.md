# A Type 3 pump curve that rises with head gives a negative dq/dh and a -220% continuity error

<!-- Title for GitHub: [BUG] Type 3 pump: a curve rising with head makes the pump's dq/dh negative and can turn a surcharged node's sum of dq/dh negative (continuity -220% in an OWA test deck). Paste everything below this line as the issue body. -->

**Where:** `src/solver/link.c`, `link_getInflow` for pumps, v5.2.4 lines 1595-1607 (the same on `develop` at commit 07c371f):

```c
      case PUMP3_CURVE:
      ...
          qIn = table_lookup(&Curve[m], head) / UCF(FLOW);

          // --- compute dQ/dh (slope of pump curve) and
          //     reverse sign since flow decreases with increasing head
          Link[j].dqdh = -table_getSlope(&Curve[m], head) *
              UCF(LENGTH) / UCF(FLOW) / s;
```

`dynwave.c` `updateNodeFlows` then adds this `dqdh` to `sumdqdh` at both end nodes.

**What happens:** the code assumes that flow falls as head rises. Nothing in the input checks enforces that, so a Type 3 curve that rises with head is accepted, and its `dqdh` is negative. At a surcharged node the depth step is the net inflow divided by `sumdqdh`. If the negative pump term outweighs the conduits, the sum goes negative and the step goes the wrong way: more inflow lowers the head.

**Engine result:** the OWA EXTRAN test deck `extran7_type3_high_pump_rate.inp` has one Type 3 pump. Its curve rises from 211 cfs at 8 ft to 811 cfs at 100 ft, and the pump discharges to junction 15009.

| | Flow routing continuity | External outflow (acre-ft) | Flooding (acre-ft) |
|---|---|---|---|
| Stock 5.2.4 | −220.034% | 98.843 | 0.146 |
| Pump `dqdh` not allowed below 0 | −0.106% | 33.419 | 0.000 |

External inflow is 33.470 acre-ft. At node 15009 the conduits give `dqdh` of 2.116 and 2.497 ft²/s, and the pump gives −11.765. The sum is negative in 1,436 of the 1,439 routing steps.

On 288 small models (the OWA EXTRAN and ROUTING decks, plus pump, orifice and LID decks), the same one-line test change altered three outputs: this deck, exam1 (−0.053 → 0.005%) and extran7_rules (unchanged at three decimals). Six of the 288 have a Type 3 curve that rises with head.

**Suggested change:** either reject (or warn about) a Type 3 or Type 5 curve whose flow rises with head, or keep its term out of the node sum:

```c
          Link[j].dqdh = -table_getSlope(&Curve[m], head) *
              UCF(LENGTH) / UCF(FLOW) / s;
          if ( Link[j].dqdh < 0.0 ) Link[j].dqdh = 0.0;
```

**Reproduce:** `sh engine/corpus/run.sh <swmm>/src/solver <1729 corpus> /tmp/corp` in https://github.com/dickinsonre/swmm5-xsect-lean (branch `stage1-dynwave-order-independence`); the deck is in https://github.com/SWMMBobSWMM6/1729-SWMM5-Models-2030 under `OWA_EXTRAN`.

AI use: this analysis, the Lean statement and the test runs were produced with Claude (Anthropic); Bob Dickinson is responsible for what is published.
