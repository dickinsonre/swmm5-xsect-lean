# A hotstart restart loses half a runoff step of groundwater inflow

<!-- Title for GitHub: [BUG] Hotstart: gwater_setState restores the groundwater flow into oldFlow only, so the first groundwater step overwrites it with 0 and the receiving node gets half the aquifer's outflow over the first runoff step. Paste everything below this line as the issue body. -->

**Where:** `src/solver/gwater.c`, v5.2.4 (the same on `develop` at commit 07c371f).

`gwater_setState` (line 452) puts the flow read from the hotstart file into `oldFlow` only:

```c
    gw->theta = x[0];
    gw->lowerDepth = x[1] - gw->bottomElev;
    gw->oldFlow = x[2];
```

`newFlow` stays at the 0 that `gwater_initState` gave it. The first call to `gwater_getGroundwater` after the restart then does (lines 585-586):

```c
    GW->oldFlow = GW->newFlow;
    GW->newFlow = GWFlow;
```

so the restored flow is replaced by 0. `addGroundwaterInflows` in `routing.c` (line 651) interpolates the node's inflow as `(1 - f)*oldFlow + f*newFlow`, so over the first runoff step after the restart the node's groundwater inflow ramps up from 0. The aquifer drains at the full rate; the node receives half of it. The shortfall is `q * runoff step / 2` at every restart.

**Engine result:** a small SI deck (CMS; four Horton subcatchments, one over an aquifer that drains to junction J3 at about 0.097 m3/s; dynamic wave; a pond with an orifice and a weir). Day 1 is run with `SAVE HOTSTART`, day 2 from that file, and day 2 is compared with one continuous two-day run.

| WET_STEP | Day-2 outfall volume, restart minus continuous | With the fix below |
|---|---|---|
| 1 min | -3.07 m3 of 36,427.5 | +0.46 m3 |
| 15 min | -43.29 m3 of 36,503.2 | 0.00 m3 |

0.097 m3/s x 900 s / 2 = 43.6 m3. At the default 1-hour DRY_STEP a dry-weather restart would lose about 175 m3 on this deck.

**Fix tested:** add one line to `gwater_setState`:

```c
    gw->oldFlow = x[2];
    gw->newFlow = x[2];
```

**A second, smaller restart difference** comes from `dynwave.c`: `Xnode[i].oldSurfArea`, the surface area a node had the last time it was not surcharged, is set to 0 in `dynwave_init` (line 140), is not saved in the hotstart file, and is used in the surcharged depth update near the crown (line 728). On the deck above it moves a surcharged junction by up to 12 mm when it leaves surcharge 6 hours after the restart; no water is lost. With the groundwater fix and `oldSurfArea` carried across the restart (we passed it through a side file to test this), the restarted run matches the continuous run to 1.2e-7 in every node and link result. Saving it properly would need a hotstart format change, so this part is offered only as a finding.

This may be what #153 saw (link flows not matching after a restart, not water-quality related); we could not open that issue's attachments to check.

**To reproduce:** `sh engine/hotstart/run.sh <swmm-5.2.4>/src/solver` in https://github.com/dickinsonre/swmm5-xsect-lean (branch stage1-dynwave-order-independence); the deck is written by `engine/hotstart/hs_model.py`.

AI use: Claude (Anthropic) traced the cause, wrote the test deck, the patched builds and this text. Bob Dickinson is responsible for what is published.
