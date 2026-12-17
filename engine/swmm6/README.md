# Do the SWMM 5.2.4 faults carry into OpenSWMM 6?

Engine: HydroCouple/openswmm.engine, branch `swmm6_rel`, commit 5ba6b2f (2026-12-12),
reporting **6.0.0-alpha.4**; built natively with GeoPackage, HDF5, 2D and the GPU plugin off.
Every deck below runs unchanged on SWMM5 stock, SWMM5 with the fixes, and SWMM6
(`check.py`; raw output `check_raw.tsv`), plus the corpus witness models
(`../../engine/corpus/table.tsv`) and the hotstart pair (`engine/hotstart`).

## Carried over: SWMM6 gives the 5.2.4 answer

| Finding / issue | Deck | SWMM5 stock | SWMM5 fixed | SWMM6 |
|---|---|---|---|---|
| 6 and 32 (pumps; Type 3 dq/dh) | extran7_type3_high_pump_rate | −220.034% | −0.075% | −220.034% |
| 8 (evaporation and infiltration both charged) | groundwater_month_horton | −2.099% runoff | −2.026% | −2.100% |
| 9 (Green-Ampt Newton step) | Green-Ampt pond deck | exfiltration 0.124 | 0.163 | 0.124 |
| 12 (rooftop disconnection, roughness 0) | lid2_rd_varied | outflow 0.810 | 1.096 | 0.810 |
| 13 = #248 (side orifice past the crown) | #248 deck | as 5.2.4 | — | as 5.2.4 |
| 14 (mitered culvert slope term) | slope 0.05 | outflow 2.600 | 2.609 | 2.600 |
| 17 (PID on the routing step) | RULE_STEP 15 min | outflow 1.170 | 0.996 | 1.170 |
| 18 (V-notch exponent) | partly open | outflow 0.202 | 0.201 | 0.202 |
| 20 (negative monthly evaporation) | adjustment −6 mm/day | evaporation −6.000 mm | — | −6.000 mm |
| 22 (imbalance under 1 ft3 reads 0.000%) | lab flume | 0.000% | — | 0.000% |
| 24 (CLOCKTIME at midnight skipped) | 7 s step, start 00:00:04 | 0 actions | — | 0 actions |
| 28 (kinematic wave above full) | CUTOFF, peak 1.8 | −2.000% | −0.056% | −2.002% |
| 29 (snow plowed to a larger area) | | −1.331% runoff | −0.004% | −1.331% |
| 31 (on-sag inlet under DW) | GRATE, ON_SAG | −37.185% | −0.128% | −37.183% |
| 33 (swale outflow) | 30-min wet step | −634.340% runoff | −4.224% | −632.609% |
| 34 (hotstart groundwater, legacy .hsf) | restart at 24:00, 15-min step | −43.29 m3 | 0.00 m3 | −43.01 m3 |
| #210 (throttled storage outlet, EXTRAN) | | 1.891% | — | 1.891% |
| #218 (zero transect roughness) | | C2 = C1 | — | C2 = C1 |
| #240 (adverse conduit drawn uphill) | | ERROR 134 | — | ERROR 134 |

Code read in SWMM6 agrees: the culvert keeps `scf = mitered ? (-7.0 * slope) : ...`
(HydClosureKernels.hpp 173), RDII tags the buffer with the step's month
(`rd.past_month[p] = tick_month`, RDII.cpp 687; finding 23), and RTK tBase is truncated on
purpose for parity (RDII.cpp 222-234; finding 26). For finding 34, SWMM6 has two restart
paths: its own checkpoint restores both ends of the step (`gw.gw_flow[ui] = gw.old_flow[ui] = gwf;`,
core/SWMMEngine.cpp 7740), but the legacy `.hsf` reader copies 5.2.4 (`gw.old_flow[ui] = x[2];`,
7831), and that path loses the same water.

## Fixed or changed in SWMM6

