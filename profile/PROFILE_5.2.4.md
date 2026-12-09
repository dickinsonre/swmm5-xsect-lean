# Where EPA SWMM 5.2.4 spends its time: a profile of twelve corpus models

**One sentence:** No single function dominates; the largest is `lookup()`, the geometry-table interpolation in `xsect.c`, at 5 to 33 % of run time on network-dominated dynamic-wave models, and it takes 4 to 8 functions to account for half of a run (21 on the LID model).

Measured 2026-12-08 on EPA SWMM 5.2.4 (USEPA/Stormwater-Management-Model tag `v5.2.4`, commit `7952ca8`), models from SWMMBobSWMM6/1729-SWMM5-Models-2030 (commit `eb6e08d`). Shares are percent of CPU samples, by source function.

| Model | Network | Run profiled | Samples | `lookup` | `pow` | Top function | Functions for half the time |
|---|---|---|---|---|---|---|---|
| Hydraulics/72_H&H_Elements | 36 links, all irregular; 42 subcatchments | full, 366.5 d | 3,084 | 33.2 | 1.6 | `lookup` 33.2 | 4 |
| SWMM5_NCIMM/DR6 | 1,359 links (1,328 irregular); 490 subcatchments | full, 3 d | 7,549 | 31.2 | 4.4 | `lookup` 31.2 | 4 |
| SWMM5_NCIMM/Long_PS_Model | 56 links, pumps and force mains | first 60 d of 203 | 17,002 | 24.7 | 8.2 | `lookup` 24.7 | 5 |
| Greenville (SI) | 235 links; 30 subcatchments | full, 5 runs summed | 1,758 | 16.7 | 12.2 | `lookup` 16.7 | 7 |
| SWMM5_NCIMM/3000_NodeModel | 3,243 links; 1,221 subcatchments; quality | full, 6 d | 71,176 | 14.2 | 5.1 | `lookup` 14.2 | 7 |
| same, truncation control | | first 1.5 d of 6 | 8,992 | 14.4 | 6.6 | `lookup` 14.4 | 7 |
| SWMM5_NCIMM/669_Subs_4500_Nodes | 4,477 links; 669 subcatchments; RDII | first 10 d of 31 | 16,673 | 14.0 | 9.9 | `lookup` 14.0 | 7 |
| SWMM5_NCIMM/99188_H_Elements | 43,071 links (10,696 force mains) | first 12 h of 48 | 39,064 | 9.7 | 9.7 | `updateNodeFlows` 12.9 | 7 |
| SWMM5_NCIMM/12267_Nodes | 12,420 links | first 8 h of 24 | 24,381 | 8.3 | 4.8 | `updateNodeFlows` 16.2 | 7 |
| SWMM5_NCIMM/4873_Nodes | 5,068 links; 4,989 subcatchments | full, 9.96 d | 60,859 | 5.2 | 10.4 | `pow` 9.5 | 8 |
| SWMM5_NCIMM/487_Nodes_Copper (kinematic wave) | 467 links; 104 subcatchments; quality | full, 218 d | 8,004 | 0.9 | 21.0 | `pow` 19.4, then sin/cos 13.7 | 5 |
| z1000Years/1000yearSimulation_Case0 | 1 subcatchment, 1 link | full, 1,000 y | 5,288 | 0.0 | 4.9 | file `write` 14.2 | 7 |
| NCIMM_Training/.../infiltration5_longerm (LID) | 2 subcatchments, 2 links | full, 10 y | 3,004 | 0.0 | 9.9 | `pow` 9.2 | 21 |

## What it means for instruction-level speedups

- The ceiling from one function is low. A `lookup` twice as fast gives 1.20× on the best case (33 %), 1.08× at 14 %, 1.04× at 8 %.
- On the two largest networks the top function is `updateNodeFlows`, which is a few adds per link scattered across node records. Its cost is memory access, which rewriting instructions does not change.
- `lookup` is hot because of its three divisions: on Greenville it is 10.5 % of instructions executed (callgrind) but 16.7 % of time.
- Both hot spots here, `lookup` and `pow(r, 1.33333)` in `dwflow.c` line 214, are the two things OpenSWMM 6's opt-in fast kernels replace. See `V6.md`.

## Method

- Build: gcc 13.3, `-O3 -g`, one thread (no OpenMP), `_FORTIFY_SOURCE` off (the stock Release build aborts on Linux, finding 4 in the README).
- Sampling: objects compiled without `-pg`, linked with `-pg -static`, so glibc samples the program counter at 100 Hz across the engine, libm and libc with no per-call instrumentation. Counts are read straight from `gmon.out` (`gmon_exact.py`), and each sample is credited to its source function with `addr2line -i`, so inlined static functions keep their own names.
- Controls: the sampling build's `.out` is byte-identical to the plain build's and identical run to run (Greenville). Truncating 3000_NodeModel to its first quarter moves no top-eight share by more than about 1.5 points. Callgrind on Greenville puts the same three functions on top.
- Model choice: a census of all 4,540 `.inp` files (`census.py`), then the heaviest candidates per stratum that stock 5.2.4 could run. Nineteen of thirty-four candidates did not run as they sit in the repo (missing rainfall or time-series files, keywords from other versions, input errors).

## What this does NOT show

- One compiler, one x86-64 cloud VM, one thread. MSVC with `/fp:fast` (the EPA Windows build), WebAssembly and Arm will differ in detail.
- Five of the twelve models are truncated, so their later hours are not sampled. The one control that was run says the shares hold.
- Twelve models, chosen for long run times. Short design-storm runs spend relatively more time reading input and writing reports.
- Shares are by source function. As compiled, `dynwave_execute` absorbs its inlined helpers and is the largest single symbol on big networks (15 to 26 %).

## AI use

Claude (Anthropic, Fable 5.2) built the engine, chose the models from the census, ran the profiles and wrote this page at Bob Dickinson's request on 2026-12-08. Bob asked the question and is reviewing the result.
