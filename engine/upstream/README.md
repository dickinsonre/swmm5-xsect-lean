# Was it fixed upstream? (USEPA/Stormwater-Management-Model, checked 12 December 2026)

Every branch of https://github.com/USEPA/Stormwater-Management-Model was fetched. The
latest release is still 5.2.4 (tag v5.2.4 = `master`, October 2023). Branches that touch
the engine:

| Branch | Last commit | Engine change against v5.2.4 |
|---|---|---|
| `develop` (default) | 2025-02-23, Caleb | hotstart.c (the #140 fix), a report flow format, CMake |
| `bug_fixes` = `perf_imprv` | 2025-04-10, Caleb | 56 solver files (API, unit tests, #144, #149, #152, #154, #158, #165, #166, renames) |
| `dev-elliptical_pipes`, `dev-constants`, `dev-flow_format` | Oct 2024 | the #144 fix and small changes |
| `dev-seasonal-cninfil` | Oct 2024 | seasonal CN adjustment (not #206) |
| `inlet_improvement` | 2023-09-02, Lew Rossman ("Build 5.2.5") | capture nodes neither surcharge nor flood; submerged inlet backflow |
| `owa_develop` | 2018 | the old 5.1 code line; not compared |

Two checks were run.

1. **Code check** (`code_check.py`): are the offending lines quoted in each finding, and
   in each confirmed USEPA issue, still in the branch? Output: `code_check.tsv`,
   `code_check_all.tsv`.
2. **Behaviour check** (`run_all.sh`, `run_lean.sh`): every engine suite in this repository
   rebuilt from `develop`, `bug_fixes` and `inlet_improvement` and run unchanged; output in
   `out/<branch>/`, compared line by line with `out/v5.2.4/`. Instrumented builds whose
   patch no longer applies (renamed variables on `bug_fixes`) fail; the stock symptom was
   then rerun directly.

## Result

* **Fixed on a branch, not released:** #140 hotstart buildup (on `develop` and every
  newer branch), #144 / finding 35 custom ellipse (on `bug_fixes`, `dev-elliptical_pipes`,
  identical to our test fix), #242 capture-node ponding (behaviour fixed on
  `inlet_improvement` by a different change: capture nodes cannot flood; that branch was
  never merged into `develop` or `bug_fixes`).
* **Not fixed anywhere:** findings 1–34 and 36, and USEPA #160, #167, #206, #207, #210,
  #216, #218, #227, #230, #236, #238, #240, #243, #244, #247, #248. Finding 31's on-sag
  line was rewritten on `inlet_improvement`, but its symptom is unchanged (−40.911%).
  On `bug_fixes` the numbers move in the third or fourth digit (constants), the symptoms
  stay.
* **#229** cannot be judged on `bug_fixes` because washoff does not work there (below).
* **New: a regression on `bug_fixes` / `perf_imprv`.** Commit b91f310 (2025-03-03)
  changed one comparison in `landuse_getWashoffQual`, so any land use with a buildup
  function washes off nothing. See `docs/issues/bugfixes-washoff-regression.md`.

```c
/* landuse.c 632-634, v5.2.4 */
    if ( Landuse[i].buildupFunc[p].funcType != NO_BUILDUP && buildup == 0.0 )
        return 0.0;
/* the same lines on bug_fixes */
    if ( Landuse[i].buildupFunc[p].funcType != NO_BUILDUP && buildup >= 0.0 )
        return 0.0;
```

Hotstart test deck: surface runoff of TSS 681.685 kg on 5.2.4 and `develop`, 0.000 kg on
`bug_fixes`.

Issue states (open/closed) are from the issue list read on 9 December 2026; the GitHub
API and the pull-request pages could not be reached from this session.