| Finding / issue | SWMM5 stock | SWMM6 |
|---|---|---|
| 21 (Hargreaves NaN above the Arctic Circle) | NaN | 0.058 evaporation, −0.149% |
| 35 = #144 (custom ellipse) | 4.44 m3/s for every width | 3.12 / 4.44 / 6.16, as the fix |
| 36 = #206 (CN inter-event time) | total infiltration 0.028 (storm 2 gets none) | 0.056, as the fix |
| #140 (hotstart, two pollutants) | pond restarts at 0.70 m | 2.463 m, as one pollutant |
| #242 (ponded capture node) | flooding −0.031 | 0.000, as the fix |
| #243 (LID final storage) | runoff 12.500% | −0.000% |
| #244 (LID drain to own subcatchment) | runoff 42.595% | −0.029% |
| #216 (seepage above inflow) | −304.589% | 1.021% |
| #247 / #238 (SLOT + VARIABLE_STEP) | −22.657%, 83.74% not converging | 0.000%, 0.16% |
| #207 (weir below storage) | no warning | WARNING 14 |
| #230 (coverage 200%) | no warning | WARNING 110 |
| 5 (slot area) | outflow 0.466 | 0.461, as the (experimental) fix |

## The rest of the findings (checked 17 December 2026)

Decks for findings 15, 30, 27, 10 and 2 run on SWMM5 stock and SWMM6 (`check2.sh`); the other
findings show only in an instrumented build or in the code, so they were checked by reading
the SWMM6 source at the same commit.

| Finding | How checked | SWMM5 stock | SWMM6 | SWMM6 verdict |
|---|---|---|---|---|
| 1 (egg section factor jumps near empty) | code | quadratic step dropped when negative | same code, XSectLookup.hpp 85-90 | Carried |
| 2 (rect-triangular triangle taller than the section) | deck, 1 m section with a 1.5 m triangle | accepted, no error | accepted, no error | Carried |
| 3 (sMax constants differ from their tables) | code | egg 1.065, horseshoe 1.077, semi-elliptical 1.045 | 1.06321, 1.07299, 1.06010 (XSection.cpp 435, 444, 471) | Changed, but not to the table peaks either |
| 4 (Linux Release build aborts) | build | aborts under _FORTIFY_SOURCE | Release build runs | Not present (new C++ front end) |
| 7 (step rounded below MINIMUM_STEP) | code | raised to the minimum, then floored to 1 ms | first step returned unrounded; later steps raised then floored (DynamicWave.cpp 5394-5398) | Carried after the first step |
| 10 (RDII rain grid set by the shortest limb) | deck, 60-min gage, T 0.75 h | RDII ratio 0.100 (K 1), 0.093 (K 1.5) | 0.100, 0.093; same getRainInterval (RDII.cpp 105-118) | Carried |
| 11 (groundwater books end-of-step fluxes) | code | getFluxes at the end state after the ODE step | same order (Groundwater.cpp, getFluxes after integrateCallable; lateral flow 0.5·(old + new)) | Carried |
| 15 (TIME = premise between rule evaluations) | deck | RULE_STEP 5 min, TIME 0.1 h: 0 actions, no warning | 0 actions, no warning | Carried |
| 16 (grate captures negative flow) | code | Rf = 1 − 0.09 (V − Vo), no floor | same line, Inlet.cpp 299 | Carried |
| 19 (bottom orifice counts the tailwater twice) | code | head h1 − h2 and the Villemonte factor | same by default; skipped under NODE_CONTINUITY SEMI_IMPLICIT (HydStructures.cpp 950-958) | Carried by default |
| 25 (RTK ordinates do not sum to R) | code | midpoint ordinates, n = tBase/ri + 1 | same (RDII.cpp 131, 710) | Carried |
| 27 (RTK accepts K ≤ 0) | deck, K 0 and −0.5 | no error or warning; RDII ratio 0.100, 0.050 | the same | Carried |
| 30 (concentration treatment reapplied each step) | deck, C = 0.25·TSS, 100 mg/L in | 3,451.541 kg reacted (5 s), 3,440.660 kg (30 s); hand 25 mg/L out | identical | Carried |

Issues #160, #167, #227, #229 and #236 remain untested on SWMM6.

AI use: Claude (Anthropic) built SWMM6, ran the comparison and wrote this summary. Bob
Dickinson is responsible for what is published.
