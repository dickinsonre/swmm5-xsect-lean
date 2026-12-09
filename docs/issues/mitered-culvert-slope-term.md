# Mitered culvert inlets use -7.0*S where HDS-5 gives +0.7S

<!-- Title for GitHub: Mitered culvert inlets (codes 5, 37, 46) use a slope term of -7.0*S; HDS-5 gives +0.7S. Paste everything below this line as the issue body. -->

**Where:** `src/solver/culvert.c`, `culvert_getInflow`, v5.2.4 lines 204-211 (the same on `develop` at commit 07c371f, checked 9 Dec 2026):

```c
    // --- slope correction factor (-7 for mitered inlets, 0.5 for others)
    switch (code)
    {
    case 5:
    case 37:
    case 46: culvert.scf = -7.0 * Conduit[k].slope; break;
    default: culvert.scf = 0.5 * Conduit[k].slope;
    }
```

**What HDS-5 says:** FHWA HDS-5 (3rd ed., Appendix A) writes the inlet-control equations with a slope term of `-0.5S`, "use +0.7S instead of -0.5S for mitered inlets". SWMM subtracts `scf` (`arg = (h/D - Y + scf)/c`, `hPlus = h/D + scf`), so `scf = 0.5S` matches the general case and the mitered case should be `scf = -0.7S`. The code has `-7.0S`, ten times that.

**Effect:** for the same flow, a mitered culvert needs `6.3 × S × D` more headwater than HDS-5 (submerged and Form 1 unsubmerged equations, and the transition limit `y2`).

**Hand check against the compiled 5.2.4 engine** (0.9 m barrel, 30 m, slope 2%, inflow ramped through 1.5 m³/s, `Q/(A D^0.5)` = 4.50, submerged):

| Code | Inlet | HDS-5 by hand | SWMM's term by hand | Engine, stock | Engine, `-0.7` |
|---|---|---|---|---|---|
| 1 | circular concrete, square edge (control) | 1.320 m | 1.320 m | 1.320 m | 1.320 m |
| 5 | circular CMP, mitered | 1.532 m | 1.645 m | 1.646 m | 1.532 m |
| 37 | pipe-arch CMP, mitered | 1.532 m | 1.645 m | 1.646 m | 1.532 m |
| 46 | arch CMP, mitered | 1.550 m | 1.664 m | 1.664 m | 1.551 m |

At 0.5% and 5% slope the stock excess is 0.028 m and 0.284 m, equal to `6.3 S D`.

**Suggested change:** `case 46: culvert.scf = -0.7 * Conduit[k].slope; break;` and the comment to "-0.7 for mitered inlets". Non-mitered codes are unaffected (byte-identical output).

**Reproduce:** `sh engine/culvert/run.sh <swmm>/src/solver` and `python3 engine/culvert/handcheck.py` in https://github.com/dickinsonre/swmm5-xsect-lean (branch `stage1-dynwave-order-independence`). Build flags: `-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0`.

AI use: this analysis, the Lean proof and the test decks were produced with Claude (Anthropic); Bob Dickinson is responsible for what is published.
