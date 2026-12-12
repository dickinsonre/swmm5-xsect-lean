# bug_fixes / perf_imprv branch: no washoff for any land use with a buildup function

<!-- Title for GitHub: [BUG] bug_fixes branch (b91f310): landuse_getWashoffQual returns 0 whenever a buildup function exists, so no pollutant washes off. Paste everything below this line as the issue body. -->

**Where:** `src/solver/landuse.c`, `landuse_getWashoffQual`, on branches `bug_fixes` and `perf_imprv` (head b8863c2, 2025-04-10). Not on `develop` or in the 5.2.4 release.

v5.2.4:

```c
    // --- if buildup function exists but no current buildup, return 0
    if ( Landuse[i].buildupFunc[p].funcType != NO_BUILDUP && buildup == 0.0 )
        return 0.0;
```

`bug_fixes` (lines 632-634, changed in commit b91f310, 2025-03-03, "WIP API and bindings unit testing; cleaning up; docs, csv support"):

```c
    // --- if buildup function exists but no current buildup, return 0
    if ( Landuse[i].buildupFunc[p].funcType != NO_BUILDUP && buildup >= 0.0 )
        return 0.0;
```

Buildup is never negative, so the function now returns 0 for every land use that has a buildup function, and only EMC-style land uses with no buildup still wash off.

**Engine result** (SI deck: four subcatchments, one land use with TSS SAT buildup and EXP washoff):

| Build | Runoff Quality Continuity: Surface Runoff (kg) | Remaining Buildup (kg) |
|---|---|---|
| v5.2.4 | 681.685 | 627.723 |
| develop 07c371f | 681.685 | 627.723 |
| bug_fixes b8863c2 | 0.000 | 1038.209 |

A second deck (one subcatchment, POW buildup, EXP washoff) gives 2.327 kg of washoff on v5.2.4 and 0.000 kg on `bug_fixes`.

**Fix:** put back `buildup == 0.0` (or `buildup <= 0.0`).

**To reproduce:** `python3 engine/hotstart/hs_model.py wq.inp 1 3 NONE x`, then run `wq.inp` with an engine built from each branch, in https://github.com/dickinsonre/swmm5-xsect-lean (branch stage1-dynwave-order-independence). The branch comparison is in `engine/upstream/`.

AI use: Claude (Anthropic) built the branch engines, ran the comparison and wrote this text. Bob Dickinson is responsible for what is published.
