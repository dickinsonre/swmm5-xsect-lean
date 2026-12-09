# Snow plowed to another subcatchment is scaled by area fractions only, not by area

<!-- Title for GitHub: [BUG] snow_plowSnow: snow sent to another subcatchment ignores both subcatchments' areas, creating or losing snow. Paste everything below this line as the issue body. -->

**Where:** `src/solver/snow.c`, `snow_plowSnow`, v5.2.4 lines 436-446 (the same on `develop` at commit 07c371f):

```c
                if ( Subcatch[m].snowpack )
                {
                    f = Subcatch[m].snowpack->fArea[SNOW_PERV];
                } 
                else f = 0.0; 
                if ( f > 0.0 )
                {
                    f = snowpack->fArea[SNOW_PLOWABLE] / f;
                    Subcatch[m].snowpack->wsnow[SNOW_PERV] +=
                        Snowmelt[k].sfrac[4] * exc * f;
```

**What happens:**

- The volume that leaves is `sfrac · exc · fPlow_j · A_j`.
- The depth added to subcatchment m is `sfrac · exc · fPlow_j / fPerv_m`, so the volume that arrives is `sfrac · exc · fPlow_j · A_m`.

Snow is conserved only when the two subcatchments have the same area.

**Engine results** (four subcatchments, 20 days of snow and thaw, 0.3 of plowed snow sent to S3, SI):

| Case | Runoff continuity, stock | Moved as a volume |
|---|---|---|
| All subcatchments 5 ha | −0.005% | −0.005% |
| S3 at 20 ha | −1.331% (531 m³ created) | −0.004% |
| S3 at 20 ha, with ADC curves | −1.331% | −0.004% |

**Suggested change:**

```c
                    f = snowpack->fArea[SNOW_PLOWABLE] * (Subcatch[j].area - Subcatch[j].lidArea)
                        / (f * (Subcatch[m].area - Subcatch[m].lidArea));
```

**Related:** #211 (closed), where plowed snow sent to a storage subcatchment seemed not to be removed. That issue is about whether the transfer happens. This one is about its volume when the two subcatchments' areas differ.

**Reproduce:** `sh engine/snow/run.sh <swmm>/src/solver` in https://github.com/dickinsonre/swmm5-xsect-lean (branch `stage1-dynwave-order-independence`).

AI use: this analysis, the Lean proof and the test decks were produced with Claude (Anthropic); Bob Dickinson is responsible for what is published.
