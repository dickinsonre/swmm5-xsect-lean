// Running log of findings from the Lean model of EPA SWMM 5.2.4.
// Edit this file after each stage, then: node make_findings.js
module.exports = {
  updated: "9 December 2026",
  theorems: "185 in the routing, runoff, RDII, groundwater, water quality, LID, snow, regulator, culvert, control-rule, inlet and climate model (SwmmDynwave) plus 78 in the cross-section work (SwmmXsect) and 68 in the RTK unit hydrograph work (rdii/)",
  oneParagraph:
    "EPA SWMM 5.2.4 is being written down in Lean, a program that checks proofs step by step, and every Lean function is run against the compiled engine on recorded inputs. So far that covers one full dynamic wave routing step (every loop, every node type, both surcharge methods), the variable time step, the kinematic wave and steady flow loop, subcatchment runoff with Horton, Green-Ampt and curve number infiltration, RDII, groundwater fluxes, water quality routing and washoff, LID rooftop disconnection, snowmelt, orifices, weirs, culverts, force main friction, control rule timing, street inlets and the cross-section geometry. The work has found thirty-six defects, and a check of the USEPA issue list reproduced eighteen open engine bugs reported by others. Several can be large: an on-sag street inlet under dynamic wave can capture water that is not there (−37% to −45% continuity error); a kinematic wave conduit at capacity passes its whole inflow on while the node also floods the excess (−2%); two pumps on one wet well can pump out twice what comes in (−99.95% continuity error; three pumps, three times), and Green-Ampt seepage from a storage unit can come out 24% low at a 10 s routing step while the continuity error reads 0.002%. A third hides in a ratio: a one-hour storm on an hourly gage can make 1.5 times the RDII the R values call for while the report's RDII ratio still reads R exactly. A fourth hides on a roof: a rooftop disconnection LID with surface roughness 0 never drains or overflows, and ten days of rain pile up 1.6 m deep with a 0.00% continuity error. The model also proves what a modeller relies on, such as that loop order and thread count do not change results except in two stated cases, that no depth goes negative, and that no infiltration method takes more water than is there.",
  scope: [
    "What is proved. Each theorem is about a Lean transcription of a piece of the C source, over exact rational numbers. It says what that transcription does for every input that meets the stated conditions. Where a theorem is a counterexample, it shows one input on which the transcription does the wrong thing.",
    "What ties the Lean to the engine. Nothing formal. The link is reading the source line by line and running each Lean function on inputs recorded from the compiled engine (most of them call for call), or comparing whole-run results. Floating-point behaviour, the ODE solvers, exp, pow and log are measured, not proved.",
    "What a finding means. A finding is a place where the code does something a modeller would not expect from the manual or the method it cites, shown in Lean and then shown in the engine on a small SI test deck. Where a fix is offered, it was built and run on the same deck, and decks that do not reach the code path were checked to be unchanged. A tested patch is evidence that the fix closes this case. It is not a proof that it is safe everywhere.",
    "What is not covered. Hotstart files, the report writer, the kinematic wave per-link Newton solve, flow dividers in Lean, snow redistribution and areal depletion, pollutant buildup functions and treatment, and the pavement, trench and green roof layers in Lean. The table that follows marks, finding by finding, which of the three kinds of evidence exist.",
  ],
  coverage: [
    // [n, Lean proof, engine reproduction, tested patch]
    ["1", "Yes", "Yes (every digit)", "No"], ["2", "Yes", "Yes", "No"], ["3", "Yes", "Read only", "No"],
    ["4", "No", "Yes (build)", "Build flags"], ["5", "Yes", "Yes (network)", "Two variants"],
    ["6", "Yes (counterexample; proportional rule for n pumps)", "Yes (2 and 3 pumps, junction and storage, order)", "Yes (first come; proportional)"],
    ["7", "Yes", "Yes", "No"], ["8", "Yes", "Yes (ledger)", "Yes"], ["9", "Yes", "Yes", "Yes"],
    ["10", "Yes", "Yes (three volumes)", "No"], ["11", "Yes (structural)", "Yes (ledger)", "No"],
    ["12", "Yes", "Yes (ledger)", "Yes"], ["13", "Yes", "Yes", "No"], ["14", "Yes", "Yes (hand check)", "Yes"],
    ["15", "Yes", "Yes", "No"], ["16", "Yes", "Yes", "Yes"], ["17", "Yes", "Yes (kp, ki, kd)", "Yes"],
    ["18", "Yes (structural)", "Yes (V-notch; side-flow reversed)", "Yes"], ["19", "Yes", "Yes", "Yes"],
    ["20", "Yes", "Yes", "No"], ["21", "Yes", "Yes", "No"], ["22", "Yes", "Yes", "No"],
    ["23", "Yes", "Yes", "Yes"], ["24", "Yes", "Yes", "No"],
    ["28", "Yes", "Yes (ledger per conduit)", "Yes"], ["32", "Yes", "Yes (OWA deck, corpus)", "Yes"], ["29", "Yes", "Yes", "Yes"], ["30", "Yes (steady state)", "Yes", "No"], ["31", "Yes", "Yes (12 designs and streets)", "Yes"], ["33", "Yes", "Yes (SI decks, corpus LID decks)", "Yes"], ["34", "Yes", "Yes (restart vs continuous)", "Yes"], ["35", "Yes", "Yes (SI deck)", "Yes"], ["36", "Yes", "Yes (SI deck)", "Yes"], ["37", "Yes", "Yes (SI deck, 190 corpus models)", "Yes"], ["40", "Yes", "Yes (SI deck, 465 corpus models)", "Experimental"], ["39", "Yes", "Yes (SI deck, 188 corpus models)", "Yes"], ["38", "Yes", "Yes (SI deck, 434 corpus models)", "Yes"],
    ["25", "Yes (68 theorems)", "Yes (13 decks, two engines)", "SWMM6 option"], ["26", "No (doubles)", "Yes (one deck)", "No"], ["27", "Yes (deck values)", "Yes", "No"],
  ],
  reproduce: [
    // [n, command, expected stock / patched / control]
    ["6", "sh engine/pumps/run.sh $S", "Two pumps: −99.951% / imbalance 0.000 m3 / one pump −0.011%"],
    ["9", "sh engine/greenampt/run.sh $S", "Seepage at 10 s: 1.237 / 1.626 / reference 1.626 ×10^6 L"],
    ["10, 23", "sh engine/rdii/run.sh $S", "Month edge: 550 / 600 / hand 600 m3; control 500 = 500"],
    ["11", "sh engine/ledger/run.sh $S", "32,261 m3 = 6.463% (1-min step 0.218%)"],
    ["12", "sh engine/ledger/run.sh $S", "Runoff 47.7 / 825.8 m3, both −0.285%; roughness 0.1: 40.2 mm stored"],
    ["14", "sh engine/culvert/run.sh $S", "Code 5 at 2%: 1.646 / 1.532 / hand 1.532 m; code 1: 1.320 all"],
    ["22", "sh engine/massbal/run.sh $S", "Flume: actual 7.2%, reported 0.000%; ×100 reports 7.2%"],
    ["28", "sh engine/kinwave/run.sh $S", "Peak 0.8: −2.033% / 0.077%; peak 0.5 control 0.226% both"],
    ["29", "sh engine/snow/run.sh $S", "S3 at 20 ha: −1.331% / −0.004%; equal areas −0.005%"],
    ["30", "sh engine/quality/bt_run.sh $S", "C = 0.25 TSS: 0.073 mg/L at 5 s, 0.431 at 30 s; R = 0.6: 40.000"],
    ["31", "sh engine/inlets/run.sh $S", "Sag grate: −37.185% / −0.128%; KW control −0.016%"],
    ["32", "sh engine/corpus/run.sh $S <corpus> /tmp/corp", "extran7_type3_high_pump_rate: −220.034% / −0.106%"],
    ["33", "sh engine/swale/run.sh $S", "Side slope 1, 5-min step: −203.249% / −0.052%; 30-min: −634.340% / −0.711%"],
    ["40", "sh engine/wedge/run.sh $S", "Steep conduit, no flow, outfall stage 1.2 → 0.2 m: 89.378% stock / −14.769% with the booking; 90.745% / 0.006% on the 25-patch series"],
    ["39", "sh engine/frozen/run.sh $S", "Junction drained only by an outlet, EXTRAN: 71.571% / 0.461% (J1 frozen at 0.50 m / rises to 4.00 m); SLOT 0.461% both"],
    ["38", "sh engine/start/run.sh $S", "Water at rest, 0.6 m pipes dropping 0.5 m, started 1.0 m deep: EXTRAN −2.629% / 0.000%; SLOT −3.192% / 0.000%"],
    ["37", "sh engine/pump1/run.sh $S", "Empty zero-depth well, 0.02 m3/s in: −400.510% / −0.176%; 2 m well −0.176% both"],
    ["34", "sh engine/hotstart/run.sh $S", "15-min wet step: −43.29 / 0.00 m3 at the outfall"],
    ["35, 36", "sh engine/usepa/run.sh $S /tmp/usrun", "Ellipse W = 2 m: 4.44 / 6.16 m3/s; CN 90 storm 2: 0.00 / 28.22 mm"],
    ["USEPA", "sh engine/usepa/run.sh $S /tmp/usrun", "#236 final routing time 361000.999999973 ms; #247 −22.657%; see the issue table"],
    ["25", "cd rdii/engine && python3 gen_decks.py . && python3 run_check.py ./swmm524", "Deck B: S 1.1111116; control A 1.0000004; CONSERVING 1.0000004"],
    ["5", "sh engine/slot/run.sh $S <objects> <dir>", "Q 0.35, 5 s: J0 12.52 / 12.24 / 12.64 m; EXTRAN 12.56"],
    ["17", "sh engine/controls/run.sh $S", "RULE_STEP 15 min, 12 h: 1.131 / 1.999 m (setpoint 2 m)"],
    ["24", "sh engine/controls/run.sh $S", "Start 00:00:04: 0 actions; start 00:00:01: 1"],
  ],
  stages: [
    ["Cross-section geometry (SwmmXsect)", "Done", "xsect.c and xsect.dat tables, monotonicity, SWMM6 table lookup"],
    ["1. One dynamic wave routing step", "Done", "All five loops, junctions, storage, outfalls, ponding, EXTRAN and SLOT, local losses, pumps"],
    ["2. Time step and other routing methods", "Done", "Variable step; kinematic wave and steady flow link order"],
    ["3. Runoff", "Done", "Nonlinear reservoir step, Horton, curve number, subcatchment order"],
    ["4. Green-Ampt in full, RDII, groundwater", "Done", "Green-Ampt and getF2; RTK convolution, IA, rain sampling, the whole RDII loop; groundwater fluxes and their booking"],
    ["5. LID, snow, water quality", "Done (first pass)", "Quality mixing, decay and washoff; rooftop disconnection; cold content and melt routing. Engine continuity scans of all eight LID types, snow with plowing, and quality with evaporation, seepage and decay"],
    ["6a. Orifices, weirs, force mains", "Done", "Side orifice and surcharging weir through the crown; Darcy-Weisbach friction factor; outlet read"],
    ["6b. Culverts and control rules", "Done", "Culvert slope term (submerged); TIME premise against the rule step"],
    ["6c. Street inlets, LID layers", "Done (first pass)", "Grate and curb capture; bio-retention full-layer balance"],
    ["6d. PID timing, V-notch weirs", "Done", "PID time step against RULE_STEP; partly open V-notch submergence"],
    ["6e. The rest of stage 6", "Done", "Bottom orifices, side-flow and roadway weirs, flap gates, culvert transition, on-sag curb inlets, trench storage limits"],
    ["7. Gages, inflows, climate, KW solve, mass balance", "Done (first pass)", "Rain gage entries and runoff step alignment; DWF patterns; evaporation adjustments and Hargreaves; KW solve and dividers read; massbal.c error test"],
    ["Second review list", "Done", "Proportional pump sharing built in; hotstart restart; report against binary output; Lean linkFlow and initNode against the engine; DW benchmark; KW Newton and dividers; snow redistribution; buildup and treatment; inlet designs; findings 28-31"],
    ["Review tests", "Done", "Independent checks asked for in two outside reviews: pumps, slot, RDII volumes, culvert hand check, deep-loss cap, PID kd, CLOCKTIME, ledgers"],
    ["8. Hotstart and the report", "Done (engine)", "Restart against a continuous run; every report time series cell and summary maximum against the .out; not in Lean"],
  ],
  findings: [
    {"n": 40, "title": "Water a conduit books at its outfall end rises and falls with the outfall stage with no booked flow, so a moving tide or stage creates or destroys water", "severity": "High where it occurs (TIDAL, TIMESERIES and FIXED outfalls; −1,391% on a test deck, +12% on OWA's EXAM2 with a tide)", "where": "dwflow.c 288-291 (volume from end areas); node.c node_setOutletDepth (outfall depth imposed); routing.c removeOutflows (outfall flows booked)", "status": "Proved in Lean; reproduced (SI deck) and in 465 corpus models; a booking fix tested (experimental)", "text": ["dwflow_execute books every conduit's water as the mean of its two end areas times its length, and the mass balance counts it as storage. At an outfall the downstream end depth comes from the outfall's stage, not from a continuity equation. When the stage moves, the water the conduit books at that end moves by half its length times the change in end area, and no flow is booked for it.", "A step ledger on the SI deck shows it plainly: a 1000 m conduit falling 10 m, its upstream end dry, no inflow, outfall stage falling from 1.2 to 0.2 m over 2 h. The conduit carries no flow at any step, yet stored water falls from 660 to 70 m³ as the stage falls; with the stage rising, 700 m³ appears. With a junction and a 10 m level pipe between the conduit and the outfall the same runs give +2.1% and −6.6%.", "Found by tracing the loss finding 38 uncovered on OWA's EXAM2 with a tidal outfall. Lean (OutfallEnd): stage_moves_water gives the residual of a no-flow step as (a2' − a2)/2 · L, and booking_closes shows that booking that change as outfall flow closes the step."], "code": "/* dwflow.c 288-291, every step */\n    aMid = (a1 + a2) / 2.0;\n    ...\n    Link[j].newVolume = aMid * link_getLength(j) * barrels;\n/* findNodeDepths: an outfall's depth is set from its stage, not from continuity */\n    for ( i = 0; i < Nobjects[LINK]; i++ ) link_setOutfallDepth(i);\n    ...\n        if ( Node[i].type == OUTFALL ) continue;", "table": {"head": ["SI deck: 1.5 m conduit, 1000 m, no inflow, outfall stage moved over 2 h", "Stock / booking fix (on the 25-patch series: 25 / 25 + booking)"], "rows": [["10 m drop, stage 1.2 → 0.2 m", "89.378% / −14.769% (90.745% / 0.006%)"], ["10 m drop, stage 0.2 → 1.2 m", "−1,390.757% / −2.618% (−980.520% / −0.005%)"], ["0.1 m drop, stage 1.2 → 0.2 m", "43.761% / −3.121% (47.269% / 3.310%)"], ["0.1 m drop, stage 0.2 → 1.2 m", "−72.276% / 0.502% (−68.811% / 1.668%)"], ["Same runs with a junction before the outfall (control)", "+2.089%, −6.602%, −0.899%, −0.475% stock"], ["OWA EXAM2_WITH_TIDE, 25 patches / + booking", "+12.089% / +0.692%"], ["SWMM6 alpha.4, first and third decks", "89.378%, 43.761% (carried)"]]}, "after": "The booking fix (engine/wedge/patch_outfallend.py, patches/experimental/27-f40_outfallend.patch) books, each routing step, the change in half the conduit's length times its outfall-end area as flow through the outfall. It changes no node, link or subcatchment result, only the continuity table and the system series of external inflow, lateral inflow and outfall flow, which is why it stays experimental: it is a choice about bookkeeping for USEPA to make. On the 315 corpus models with TIDAL, TIMESERIES or FIXED outfalls it changes 94, 8 errors better and none worse (EXAM2_WITH_TIDE +12.089% → +0.692%, transect_example −1.231% → −0.437%); on a random 150 other dynamic wave models it changes 48 (35 errors smaller, 13 larger, median −0.01 points), 6 better and 1 worse (174_Nodes +8.217% → +8.756%, a deck whose error moves 0.23 points with a 1% step change). The end area is worked out from the outfall depth, so the slot above the crown and findSurfArea's depth adjustments are not included. No USEPA issue or code-review item covers it."},
    {"n": 39, "title": "A junction drained only by outlets never changes depth under EXTRAN, so its net inflow is lost (Caleb Buahin's NUM-09, found again here)", "severity": "High where it occurs (junctions with no conduit, drained by outlets; EPA's own High_Low_Flow example)", "where": "xsect.c 233-234 (DUMMY yFull = TINY); dynwave.c 145-153 (dynwave_init crown), 686-694 and 712-733 (setNodeDepth)", "status": "Proved in Lean; reproduced (SI deck) and in 6 corpus models; fixed in a test build (NUM-09's fix, ported)", "text": ["An outlet has no cross-section, so it gets a DUMMY section whose full depth is TINY (1e-6 ft). dynwave_init raises each node's crown to the top of its links, so a junction drained only by outlets has its crown 1e-6 ft above its invert. Under EXTRAN that junction counts as surcharged as soon as it holds any water, and the surcharged branch divides its net inflow by the links' dq/dh. Outlets set none, so the depth change is zero: the junction keeps whatever depth it started with and its net inflow disappears.", "Found while tracing IO-34: with its out-of-range settings clamped by hand, the IO-34 deck still lost 35% of its water, because junction J1 held exactly 2.00 ft for three hours with 2 cfs in and its outlet shut. Caleb Buahin's code review already lists the fault as NUM-09, with a fix written for 5.3.0 and 6.0.0; this is that fix ported to 5.2.4.", "Lean (FrozenJunction): stock_frozen shows the stock depth is unchanged for any net inflow when sumdqdh = 0; stock_loses shows the whole net inflow volume is then missing from storage; area_conserves shows the surface-area update stores exactly the net inflow volume."], "code": "/* xsect.c 233-234, xsect_setParams */\n    case DUMMY:\n        xsect->yFull = TINY;\n/* dynwave.c 147-149, dynwave_init */\n        z = Node[j].invertElev + Link[i].offset1 + Link[i].xsect.yFull;\n        Node[j].crownElev = MAX(Node[j].crownElev, z);\n/* dynwave.c 690, 694, 728-730, setNodeDepth */\n        else isSurcharged = (yCrown > 0.0 && yLast > yCrown);\n    if (!isSurcharged)\n    ...\n        if ( denom == 0.0 ) dy = 0.0;\n        else dy = corr * dQ / denom;\n        yNew = yLast + dy;", "table": {"head": ["SI deck: J1 (no conduit) takes 0.05 m³/s and drains through an outlet q = c·h^0.5, 3 h", "Stock / fixed"], "rows": [["c = 0.02, J1 starts 0.5 m deep, EXTRAN", "71.571% / 0.461% (J1 frozen at 0.50 m / rises to 4.00 m and floods 0.106 ML)"], ["c = 0.02, J1 starts dry, EXTRAN", "95.819% / 0.558%"], ["c = 0.10 (outlet bigger than the inflow), EXTRAN", "−41.843% / −0.371%"], ["SLOT, or an inflow pipe on J1 (controls)", "0.461% / 0.461%; 0.111% / 0.111%"], ["EPA/High_Low_Flow (EPA example)", "+5.848% / −0.751% (4.793 of lost water now flooding)"], ["IO-34_modulated: stock / IO-34 alone / NUM-09 alone / both", "−48.777% / +35.394% / −69.167% / +0.750%"], ["SWMM6 alpha.4 on the first deck", "71.571% (carried; its initGeometry keeps the TINY crown for parity)"]]}, "after": "The fix (engine/frozen/patch_num09.py, patch 25) sends a surcharged node whose links have no dq/dh to the surface-area update, as SWMM 5.3.0 already does for storage units (OpenSWMM #149) and as the USEPA bug_fixes branch also does, for storage units only. A crown that ignores DUMMY sections gives identical results on every deck. A start-up probe found 6 corpus models with such a junction; on the 188 dynamic wave models with outlets or control rules the fix changes 15, 6 errors better and 2 worse, the two IO-34 decks with negative settings, which patch 26 (IO-34, also from Caleb's review) cures: with both, 7 better and none worse. No USEPA issue covers it."},
    {"n": 38, "title": "A conduit's starting volume is booked differently from the way the dynamic wave solver books it, so the first step creates water", "severity": "Medium (up to −99.965% on a test deck; common wherever a run starts with water in sloped or surcharged pipes)", "where": "flowrout.c 409-418 (initLinkDepths) and 497-500 (initLinks); dwflow.c 266-291", "status": "Proved in Lean; reproduced (SI deck) and in 434 corpus models; fixed in a test build", "text": ["Under dynamic wave, start-up gives each conduit one depth, the mean of its end depths capped at the crown, and books its volume as the area at that depth times the length. From the first routing step dwflow_execute books the mean of the two end areas times the length, with the end depths above the crown under SLOT. The two agree only for a level pipe below the crown. Otherwise the first step finds water that was never booked and reports it as a continuity error.", "A deck of water at rest shows it: two 0.6 m pipes, an outfall held at the water level, no inflow. Level pipes started below the crown balance. Pipes that drop 0.5 m create 2.629% under EXTRAN; any start above the crown creates water under SLOT, because the slot is left out.", "Lean (StartVolume): for a triangular channel the unbooked water is 3/4 · (y1 − y2)² · length, positive whenever the end depths differ; on EXAM2's channel 1030 (dry at the top, 8 ft of tide at the bottom, 4,500 ft) stock books 216,000 ft3 where the first step books 432,000 ft3."], "code": "/* flowrout.c 409-418, initLinkDepths */\n            y1 = Node[Link[i].node1].newDepth - Link[i].offset1;\n            y1 = MAX(y1, 0.0);\n            y1 = MIN(y1, Link[i].xsect.yFull);\n            ...\n            y = 0.5 * (y1 + y2);\n/* flowrout.c 492-500, initLinks */\n            Conduit[k].a1 = xsect_getAofY(&Link[i].xsect, Link[i].newDepth);\n            ...\n                Link[i].newVolume = Conduit[k].a1 * link_getLength(i) *\n                                    Conduit[k].barrels;\n/* dwflow.c 288-291, every step after */\n    aMid = (a1 + a2) / 2.0;\n    ...\n    Link[j].newVolume = aMid * link_getLength(j) * barrels;", "table": {"head": ["Deck", "Stock / fixed"], "rows": [["Water at rest, pipes dropping 0.5 m, started 1.0 m deep, EXTRAN", "−2.629% / 0.000%"], ["Water at rest, level pipes, started 2.0 m deep (above the crown), SLOT", "−2.971% / 0.000%"], ["OWA_EXTRAN/EXAM2_WITH_Fixed_Stage", "−99.965% / 0.000%"], ["OWA_EXTRAN/extran3_noInflow (with the slot fix, patch 01)", "−26.346% / −1.766%"], ["EPA/Clocktime_Pump_Rules", "−7.737% / −0.673%"], ["SWMM6 alpha.4: water at rest EXTRAN / EXAM2 fixed stage", "−2.629% / −99.965% (carried)"], ["434 corpus models whose starting volume changes", "288 change: 75 errors better, 6 worse"]]}, "after": "The fix (engine/start/patch_start.py, patch 23) adds dwflow_getStartVolume, which books a conduit's starting volume with dwflow_execute's own formula, and initLinks uses it under dynamic wave for conduits started from node depths. On every model checked the fixed starting volume equals what the solver books after one step (EXAM2_WITH_TIDE 432,001 against 431,996 ft3; extran3_noInflow 701,940 against 702,539; TIA 397,615 against 398,133). The 6 worse errors are 3 models in more than one folder (EXAM2_WITH_TIDE +0.733% → +12.089%, Master_Extran_RTC +1.682% → +3.502%, TIA +0.921% → +1.716%). In each, stock's start-up creation had been hiding a loss: on EXAM2_WITH_TIDE the solver's mean of end areas spreads 8 ft of tide along a steep 4,500 ft channel that holds it in its last 320 ft, and that water disappears as the tide falls. It also clears the slot fix's two regressions. Two 1000-year runs were skipped as very large. No USEPA issue covers it."},
    {"n": 37, "title": "A Type 1 pump on a junction with no full volume is never limited, so it pumps its curve rate out of an empty wet well", "severity": "High where it occurs (Type 1 pumps on zero-depth junctions, common in XPSWMM imports)", "where": "dynwave.c 485-486 (getModPumpFlow, TYPE1_PUMP), node.c 418-434 (node_getMaxOutflow)", "status": "Proved in Lean; reproduced (SI deck) and in 68 corpus models; fixed in a test build", "text": ["Under dynamic wave getModPumpFlow limits a Type 1 pump through node_getMaxOutflow, which caps the outflow at the inflow plus the stored volume only when the node's fullVolume is above 0. A junction with a maximum depth of 0 and no conduit to raise it has no full volume, so the cap is skipped and the pump draws its curve rate whatever reaches the well. The water it pumps is created.", "Found while tracing the pump fix's corpus regressions: in XPSWMM/SWANWET2_v2.2 and XPSWMM/WINDSOR1 stock pumps 10 cfs for 100% of the run, 6.463 MG, out of wet wells whose total inflow is 0.", "Lean (Pump1Empty): stock_pumps_nothing shows an empty well with no inflow still pumps the curve rate and would hold −q·dt; fix_keeps_volume shows the capped flow never takes more than the well holds plus what flows in; fix_agrees shows the fix gives the stock flow whenever fullVolume > 0."], "code": "/* dynwave.c 483-486, getModPumpFlow */\n      // --- for Type1 pump, a volume is computed for inlet node,\n      //     so make sure it doesn't go negative\n      case TYPE1_PUMP:\n        return node_getMaxOutflow(j, q, dt);\n/* node.c 427-433, node_getMaxOutflow */\n    double qMax;\n    if ( Node[j].fullVolume > 0.0 )\n    {\n        qMax = Node[j].inflow + Node[j].oldVolume / tStep;\n        if ( q > qMax ) q = qMax;\n    }\n    return MAX(0.0, q);", "table": {"head": ["SI deck: Type 1 pump, curve 0.05 to 0.10 m3/s, 6 h, 10 s step", "Stock / fixed"], "rows": [["Zero-depth well, no inflow: pumped", "2.160 ML / 0.000 ML"], ["Zero-depth well, 0.02 m3/s in: routing continuity", "−400.510% / −0.176%"], ["2 m well, 0.02 m3/s in (control)", "−0.176% / −0.176%"], ["SWMM6 alpha.4, zero-depth well, 0.02 m3/s in", "−0.176% (already correct)"], ["190 corpus models with a Type 1 pump on a junction", "68 change: 65 better, 2 worse, 1 within half a point"]]}, "after": "The fix (engine/pump1/patch_pump1.py, patch 22) applies the same cap in getModPumpFlow without the fullVolume test, so it gives the stock flow whenever the junction has a full volume. node_getMaxOutflow is left alone because under kinematic wave it also limits every conduit. In the corpus it accounts for 19 of the 23 gains first credited to the pump-sharing fix (XPSWMM/2E-v1 −23.602% → −0.555%, XPSWMM/1019 −26.648% → −1.296%). The 2 models that get worse are the two where it was found: stopping the created water uncovers a separate loss elsewhere in those decks (SWANWET2 −4.397% → +13.277%, WINDSOR1 −12.033% → +21.700%). OpenSWMM 6 already limits the pump. No USEPA issue covers it."},
    {"n": 36, "title": "Curve number infiltration never starts a new event while depression storage holds water, so a later storm can infiltrate nothing", "severity": "High where evaporation is zero or small (USEPA #206)", "where": "infil.c 966-976 (curvenum_getInfil, rain-free branch)", "status": "Proved in Lean; reproduced (SI deck); fixed in a test build", "text": ["On a rain-free step the inter-event time T advances only when no water is ponded on the subcatchment. If the storm used up the soil's capacity, the last infiltration rate is 0, so water left in depression storage is not infiltrated and leaves only by evaporation. With no evaporation T never reaches the drying time, and the next storm, days later, is treated as the end of the old one: cumulative rainfall, infiltration and Se are not reset.", "Lean: stock_stuck shows T does not move while water stays ponded, however many dry steps pass; fix_counts shows the fix counts every dry step."], "code": "/* infil.c 966-976, curvenum_getInfil */\n    else\n    {\n        // --- if there is ponded water then use previous infil. rate\n        if ( depth > MIN_TOTAL_DEPTH && infil->S > 0.0 )\n        {\n            f1 = infil->f;\n            if ( f1*tstep > infil->S ) f1 = infil->S / tstep;\n        }\n\n        // --- otherwise update inter-event time\n        else infil->T += tstep;\n    }", "table": {"head": ["SI deck: CN 90, 2-day drying time, 5 mm depression storage, two 150 mm storms 6 days apart", "Storm 1 / storm 2 infiltration"], "rows": [["Stock, no evaporation", "28.22 / 0.00 mm"], ["Fix, no evaporation", "28.22 / 28.22 mm"], ["Stock, 3 mm/day evaporation (depression storage dries)", "28.22 / 28.22 mm"], ["CN 80 (capacity not used up), stock", "53.73 / 53.73 mm"]]}, "after": "The test fix (engine/usepa/patch_cn206.py) advances T on every rain-free step, as the issue proposes and the Hydrology Manual describes. It changes none of the 20 small corpus models that use curve numbers."},
    {"n": 35, "title": "A custom-size ellipse uses only its minor axis: every horizontal width, and every vertical height, gets the same full area and full flow", "severity": "High for custom ellipses not in the standard 1 : 1.56 proportion (USEPA #144)", "where": "xsect.c 572-573 (HORIZ_ELLIPSE custom size) and 600-601 (VERT_ELLIPSE custom size)", "status": "Proved in Lean; reproduced (SI deck); fixed in a test build", "text": ["For a standard size code the full area and hydraulic radius come from tables. For a custom size, given as minor and major axes, both come from the minor axis alone. The major axis is stored and used for the shape's top width or depth, but not for the area, the hydraulic radius or the full flow. The vertical ellipse has the same fault the other way round: its area comes from the width alone.", "The constants fit the standard sizes, which are all about 1.56 times as wide as they are high: 1.2692 H² equals 0.8117 H W when W = 1.5636 H. Other proportions are wrong in proportion to how far they are from it. This is the cross-section error the cross-section stage should have caught: it checked the tables and the standard sizes, not this branch."], "code": "/* xsect.c 566-573, HORIZ_ELLIPSE, custom size */\n            // --- length of minor axis\n            xsect->yFull = p[0]/ucf;\n\n            // --- length of major axis\n            if ( p[1] < 0.0 ) return FALSE;\n            xsect->wMax = p[1]/ucf;\n            xsect->aFull = 1.2692 * xsect->yFull * xsect->yFull;\n            xsect->rFull = 0.3061 * xsect->yFull;\n\n/* xsect.c 600-601, VERT_ELLIPSE, custom size: the minor axis is the width */\n            xsect->aFull = 1.2692 * xsect->wMax * xsect->wMax;\n            xsect->rFull = 0.3061 * xsect->wMax;", "table": {"head": ["Custom ellipse, H = 1.0 m (SI deck)", "Stock / fixed: full area, full flow"], "rows": [["W = 1.2 m", "1.27 / 0.97 m2; 4.44 / 3.12 m3/s (stock +42%)"], ["W = 1.5636 m (standard proportion)", "1.27 / 1.27 m2; 4.44 / 4.44 m3/s"], ["W = 2.0 m", "1.27 / 1.62 m2; 4.44 / 6.16 m3/s (stock −28%)"], ["Vertical ellipses, W = 1.0 m, H = 1.2 / 1.5636 / 2.0 m", "Stock 1.27 m2 and 4.44 m3/s for all three; fixed 3.12 / 4.44 / 6.16 m3/s"], ["Standard size code 12 (control)", "2.30 / 2.30 m2; 9.82 / 9.82 m3/s"]]}, "after": "The test fix (engine/usepa/patch_ellipse.py) is the one USEPA #144 proposes, from Table 4 of the ACPA Concrete Pipe Design Manual, applied at both places the issue names: aFull = 0.8117·H·W and rFull = 0.2448·√(H·W); both equal the old values at the standard proportion (Lean: fix_agrees_at_standard), and standard size codes are untouched. None of the 288 small corpus models uses a custom ellipse. A smaller inconsistency remains for every ellipse: the width table integrates to 0.779·H·W while the full area is about 0.81·H·W."},
    {"n": 34, "title": "A hotstart restart loses half a runoff step of groundwater inflow, and forgets the surface area that steers surcharged nodes", "severity": "Medium: water lost at every restart, more with long runoff steps", "where": "gwater.c 452 (gwater_setState), 585-586 (gwater_getGroundwater); dynwave.c 140, 700, 728 (Xnode oldSurfArea); unchanged on develop", "status": "Proved in Lean; reproduced; both states carried in a test build and the restart then matches the continuous run to float precision", "text": ["This is the cause of the restart differences that earlier stages left open. A state dump after the first routing step of the restarted run showed one number wrong: junction J3's lateral inflow, 5.36 cfs against 8.78 in the continuous run. J3 receives the aquifer's flow.", "The hotstart file does hold the groundwater flow, but gwater_setState restores it into oldFlow only. The first groundwater step after the restart copies newFlow, still 0, over it, and routing interpolates the node's groundwater inflow from 0 up to the flow across the first runoff step. The aquifer drains at the full rate while the node receives half of it: q·Δt/2 is lost each restart (Lean: restart_deficit).", "The second lost state is dynwave's memory of a node's surface area from the last time it was not surcharged (Xnode oldSurfArea). It feeds the surcharge depth update near the crown, starts at 0 after a restart, and is not in the hotstart file. It moves J1 by up to 12 mm as it leaves surcharge 6 hours after the restart; no water is lost by it."], "code": "/* gwater.c 452, gwater_setState: the saved flow goes to oldFlow only */\n    gw->oldFlow = x[2];\n\n/* gwater.c 585-586, gwater_getGroundwater: the first step after the restart overwrites it */\n    GW->oldFlow = GW->newFlow;\n    GW->newFlow = GWFlow;\n\n/* dynwave.c 140 (dynwave_init) and 728 (setNodeDepth): area remembered, not saved */\n        Xnode[i].oldSurfArea = 0.0;\n            denom += (Xnode[i].oldSurfArea/dt -\n                      Xnode[i].sumdqdh) * exp(-15.0 * f);", "table": {"head": ["SI test deck, restart at 24:00 mid-storm", "Stock / gw fix / gw fix + oldSurfArea"], "rows": [["Pond volume, largest difference from the continuous run", "3.153 / 0.065 / 0.000 m3"], ["Node depth, largest difference", "12.0 / 12.0 / 0.0001 mm"], ["Day-2 outfall volume, 1-min wet step", "−3.07 / +0.46 m3 of 36,427.5"], ["Day-2 outfall volume, 15-min wet step", "−43.29 / 0.00 m3 of 36,503.2"]]}, "after": "The loss scales with the runoff step: at the default 1-hour dry step and this deck's 0.097 m3/s of groundwater it would be about 175 m3 per restart. The test fix adds gw->newFlow = x[2]; to gwater_setState (engine/hotstart/patch_hs_gwflow.py). Carrying oldSurfArea needs a hotstart format change; the test build passes it through a side file (patch_hs_oldsurf.py). The same suite shows that USEPA #140, closed and fixed on develop, is still in the 5.2.4 release: with two pollutants the restart reads a misaligned file and the pond restarts at 0.06 m instead of 2.47 m, with no message."},
    {"n": 33, "title": "A vegetative swale's outflow is not tied to its storage change, so a long runoff step can release several times the rain", "severity": "High for swales at wet steps of 5 minutes or more", "where": "lidproc.c 1125-1165 (swaleFluxRates), 314-321 (modpuls_solve call)", "status": "Proved in Lean; reproduced on SI decks and in a corpus LID deck; fixed in a test build", "text": ["swaleFluxRates sets SurfaceOutflow from Manning's equation at the depth of the solver's last trial, and that rate is booked for the whole step. The new volume comes from the modified Puls solve, so nothing makes the booked outflow equal inflow minus losses minus the storage change. At a 1-minute step the two agree; at 5 minutes or more the Manning rate at a deep trial depth, held for the step, releases far more than the swale held.", "Lean (closing_balances, steep_example): an outflow set to inflow − losses + (V0 − V1)/Δt closes the balance exactly for any step; the steep corpus example gives the reported surface runoff several times the rain under the stock rule."], "code": "/* lidproc.c 1142-1149, swaleFluxRates */\n            //... use Manning Eqn. to find outflow rate in cfs\n            SurfaceOutflow = theLidProc->surface.alpha * flowArea *\n                             pow(hydRadius, 2./3.);\n        }\n    }\n\n    //... net flux rate (dV/dt) in cfs\n    dVdT = surfInflow - SurfaceEvap - StorageExfil - SurfaceOutflow;", "table": {"head": ["SI swale deck, 50 mm rain, side slope 1", "Stock / balanced outflow"], "rows": [["Runoff continuity, 1-min wet step", "0.000% / 0.000%"], ["Runoff continuity, 5-min wet step", "−203.249% / −0.052%"], ["Runoff continuity, 30-min wet step", "−634.340% / −0.711%"], ["Surface runoff, 30-min wet step", "341.449 / 24.635 mm of 50 mm rain"], ["Corpus LID/lid2_vs_steep_slope.inp", "−946.807% / −0.193%"], ["Corpus EPA/LID_SI_Units.inp", "−693.056% / −17.964%"]]}, "after": "The fix (engine/swale/patch_swale.py, patch 16) saves the swale volume at the start of the step and, after the solve, sets the outflow to the step's balance, never below zero, and clips the depth at the rim, since the balanced outflow already holds any water above it. The first version had two faults of its own, found when it made 11 models in the wider corpus worse (CON-19_swale +48.635% → −11,462.166%): it read the start volume from xOld, a local work array that lidproc_getOutflow never fills, and it let getSurfaceOverflowRate count rim overflow a second time. Corrected, it changes 3 of the 26 swale models in the wider corpus, all toward zero, and none the wrong way. No USEPA issue covers it; #243 and #244 are next to it but different."},
    { n: 32, title: "A Type 3 pump curve that rises with head gives a negative dq/dh, which can reverse a surcharged node's depth step",
      severity: "High where it occurs (Type 3 or 5 curves rising with head)", where: "link.c 1595-1607 (link_getInflow), dynwave.c updateNodeFlows and setNodeDepth", status: "Proved in Lean; found in an OWA test deck; fixed in a test build",
      text: [
        "link.c computes a Type 3 pump's dq/dh as the curve's slope with the sign reversed, on the stated assumption that flow falls as head rises, and dynwave.c adds it to the sum of dq/dh at both of the pump's nodes. Nothing in the input checks makes the curve fall. When it rises, the pump's dq/dh is negative; at a surcharged node it can outweigh the conduits and make the sum negative, and the node's depth step (net inflow / sum of dq/dh) then goes the wrong way.",
        "Lean (step_reverses, owa_example, clamp_keeps_positive): with a negative sum, more inflow gives a lower head; at the OWA node the conduits give 2.116 and 2.497 ft2/s and the pump −11.765, a negative sum; with the pump term kept at 0 or above the sum stays positive.",
      ],
      code: "/* link.c 1595-1607 */\n      case PUMP3_CURVE:\n      case PUMP5_CURVE:\n          ...\n          qIn = table_lookup(&Curve[m], head) / UCF(FLOW);\n\n          // --- compute dQ/dh (slope of pump curve) and\n          //     reverse sign since flow decreases with increasing head\n          Link[j].dqdh = -table_getSlope(&Curve[m], head) *\n              UCF(LENGTH) / UCF(FLOW) / s;",
      table: { head: ["OWA EXTRAN extran7_type3_high_pump_rate (curve 211 cfs at 8 ft to 811 at 100 ft)", "Stock / pump dq/dh not below 0"], rows: [
        ["Flow routing continuity", "−220.034% / −0.106%"], ["External outflow (inflow 33.470 acre-ft)", "98.843 / 33.419 acre-ft"],
        ["Steps with a negative dq/dh sum at discharge node 15009", "1,436 of 1,439 / none"], ["Other corpus models changed by the test fix", "exam1 −0.053 → 0.005%; extran7_rules no change at 3 decimals"]] },
      after: "Found by the corpus run, not by reading the code: the proportional pump rule happened to avoid it, and the one-line change above isolates the cause. Six of the 288 small models have a Type 3 curve that rises with head. A curve that rises with head is unusual for a real pump, so rejecting or warning about it at input may be the better fix. No matching USEPA issue was found; a draft is in docs/issues/pump3-rising-curve-dqdh.md." },
    { n: 31, title: "An on-sag inlet under dynamic wave can capture water that is not there",
      severity: "High (on-sag inlets, dynamic wave)", where: "inlet.c 633-645 (inlet_findCapturedFlows)", status: "Proved in Lean; confirmed in the engine and fixed in a test build",
      text: [
        "An on-sag inlet's capture is computed from the depth at the bypass node alone (HEC-22 weir and orifice equations). The limit that keeps it to the node's inflow plus stored water is applied only when the routing is not dynamic wave. Under dynamic wave the capture is subtracted from the bypass node as negative lateral flow and added to the sewer node in full; when it is more than the bypass node has, that node's depth is clamped at zero and the difference is created.",
        "Lean (limited_le, dw_creates): with the limit, capture never exceeds what is available; without it, 2 m3/s captured from a node receiving 1 m3/s creates 1 m3/s.",
      ],
      code: "/* inlet.c 607-611 */\n            q = Node[j].inflow;\n            inlet->flowCapture = getOnSagCapturedFlow(inlet, q, Node[j].newDepth);\n/* inlet.c 633-638 */\n        if (RouteModel != DW && getInletPlacement(inlet, j) == ON_SAG)\n        {\n            q = Node[j].newVolume / tStep;\n            q += MAX(Node[j].inflow, 0.0);\n            if (InletFlow[j] > q)\n                inlet->flowCapture *= q / InletFlow[j];",
      table: { head: ["Street ramped to 1.0 m3/s into a sag, 1 s steps, 2 h", "Captured at most / continuity: stock", "Limit applied under DW too"], rows: [
        ["Grate (P_BAR-50), two-sided street", "2.027 m3/s / −37.185%", "1.000 m3/s / −0.128%"],
        ["Combination grate + curb, one-sided street", "2.903 m3/s / −44.685%", "1.000 m3/s / −0.103%"],
        ["Curb opening, two-sided street", "0.870 m3/s / −2.380%", "0.870 m3/s / −0.110%"],
        ["Slotted drain, two-sided street", "0.501 m3/s / 0.057%", "0.501 m3/s / −0.051%"],
        ["Same grate deck under kinematic wave (limit applies)", "0.274 m3/s / −0.016%", ""],
        ["Grate with ALLOW_PONDING and 100 m2 ponded area", "2.027 m3/s / −36.912%", ""]] },
      after: "On-grade inlets are limited by the approach flow and were clean in every design and street tested (continuity −0.11% to −0.18%). The same line is on develop (commit 07c371f). The test fix removes the RouteModel != DW condition and, for a junction under dynamic wave, takes its stored water as depth × surface area. Sources: engine/inlets/run.sh, results.txt." },
    { n: 28, title: "A kinematic wave conduit above full flow passes its whole inflow on while the node also floods the excess",
      severity: "High (KW models that flood)", where: "kinwave.c 112, 128-136, 153 (kinwave_execute)", status: "Proved in Lean; confirmed in the engine and fixed in a test build",
      text: [
        "When the inflow reaches full flow, kinwave_execute sets the inlet area to full but solves the continuity equation with the uncapped inflow; only afterwards does it cap the inflow it books for the conduit. flowrout.c floods the excess at the upstream node based on that capped value, so above full flow the excess is both flooded and sent down the conduit.",
        "Lean (kw_steady_outflow, kw_steady_excess, kw_steady_capped): at a steady state the outflow is WX·qin + (1 − WX)·q1, so with the booked inflow capped at 1 the conduit puts out WX·(qin − 1) more than it takes in; capped before the solve, it puts out exactly 1. With WX = 0.6 and qin = 1.0575 that is 1.0345 Qfull; the engine gives 1.0344.",
      ],
      code: "/* kinwave.c 111-115 */\n    // --- use full area when inlet flow >= full flow\n    if ( qin >= 1.0 ) ain = 1.0;\n/* kinwave.c 130-136: qin enters C2 uncapped */\n        C2   = C2 + (1.0 - WX) / WX * dq - qin;\n/* kinwave.c 152-153 */\n        qout = Beta1 * xsect_getSofA(pXsect, aout*Afull);\n        if ( qin > 1.0 ) qin = 1.0;",
      table: { head: ["Five-shape KW chain, pulse peak (m3/s)", "Routing continuity: stock / inflow capped before the solve"], rows: [
        ["0.5 (no conduit full, control)", "0.226% / 0.226%"], ["0.8 (egg conduit at capacity)", "−2.033% / 0.077%"], ["1.8 (first conduit at capacity)", "−2.000% / −0.056%"]] },
      after: "The per-conduit ledger at peak 0.8 shows the egg conduit putting out 189 m3 more than it took in (370 m3 at peak 1.8), and every other conduit within 6 m3. The Newton solve did not fail once in 73,189 calls over 16 runs (at most 14 evaluations), and all four divider types conserve flow and follow their rules exactly at every step; the OVERFLOW divider never diverted in these decks, because flow above the main branch's capacity was already flooded upstream. The line is unchanged on develop." },
    { n: 29, title: "Snow plowed to another subcatchment is scaled by area fractions only, so it grows or shrinks with the area ratio",
      severity: "Medium (plowing to a subcatchment of a different size)", where: "snow.c 436-446 (snow_plowSnow)", status: "Proved in Lean; confirmed in the engine and fixed in a test build",
      text: [
        "The snow sent to another subcatchment is added to that subcatchment's pervious depth as sfrac × excess × (this subcatchment's plowable fraction ÷ the other's pervious fraction). The two subcatchments' areas never enter, so the volume that arrives is the volume that left times A_other / A_this.",
        "Lean (plow_created): the water created is the moved volume times (A_m − A_j)/A_j; plow_example: 5 ha to 20 ha arrives four times over.",
      ],
      code: "/* snow.c 436-446 */\n                if ( Subcatch[m].snowpack )\n                {\n                    f = Subcatch[m].snowpack->fArea[SNOW_PERV];\n                } \n                else f = 0.0; \n                if ( f > 0.0 )\n                {\n                    f = snowpack->fArea[SNOW_PLOWABLE] / f;\n                    Subcatch[m].snowpack->wsnow[SNOW_PERV] +=\n                        Snowmelt[k].sfrac[4] * exc * f;",
      table: { head: ["Four subcatchments, 20 days of snow and thaw", "Runoff continuity: stock / volume moved"], rows: [
        ["Plowing within each subcatchment (control)", "−0.005% / −0.005%"], ["0.3 of plowed snow to S3, all 5 ha", "−0.005% / −0.005%"],
        ["Same, S3 at 20 ha", "−1.331% (531 m3 created) / −0.004%"], ["Same, with areal depletion curves", "−1.331% / −0.004%"]] },
      after: "Areal depletion curves changed nothing in the balance, and the Lean cold-content and melt routing still match every engine call with plowing on. The line is unchanged on develop." },
    { n: 30, title: "A concentration-type treatment expression at a storage unit is reapplied every routing step",
      severity: "Medium (C = ... treatment at storage units)", where: "treatmnt.c (treatmnt_treat), qualrout.c 137", status: "Proved in Lean (steady state); confirmed in the engine",
      text: [
        "A removal-type expression (R = ...) is applied to the inflow concentration. A concentration-type expression (C = ...) is applied to the node's mixed concentration, every routing step. At a storage unit the mixed concentration already holds last step's treated water, so C = 0.25 TSS compounds: the pond does not settle at a quarter of the inflow concentration but near zero, at a value that depends on the routing step.",
        "Lean (concen_steady): the steady concentration solves c (V + Q dt − r V) = r cin Q dt. For the test pond (456 m3, 0.2 m3/s, 100 mg/L) that is 25/343 = 0.073 mg/L at a 5 s step and 25/58 = 0.431 mg/L at 30 s, which is what the engine gives at each step (concen_example).",
      ],
      code: "/* treatmnt.c (treatmnt_treat) */\n        // --- concentration-type equations get applied to nodal concentration\n        else\n        {\n            cOut = (1.0 - R[p]) * Node[j].newQual[p];\n        }",
      table: { head: ["Pond, 0.2 m3/s at 100 mg/L, 2 days", "Outfall TSS at the end: 5 s / 30 s routing step"], rows: [
        ["R = 0.6 (removal type)", "40.000 / 40.000 mg/L (hand 40)"], ["C = 0.25 * TSS (concentration type)", "0.073 / 0.431 mg/L (formula 0.073 / 0.431; as written, 25)"],
        ["R = 1 - EXP(-0.5 * HRT)", "72.882 / 72.882 mg/L (hand at the final depth 72.857)"]] },
      after: "Quality continuity closes in every case (0.006% to 0.042%), so the report shows nothing. Whether C = ... at a storage unit is meant to act on the pond or on the inflow is a documentation question as much as a code one; as written it depends on the routing step by a factor of six here. (An earlier run gave 0.219 mg/L at a nominal 30 s because VARIABLE_STEP was on and the step had fallen to about 15 s; the decks now fix the step.) Buildup, checked in the same suite, is exact: POW, EXP and SAT give 126.491, 475.106 and 384.615 kg after 10 dry days at 1 h, 6 h and 1 day dry steps, the analytic values; Lean proves the SAT round trip exact (sat_roundtrip)." },
    { n: 23, title: "RDII tags rain with the month of the RDII step, not the month it fell in",
      severity: "Low to medium (monthly unit hydrographs, storms across a month end)", where: "rdii.c 1182, 1219 (getRainfall)", status: "Proved in Lean; confirmed in the engine and fixed in a test build",
      text: [
        "getRainfall sets month from the current RDII date once, then catches the gage up interval by interval. Each interval's rain is stored with that month, which later picks the month's R, T and K. When the catch-up crosses a month boundary, the last intervals of the old month get the new month's hydrograph. applyIA, two lines earlier, already uses the gage date.",
        "Lean (month_tag_ratio): with R = 0.10 in January and 0.05 in February, four 2 mm blocks each side of midnight and one January block read in the February step, the made depth is 11/12 of the hand depth.",
      ],
      code: "/* rdii.c 1182 */\n    month = datetime_monthOfYear(currentDate) - 1;\n/* rdii.c 1219 */\n                UHGroup[j].uh[k].pastMonth[i] = (char)month;",
      table: { head: ["8 mm/h, 23:00 31 Jan to 01:00 1 Feb, 15-min gage", "RDII made / hand R × rain (m3)"], rows: [
        ["Stock", "550 / 600 (0.917)"], ["Month taken from the gage date (rdii_m.c)", "600 / 600 (1.000)"], ["Same R both months (control)", "equal (month_tag_harmless)"]] },
      after: "The fix is one line: datetime_monthOfYear(gageDate) - 1 inside the loop. The size of the error is one gage interval's rain times the difference in R between the two months." },
    { n: 24, title: "A CLOCKTIME premise at midnight can be skipped: its window does not wrap",
      severity: "Low to medium (time-of-day rules near 00:00)", where: "controls.c 511, 1273, 1405-1411 (compareTimes)", status: "Proved in Lean; confirmed in the engine",
      text: [
        "CurrentTime is the fraction of the day, in [0, 1). A CLOCKTIME = 00:00:00 premise is true when it lies in [−h/2, +h/2). Values just before midnight are near 1, not near 0, so only a step that lands in [0, h/2) after midnight can fire the rule. A step that straddles midnight with less than h/2 on the far side skips it.",
        "Lean (clock_before_midnight_never): no time of day from h/2 up to midnight matches a 00:00:00 rule. With a 7 s step at clock 86,398 s then 5 s, neither matches (clock_7s_example); measured round the day, 86,398 does (clock_7s_wrapped).",
      ],
      code: "/* controls.c 511 */\n    CurrentTime = currentTime - floor(currentTime);\n/* controls.c 1405-1411 (compareTimes) */\n    if ( relation == EQ )\n    {\n        if ( lhsValue >= rhsValue - halfStep\n        &&   lhsValue < rhsValue + halfStep ) return TRUE;\n        return FALSE;\n    }",
      table: { head: ["Pond and orifice, 7 s fixed routing step, about 25 h", "Actions taken"], rows: [
        ["Start 00:00:04, CLOCKTIME = 00:00:00 (first step at clock 4 s; next midnight crossed between 86,398 s and 5 s)", "0"], ["Start 00:00:01, CLOCKTIME = 00:00:00 (control)", "1"],
        ["Start 00:00:04, CLOCKTIME = 12:00:00 (control)", "1"], ["Start 00:00:01, CLOCKTIME = 12:00:00 (control)", "1"]] },
      after: "Comparing the distance round the day would close it. The same half-routing-step window is the cause of finding 15." },
    { n: 25, title: "The RTK unit hydrograph ordinates do not sum to R unless the rain interval divides both limbs",
      severity: "Medium to high (short limbs, coarse wet steps)", where: "rdii.c 1393-1398 (getUnitHydRdii), 1024 and 1386 (ordinate count)", status: "Proved in Lean (68 theorems, rdii/); confirmed in EPA 5.2.4 and OpenSWMM 6.0.0-alpha.4; a conserving option tested in SWMM6",
      text: [
        "The engine samples each triangle at the mid-point of each rain interval and stops after tBase / interval whole intervals. For one unit of excess rain it returns R × S with S = 1 + d²/(tPeak·t2) − e²/(tBase·t2), t2 = tBase − tPeak, where d is the distance from the peak to the nearest interval boundary and e = tBase mod interval. The first term is a mid-point sample of the peak interval, which overestimates its mean. The second is the sliver past the last whole interval, which is never sampled.",
        "Lean (uhSum_closed, engine_sum, engine_exact_of_dvd, exact_iff, engine_bounds): S = 1 exactly when the interval divides tPeak and tBase, and more generally exactly when d²·tBase = e²·tPeak. OpenSWMM 6's uhOrdinate is proved equal to 5.2.4's at every t (uhOrd6_eq), and the two engines write byte-identical RDII files on all 13 decks.",
      ],
      code: "/* rdii.c 1393-1398 (getUnitHydRdii) */\n            // --- find mid-point time of UH period in seconds\n            t = ((double)(p) - 0.5) * (double)rainInterval;\n\n            // --- convolute rain volume with UH ordinate\n            u = getUnitHydOrd(j, m, k, t) * UnitHyd[j].r[m][k];\n            rdii += u * v;\n/* rdii.c 1024 */\n        n = (UnitHyd[i].tBase[m][k] / rainInterval) + 1;",
      table: { head: ["1000 ha, 10 mm/h for 1 h, R 0.1, one triangle", "Exact S (Lean) / engine S", "CONSERVING (SWMM6)"], rows: [
        ["T 1 h, K 2, 5 min (control)", "1 / 1.0000004", "1.0000004"], ["T 0.125 h, K 1, 5 min", "10/9 / 1.1111116", "1.0000004"],
        ["T 1 h, K 1.9, 1 h", "470/551 / 0.8529949", "1.0000004"], ["T 0.658 h, K 0.506, 20 min", "6400/9401 / 0.6807789", "1.0000004"],
        ["T 1.2 h, K 2, 5 min (typical)", "1.000355 / 1.0003552", "1.0000004"]] },
      after: "Routing continuity stays within ±0.54% on all 13 decks, so it cannot see this. The report's RDII Ratio does show it (0.111 for R = 0.100) if the reader knows R. On a grid of 6,496 T, K pairs, a 5-minute wet step puts 25 more than 1% out and a 1-hour step 1,515. The fix is a SWMM6 option, RDII_UH_METHOD CONSERVING, off by default. It gives each period the triangle's area over its interval, and Lean proves it sums to exactly 1 (v6_conserving_exact). With the option absent, the patched engine's files are byte-identical to the unpatched engine's. It is a patch file in rdii/swmm6-option, not proposed upstream. Full write-up: rdii/README.md." },
    { n: 26, title: "RTK tBase is truncated to the second and loses one in 17% of a T, K grid",
      severity: "Low", where: "rdii.c 376-378", status: "Measured in doubles; one deck in the engine",
      text: ["0.15 × (1 + 2) × 3600 is 1619.9999999999998 in doubles, so (long) gives 1619, not 1620. On the 6,496-pair grid tBase comes out a second short in 1,134 pairs. Where it lands on an interval boundary, the last ordinate drops out: deck H loses 1.83% of R (engine S 0.9816588; with 1620 it is exact). Rounding would remove it."],
      code: "/* rdii.c 376-378 */\n        tBase = t * (1.0 + k);                              // hours\n        UnitHyd[j].tPeak[m][i] = (long)(t * 3600.);         // seconds\n        UnitHyd[j].tBase[m][i] = (long)(tBase * 3600.);     // seconds" },
    { n: 27, title: "RTK accepts K = 0 and K < 0 without a warning",
      severity: "Low", where: "rdii.c 836-852 (validateRdii)", status: "Proved for the deck values in Lean; confirmed in the engine",
      text: ["validateRdii checks only that tPeak and R are not negative. K = 0 runs clean and returns 31% of R (25/81, uhSum_K0); K = −0.5 runs clean and returns 50% (ex_negK). OpenSWMM 6 accepts K < 0 knowingly, for parity, and cites a model that uses it."],
      code: "/* rdii.c 836-852 (validateRdii) */\n                if ( UnitHyd[j].tPeak[m][k] < 0.0 )\n...\n                if ( UnitHyd[j].r[m][k] < 0.0 )" },
    { n: 6, title: "Two pumps on one wet well can pump twice the inflow, and pump order changes results",
      severity: "High", where: "dynwave.c 487-493 (getModPumpFlow)", status: "Proved by counterexample in Lean; confirmed in the engine",
      text: [
        "When a wet well would run dry, each type 2, 3 or 4 pump returns the node's whole inflow, without counting what other pumps on the same node already take. The non-conduit loop also adds each pump's flow into the node before the next pump looks, so the result depends on the order of the [PUMPS] lines.",
        "Lean (exact arithmetic): an empty wet well gets 0.10 m3/s; pumps want 0.08 and 0.05. One order gives (0.08, 0.10), the other (0.10, 0.05). Both total more than the 0.10 coming in.",
      ],
      code: "/* dynwave.c 490-493 */\n         newNetInflow = Node[j].inflow - Node[j].outflow - q;\n         netFlowVolume = 0.5 * (Node[j].oldNetInflow + newNetInflow ) * dt;\n         y = Node[j].oldDepth + netFlowVolume / Xnode[j].newSurfArea;\n         if ( y <= 0.0 ) return Node[j].inflow;",
      table: { head: ["Wet well, pumps (SI, 4 h, 800.4 m3 in)", "Pumped out / continuity: stock", "Fixed (first come, first served)"], rows: [
        ["Junction, one pump (control)", "735.5 m3 + 64.9 flooded / −0.011%", "identical"],
        ["Junction, two pumps, either order", "1,600.8 m3 / −99.951%", "800.4 m3 / −0.008%"],
        ["Junction, two pumps, type 3 head curves", "1,600.8 m3 / −99.951%", "800.4 m3 / −0.008%"],
        ["Junction, three pumps, with or without a gravity weir", "2,401.2 m3 / −199.895%", "800.4 m3 / −0.008%"],
        ["Junction, three pumps of 0.03, 0.02, 0.01 m3/s, gravity weir spilling", "2,401.2 m3 / −199.895%", "imbalance 0.088 m3 in 465 steps / −0.025%"],
        ["Storage unit, one pump (control)", "imbalance −0.065 m3 / −0.060%", "identical"],
        ["Storage unit, two pumps, either order", "1,246.3 m3 / −55.690%", "800.4 m3 / −0.008%"],
        ["Storage unit, three pumps", "1,703.5 m3 / −112.777%", "800.4 m3 / −0.008%"],
        ["Storage unit, three small pumps, gravity weir spilling", "949.8 m3 / −18.672%", "imbalance 0.012 m3 / −0.038%"]] },
      after: "The per-step ledger (pump_main.c) adds up inflow, every outflow, flooding and the change in stored volume at every routing step: the stock engine overdraws at every step with two or more pumps on a junction, and a 0.01 m3/s pump on a junction that would run dry returns the node's whole inflow, whatever its curve. Two fixes were built. The first lets a pump take only what is left at its wet well after the outflows already assigned there (first come, first served): it conserves water, but P1's flow changes with the order of the [PUMPS] lines at all 2,879 steps. The second (dynwave_p.c) is the proportional rule proved in Lean for any number of pumps (shareN_le, shareN_perm): every pump's curve flow is found first, and if together they ask for more than the wet well has, each gets the same fraction. It balances every case above to 0.000 m3, leaves the gravity-weir case at 0.020 m3, and P1's flow is identical in either order at every step. The one-pump junction control moves slightly (imbalance 0.204 against 0.366 m3). Earlier runs: swapping the two [PUMPS] lines changed pump flows in 117 of 2,881 steps by up to 0.37%. In the corpus run the proportional rule also turned OWA's extran7_type3_high_pump_rate from −220.034% to −0.078%, but a node-by-node ledger showed the wet well itself balances (pump flow equals inflow); the error is at the pump's discharge node and comes from the pump's dq/dh, finding 32. Patch 24 (engine/pumps/patch_storcap.py) is the conserving part on its own: getModPumpFlow's storage cap and its junction dry-well branch now subtract Node[j].outflow, the water already leaving the well. On the finding 6 decks it matches the proportional rule's continuity (two pumps on a junction −99.951% → −0.008%, three −199.895% → −0.036%, two on a storage unit −55.690% → −0.008%), but each pump's share still depends on link order. On 393 storage-well pump models it changes 25: 8 errors better (vsp_pump_si_units −11.528% → +0.245%, 1174_H_Elements −5.556% → +0.007%) and 2 worse (air_release_valve in two folders, 99.98% non-converging). The junction branch changes 4 of 81 junction-pump models, by 0.001 points. The proportional rule stays experimental for LONGDA3's junction cap (+3.1 points). OpenSWMM 6 alpha.4 gives −11.528% on vsp_pump_si_units." },
    { n: 22, title: "Any continuity imbalance under 1 ft3 is reported as 0.000%, whatever the model's size",
      severity: "High for small and laboratory models", where: "massbal.c 732, 840, 888 (getRunoffError, getGwaterError, getFlowError)", status: "Proved in Lean; confirmed in the engine",
      text: [
        "The runoff, groundwater and flow routing continuity checks set the error to TINY (printed 0.000) when the absolute imbalance is under 1 ft3 (0.028 m3), before dividing by the inflow. A model whose whole inflow is a few cubic feet can lose a large fraction of it and still report zero.",
        "Lean (pctError_small_model): 5.297 ft3 in and 4.917 ft3 out and stored, a 7.2% imbalance, gives TINY; the same totals a hundred times larger give the 7.2% (pctError_scaled).",
      ],
      code: "/* massbal.c 888-899 (massbal_getFlowError) */\n    FlowTotals.pctError = 0.0;\n    if ( fabs(totalInflow - totalOutflow) < 1.0 )\n    {\n        FlowTotals.pctError = TINY;\n    }\n    else if ( fabs(totalInflow) > 0.0 )\n    {\n        FlowTotals.pctError = 100.0 * (1.0 - totalOutflow / totalInflow);\n    }",
      table: { head: ["Lab flume: three 2 m, 50 mm pipes, 0.5 L/s for 5 min", "Value"], rows: [
        ["External inflow", "0.1500 m3"], ["Outflow + storage gained", "0.1392 m3"], ["Actual imbalance", "7.2%"], ["Reported continuity error", "0.000%"]] },
      after: "The volume table cannot show it either: at this scale every row prints 0.000 hectare-m and 0.000 10^6 ltr. A relative test (or a cut-off scaled to the inflow) would report it." },
    { n: 21, title: "Hargreaves evaporation is NaN above the Arctic Circle near the solstices",
      severity: "High (latitudes above about 66.5°)", where: "climate.c 998 (getTempEvap)", status: "Proved in Lean; confirmed in the engine",
      text: [
        "getTempEvap computes the sunset hour angle as acos(-tan(phi)*tan(del)) without the clamp updateTempTimes applies to the same expression. When the sun does not set (or rise), the argument leaves [-1, 1], acos returns NaN, and so does the evaporation rate.",
        "Lean (sunset_arg_out_of_domain): at 70° latitude and the June declination the argument is about -1.19; at 60° it stays inside (sunset_arg_60).",
      ],
      code: "/* climate.c 996-998 (getTempEvap) */\n    double phi = Temp.anglat*2.0*PI/360.0;       //latitude angle (rad)\n    double del = 0.4093*sin(a*(284.+(double)day)); //solar declination angle (rad)\n    double omega = acos(-tan(phi)*tan(del));     //sunset hour angle (rad)",
      table: { head: ["8 subcatchments, 18-21 June, EVAPORATION TEMPERATURE", "Evaporation / surface runoff / continuity / messages"], rows: [
        ["Latitude 60°", "3.201 mm / 35.701 mm / -0.148% / 0"], ["Latitude 70°", "nan / 0.000 mm / nan / 0"]] },
      after: "Tromsø, Murmansk and Alaska's North Slope are inside this band for weeks around each solstice. Clamping the argument as updateTempTimes does fixes it." },
    { n: 20, title: "A monthly evaporation adjustment can make evaporation negative, adding water",
      severity: "Medium", where: "climate.c 910 (setEvap)", status: "Proved in Lean; confirmed in the engine",
      text: [
        "setEvap adds the [ADJUSTMENTS] EVAPORATION value to the rate with no floor. Storage units and conduits only evaporate when the rate is positive, but subcatchments, LIDs and groundwater use it as it is, so a negative rate condenses water onto the surface.",
        "Lean (negative_evap_adds_water): with a negative rate the surface evaporation is that rate.",
      ],
      code: "/* climate.c 910 (setEvap) */\n    Evap.rate += Adjust.evap[mon-1];",
      table: { head: ["8 Horton subcatchments, 3 days, 1 mm/day evaporation", "Evaporation / surface runoff / continuity"], rows: [
        ["No adjustment", "1.225 mm / 37.099 mm / -0.144%"], ["Adjustment -3 mm/day", "-6.000 mm / 42.681 mm / -0.128%"]] },
      after: "Runoff rises 15% from evaporation that adds water, and continuity stays clean because the loss is booked as negative." },
    { n: 19, title: "A submerged bottom orifice counts the tailwater twice, and its head chatters at hCrit",
      severity: "Medium", where: "link.c 1859-1867 and 1928-1932 (orifice_getInflow)", status: "Proved in Lean; confirmed in the engine and fixed in a test build",
      text: [
        "With the tailwater above the crest, a bottom orifice already takes its head as h1 - h2. Below hCrit it then also multiplies the weir equation by Villemonte's factor, which accounts for the tailwater a second time. At hCrit the orifice equation takes over without the factor, so the flow jumps there, as in finding 13.",
        "Lean: at head = hCrit the flow is exactly cOrif·sqrt(hCrit) (bottomOrifice_at_hCrit); just below it is cWeir·f^1.5·V (bottomOrifice_below_hCrit).",
      ],
      code: "/* link.c 1859-1867 (orifice_getInflow, bottom orifice) */\n        hcrest = Node[n1].invertElev + Link[j].offset1;\n        if (h1 < hcrest) head = 0.0;\n        else if (h2 > hcrest) head = h1 - h2;\n        else head = h1 - hcrest;\n        f = head / Orifice[k].hCrit;\n/* link.c 1928-1932 */\n    if ( f < 1.0 && h2 > hcrest )\n    {\n        ratio = (h2 - hcrest) / (h1 - hcrest);\n        q *= pow( (1.0 - pow(ratio, 1.5)), 0.385);\n    }",
      table: { head: ["0.3 m bottom orifice, inflow to 0.3 m3/s, 1 s steps", "Crossings of hCrit / time within 2 mm"], rows: [
        ["Tailwater 0.2 m above crest, stock", "305 / 22 min"], ["Same, no factor on top of h1 - h2", "1 / 3 min"]] },
      after: "Skipping Villemonte's factor for bottom orifices (their head already uses h2) removes the chatter." },
    { n: 17, title: "PID control runs on the routing step when rules run every RULE_STEP",
      severity: "Medium to high (PID with RULE_STEP set)", where: "routing.c 279-283; controls.c 1105, 1111-1165 (getPIDSetting)", status: "Proved in Lean; confirmed in the engine and fixed in a test build",
      text: [
        "Routing passes the routing step to controls_evaluate even when the rules are evaluated only every RULE_STEP, and getPIDSetting uses it as the time since the last update. The integral term per evaluation is then RULE_STEP / routing step times too small, and the derivative term that many times too large.",
        "Lean (pid_dt_scaling): with rule step n·h, the integral term for the elapsed time is n times the one computed, and the derivative term computed is n times the one for the elapsed time. Same root as finding 15.",
      ],
      code: "/* routing.c 279-283 */\n    if (RuleStep == 0 || fabs(NewRoutingTime - NewRuleTime) < 1.0)\n    {  \n        controls_evaluate(currentDate, currentDate - StartDateTime,\n            routingStep / SECperDAY);\n    }\n/* controls.c 1146-1150 (getPIDSetting) */\n    p = (e0 - a->e1);\n    if ( a->ki == 0.0 ) i = 0.0;\n    else i = e0 * dt / a->ki;\n    d = a->kd * (e0 - 2.0*a->e1 + a->e2) / dt;\n    update = a->kp * (p + i + d);",
      table: { head: ["PID kp -0.5, ki 10 min, pond setpoint 2 m, 5 s routing", "Depth at 3 h / 12 h: stock vs rule-step time passed"], rows: [
        ["RULE_STEP 0 (every step)", "2.095 / 2.024 m, identical"], ["RULE_STEP 1 min", "1.480 / 2.000 m vs 2.061 / 1.997 m"],
        ["RULE_STEP 5 min", "0.839 / 1.533 m vs 2.031 / 1.999 m"], ["RULE_STEP 15 min", "0.575 / 1.131 m vs 2.077 / 1.999 m"]] },
      after: "With the rule-step time passed, the same gains behave the same at every RULE_STEP (settled within 2 cm by 8.2 to 8.8 h). Stock, a 15-minute RULE_STEP leaves the pond 0.87 m short of its setpoint after 12 hours. With a derivative term (kd 0.5 min), from 6 to 12 h: RULE_STEP 5 min stock 0.39 to 0.44 m with the setting swinging 0 to 1, fixed 1.97 to 2.05 m with the setting 0.15 to 0.24; 15 min the same pattern. At RULE_STEP 0 both bang between 0 and 1 (kd is too strong for every step). A second deck sends the inflow (0.3 m3/s, stepping to 0.5 every 4 h) through a 20 m pipe with VARIABLE_STEP 0.75, so the routing step runs from 0.05 to 4.4 s. From 6 to 12 h, with a 5-minute RULE_STEP: stock 0.61 to 1.53 m (kd 0) and 0.41 to 0.70 m (kd 0.5); with the rule-step time passed, 1.80 to 2.21 m in both. The fix holds under a varying step." },
    { n: 18, title: "A partly open V-notch weir corrects its rectangular centre for submergence with the triangle's exponent",
      severity: "Low", where: "link.c 2309 (weir_getInflow); 2360-2361 (weir_getFlow)", status: "Proved in Lean (structural); confirmed in the engine and fixed in a test build",
      text: [
        "When a V-notch weir's setting is below 1, weir_getFlow treats the opening as a trapezoid: a rectangular centre (q1, h^1.5) plus two triangles (q2, h^2.5). weir_getInflow's Villemonte correction for q1 still uses weirPower[VNOTCH_WEIR] = 2.5, so a submerged, partly open V-notch passes too much flow.",
        "Lean (vnotch_exponents): the flow exponent and the submergence exponent for q1 agree exactly when the weir is fully open.",
      ],
      code: "/* link.c 2360-2361 (weir_getFlow) */\n    if ( wType == VNOTCH_WEIR &&\n         Link[j].setting < 1.0 ) wType = TRAPEZOIDAL_WEIR;\n/* link.c 2309 (weir_getInflow) */\n        q1 *= pow( (1.0 - pow(ratio, weirPower[Weir[k].type])), 0.385);",
      table: { head: ["V-notch, upstream at 10.9 m", "Flow: stock / 1.5 exponent for q1"], rows: [
        ["Fully open, tailwater 0.25 m above crest", "0.1209 / 0.1209 m3/s"], ["Setting 0.75, tailwater 0.25 m above", "0.0421 / 0.0383 m3/s (+9.8%)"],
        ["Setting 0.6, tailwater 0.3 m above", "0.0461 / 0.0413 m3/s (+11.8%)"]] },
      after: "Only partly open, submerged V-notch weirs are affected. The side-flow weir has the same mismatch in reverse flow: its q1 follows the transverse L·h^1.5, but the correction uses 5/3 (sideflow_reverse_mismatch). Run in the engine (engine/regulators/run.sh), a side-flow weir draining backwards passes the same 0.994 m3/s peak with 2.9 mm (tailwater 0.3 m below crest), 6.0 mm (0.2 m above) and 6.8 mm (0.35 m above) less head than with 1.5 in the correction: a small effect." },
    { n: 16, title: "A grate inlet can capture negative flow on steep streets",
      severity: "Low (steep streets, low splash velocity)", where: "inlet.c 1462 (getGrateInletCapture)", status: "Proved in Lean; confirmed in the engine and fixed in a test build",
      text: [
        "HEC-22's frontal capture ratio Rf = 1 - 0.09 (V - Vo) is applied without a floor, so when the gutter velocity V exceeds the splash-over velocity Vo by more than about 11 ft/s (3.4 m/s), Rf is negative and the grate's capture Q (Rf Eo + Rs (1 - Eo)) can be too. The curb inlet routine clamps its efficiency to [0, 1]; the grate routine does not.",
        "Lean: a curb inlet's capture is always between 0 and the approach flow (curbCapture_bounds); a grate's is never negative while 0.09 (V - Vo) ≤ 1 (grateCapture_nonneg), and with all flow frontal and V - Vo = 20 it is -0.8 of the approach flow (grateCapture_negative).",
      ],
      code: "/* inlet.c 1462-1468 (getGrateInletCapture) */\n    if (V > Vo) Rf = 1.0 - 0.09 * (V - Vo);                //HEC-22 Eq(4-18)\n    if (Eo < 1.0)\n    {\n        Rs = 1.0 / (1.0 + (0.15 * pow(V, 1.8) /\n            Sx / pow(Lg, 2.3)));                          //HEC-22 Eq(4-19)\n    }\n    return Q * (Rf * Eo + Rs * (1.0 - Eo));                //HEC-22 Eq(4-21)",
      table: { head: ["On-grade grate, street flow to 1.5 m3/s, 2 h, 1 s steps", "Negative-capture steps / captured volume / flow continuity"], rows: [
        ["2% street, P-BAR-50", "0 / 1,766 m3 / -0.18%"], ["20% street, P-BAR-50", "0 / 1,823 m3 / -0.21%"],
        ["20% street, generic grate, splash velocity 0.3 m/s (stock)", "1,865 / 140 m3 / -0.85%"],
        ["Same, Rf floored at 0 (fixed)", "0 / 207 m3 / -0.17%"]] },
      after: "The sewer node loses up to 0.043 m3/s to the street while the grate runs backwards. The standard grate types did not reach the threshold in these runs." },
    { n: 14, title: "Mitered culverts use ten times HDS-5's slope correction",
      severity: "Medium", where: "culvert.c 207-210 (culvert_getInflow)", status: "Proved in Lean; confirmed in the engine and fixed in a test build",
      text: [
        "FHWA HDS-5's inlet-control equations carry a slope term of -0.5S, and +0.7S for mitered inlets. SWMM moves it to the other side as scf, so HDS-5's mitered value is scf = -0.7S. The code has -7.0S for the three mitered codes (5, 37, 46).",
        "Lean: SWMM's mitered term is exactly ten times HDS-5's (culvertScf_mitered), so a mitered culvert needs 6.3 × S × D more headwater for the same submerged flow (submerged_mitered_shift). The unsubmerged Form 1 equation and the transition limit use the same scf and shift too.",
      ],
      code: "/* culvert.c 207-210 (culvert_getInflow) */\n    case 5:\n    case 37:\n    case 46: culvert.scf = -7.0 * Conduit[k].slope; break;\n    default: culvert.scf = 0.5 * Conduit[k].slope;",
      table: { head: ["Code 5, 0.9 m circular, 30 m, inflow to 2.5 m3/s", "Headwater at 1.5 m3/s: stock / -0.7S / 6.3 S D"], rows: [
        ["Slope 0.5%", "1.551 / 1.523 / 0.028 m"], ["Slope 2%", "1.646 / 1.532 / 0.113 m"], ["Slope 5%", "1.835 / 1.551 / 0.284 m"]] },
      table2: { head: ["Hand check, Q 1.5 m3/s, 0.9 m barrel, S 2%, Q/(A D^0.5) = 4.502", "HDS-5 by hand / stock / fixed (m)"], rows: [
        ["Code 1, square edge with headwall (non-mitered control)", "1.320 / 1.320 / 1.320"], ["Code 5, CMP mitered", "1.532 / 1.646 / 1.532"],
        ["Code 37, pipe arch mitered", "1.532 / 1.646 / 1.532"], ["Code 46, arch mitered", "1.550 / 1.664 / 1.551"]] },
      after: "The hand values use HDS-5 Appendix A directly (engine/culvert/handcheck.py). The develop branch (4 Nov 2026 copy) still has −7.0 with the comment \"-7 for mitered inlets\". An upstream issue is drafted in docs/issues/mitered-culvert-slope-term.md and not filed. The engine's headwater excess equals 6.3 S D to the millimetre at all three slopes. Peak pond level at 5%: 3.218 m stock against 2.934 m. Build 5.1.013 corrected the C coefficient for these inlets; the slope term was left." },
    { n: 15, title: "A TIME = control premise between rule evaluations never fires, and nothing says so",
      severity: "Medium", where: "controls.c 1273 (evaluatePremise); routing.c 279-283", status: "Proved in Lean; confirmed in the engine",
      text: [
        "Rules are evaluated only every RULE_STEP, but routing passes the routing step, and evaluatePremise compares SIMULATION TIME and CLOCK TIME premises within half of that step. A premise time that does not fall within half a routing step of a rule evaluation is never true.",
        "Lean (rule_time_missed): with a 5-minute rule step and a 5 s routing step, SIMULATION TIME = 0.1 (360 s) is tested at 0, 300, 600 s ... against a ±2.5 s window and is false at every evaluation. The same routing step reaches the PID controller; see finding 17.",
      ],
      code: "/* routing.c 279-283 */\n    if (RuleStep == 0 || fabs(NewRoutingTime - NewRuleTime) < 1.0)\n    {  \n        controls_evaluate(currentDate, currentDate - StartDateTime,\n            routingStep / SECperDAY);\n    }\n/* controls.c 1273 (evaluatePremise) */\n        return compareTimes(lhsValue, p->relation, rhsValue, tStep/2.0);",
      table: { head: ["Rule step, premise, 5 s routing step", "Actions taken / warnings"], rows: [
        ["Every step, TIME = 0.1 h", "1 (at 00:06:00) / 0"], ["5 min, TIME = 0.1 h", "0 / 0"], ["5 min, TIME = 0.25 h", "1 (at 00:15:00) / 0"],
        ["1 min, TIME = 0.1 h", "1 (at 00:06:00) / 0"], ["1 min, TIME = 0.11 h", "0 / 0"]] },
      after: "Using half the rule step as the window when RULE_STEP is set, or warning when a TIME premise is not a multiple of it, would close this." },
    { n: 13, title: "Orifices and surcharging weirs drop the submergence factor at the crown, and the level chatters there",
      severity: "Medium", where: "link.c 1896-1932 (orifice_getInflow); 2280-2306 (weir_getInflow); 2147-2161 (weir_validate)", status: "Proved in Lean; confirmed in the engine",
      text: [
        "Below the crown a side orifice uses the weir equation and, when the tailwater is above the crest, multiplies it by Villemonte's submergence factor (1 - r^1.5)^0.385. At the crown it switches to the orifice equation, whose coefficient was built to match the unsubmerged weir, and no factor is applied. A transverse weir that can surcharge does the same: cSurcharge is set from the unsubmerged weir flow at full height.",
        "Lean: with the tailwater between the crest and mid-opening, the side orifice gives exactly cWeir at the crown (sideOrifice_crown_jump), while just below it the flow is cWeir × f^1.5 × V (sideOrifice_below_crown); the surcharging weir gives exactly the unsubmerged weir flow at the crown (transWeir_crown). The flow therefore jumps by 1/V as the level crosses the crown.",
      ],
      code: "/* link.c 1928-1932 (orifice_getInflow) */\n    if ( f < 1.0 && h2 > hcrest )\n    {\n        ratio = (h2 - hcrest) / (h1 - hcrest);\n        q *= pow( (1.0 - pow(ratio, 1.5)), 0.385);\n    }\n/* link.c 2157-2161 (weir_validate) */\n    head = Link[j].xsect.yFull;\n    weir_getFlow(j, k, head, 1.0, FALSE, &q1, &q2);\n    q = q1 + q2;\n    head = head / 2.0;\n    Weir[k].cSurcharge = q / sqrt(head);",
      table: { head: ["Level rising through the crown, 1 s steps (SI)", "Crown crossings / time within 2 mm / flow range there"], rows: [
        ["Side orifice, tailwater 0.16 m above crest", "635 / 37.5 min / 0.454 to 0.518 m3/s"],
        ["Side orifice, tailwater below crest (control)", "1 / 4.4 min / 0.511 to 0.518 m3/s"],
        ["Surcharging weir, tailwater 0.16 m above crest", "555 / 32.8 min / 0.412 to 0.468 m3/s"],
        ["Surcharging weir, tailwater below crest (control)", "1 / 4.0 min / 0.462 to 0.468 m3/s"]] },
      after: "The upstream level sticks at the crown while the flow flips between the two formulas, about 6% apart here. Continuity is not affected; the hydrograph is. Bottom orifices have the same structure: head = h1 - h2 below hCrit and then the Villemonte factor on top." },
    { n: 12, title: "Rooftop disconnection with surface roughness 0 never drains or overflows",
      severity: "High (when roughness is 0)", where: "lidproc.c 481-485 (roofFluxRates); lid.c 1053, 1084", status: "Proved in Lean; confirmed in the engine and fixed in a test build",
      text: [
        "With surface roughness 0, lid.c sets the surface flow coefficient alpha to 0. roofFluxRates then calls getSurfaceOverflowRate and throws its result away, so SurfaceOutflow stays at the 0 it was set to before the solver ran, and the roof drain, MIN(capacity, SurfaceOutflow), takes nothing. canOverflow is FALSE for rooftop disconnection, so lidproc_getOutflow does not add the overflow afterwards either (it would only if the LID's width were 0).",
        "Lean (roofFlux_no_roughness): with alpha = 0 the drain and the surface outflow are 0 and the roof's storage rises at inflow less evaporation, at any depth. Every drop that is not evaporated stays on the roof.",
      ],
      code: "/* lidproc.c 481-485 (roofFluxRates) */\n    if ( theLidProc->surface.alpha > 0.0 )\n      SurfaceOutflow = getSurfaceOutflowRate(surfaceDepth);\n    else getSurfaceOverflowRate(&surfaceDepth);\n    StorageDrain = MIN(theLidProc->drain.coeff/UCF(RAINFALL), SurfaceOutflow);\n    SurfaceOutflow -= StorageDrain;\n/* lid.c 1084 */\n        case ROOF_DISCON: LidProcs[j].surface.canOverflow = FALSE; break;",
      table: { head: ["Roof, 50 mm surface, 10 days, 1,649 mm in (mm)", "Surface outflow / drain / final storage"], rows: [
        ["Roughness 0.1", "1,553.8 / 16.4 / 40.2"], ["Roughness 0.01", "1,556.0 / 14.6 / 39.9"],
        ["Roughness 0 (stock)", "0.0 / 0.0 / 1,610.5"], ["Roughness 0 (fixed)", "1,556.3 / 14.3 / 39.9"]] },
      after: "The LID continuity error reads 0.00% in all four rows: the water is stored, not lost. The fix assigns the discarded value (SurfaceOutflow = getSurfaceOverflowRate(&surfaceDepth)). Decks with roughness above 0 are byte-identical with and without it. Ledger (500 m2 roof on a 1 ha subcatchment): stock, the subcatchment sends 47.659 m3 to the outfall and holds 805.233 m3 at the end; fixed, 825.789 m3 and 19.943 m3. The runoff continuity error is −0.285% in both, so the report cannot tell a roof that drains from one that keeps 94% of its water." },
    { n: 9, title: "Green-Ampt seepage and infiltration drop the suction term when a step's increment is under 0.00001 ft",
      severity: "High (narrow window)", where: "infil.c 846-856 (grnampt_getF2)", status: "Proved in Lean for any log function; confirmed in the engine and fixed in a test build",
      text: [
        "grnampt_getF2 solves the integrated Green-Ampt equation by Newton's method from f2 = f1. Its first correction is exactly the explicit Green-Ampt step, ks(1 + c1/f1)ts, because the two log terms cancel whatever log returns. The loop tests that correction against 0.00001 ft before applying it. If the whole step's infiltration is under 0.00001 ft (0.003 mm), the loop exits with f2 still equal to f1 and MAX returns f1 + ks*ts: saturated conductivity only, with the suction term gone for that step.",
        "This needs Ksat times the step under 0.003 mm with the step at 10 s or more (below 10 s the direct form is used once F > c1/100). Storage-unit seepage runs at the routing step, so clay-lined ponds at 10 to 20 s steps are the case to watch. Lean: c1 = 0.2 ft, F = 0.04 ft, Ksat 0.1 mm/hr, 10 s: the Green-Ampt increment is six times what getF2 returns.",
      ],
      code: "/* infil.c 846-856 (grnampt_getF2) */\n    c2 = c1 * log(f1 + c1) - ks * ts;\n    for ( i = 1; i <= 20; i++ )\n    {\n        df2 = (f2 - f1 - c1 * log(f2 + c1) + c2) / (1.0 - c1 / (f2 + c1) );\n        if ( fabs(df2) < 0.00001 )\n        {\n            return MAX(f2, f2min);\n        }\n        f2 -= df2;\n    }\n    return f2min;",
      table: { head: ["Clay-lined pond, 2 m deep, 30 days (Ksat 0.5 mm/hr)", "Seepage, 10^6 L: stock / step before test / 1e-13 reference"], rows: [
        ["Routing step 5 s", "1.624 / 1.624 / 1.624"], ["9 s", "1.626 / 1.625 / 1.625"], ["10 s", "1.237 / 1.626 / 1.626"],
        ["12 s", "1.393 / 1.627 / 1.627"], ["15 s", "1.628 / 1.628 / 1.628"], ["30 s", "1.635 / 1.635 / 1.635"]] },
      after: "At 10 s the stock engine seeps 24% less than the reference and the flow routing continuity error is 0.002%. 75% of the saturated seepage calls took the early exit. The fix moves f2 -= df2 above the test. Four clay subcatchments at a 30 s wet step changed by under 0.01%. Corpus (242 Green-Ampt models): the fix, now patch 04, changes 40, by a median of 0.001 points of runoff continuity. Its one flagged deck, runoff47_sw5, is noise: stock goes from −0.077% to +6.014% routing error when the routing step changes by 1%." },
    { n: 10, title: "RDII resamples rain on a grid set by the shortest RTK limb, and the RDII ratio hides it",
      severity: "Medium to high", where: "rdii.c 982-996 (getRainInterval), 1200 (getRainfall), 1338-1341 (getUnitHydRdii)", status: "Proved in Lean (exact case and counterexample); Lean RDII loop matches the engine on 9 decks",
      text: [
        "The RDII routine samples the rain gage every rainInterval seconds, which is WET_STEP cut down to the shortest rising or falling limb of any triangle. It books intensity × rainInterval for each sample. When rainInterval does not divide the gage interval, the rain it sees is not the gage's rain. It also convolves once per RDII step (WET_STEP) and holds the result, so when rainInterval does not divide WET_STEP the hold times do not match the rain periods.",
        "The report's RDII Ratio divides RDII produced by the resampled rainfall, so the resampling cancels out of the ratio and only the hold-time part can show: in the 15-minute row below the ratio reads 0.092 while the RDII made is 1.47 times R × rain. Lean proves the sampled rain equals the gage rain whenever rainInterval divides the gage interval, and checks by kernel evaluation that an hourly gage with T = 0.75 h, K = 1 books 1.5 times the rain and makes 1.5 times R × rain.",
      ],
      code: "/* rdii.c 982-996 (getRainInterval) */\n    ri = WetStep;\n    ...\n                tLimb = UnitHyd[i].tPeak[m][k];\n                ri = MIN(ri, tLimb);\n                tLimb = UnitHyd[i].tBase[m][k] - tLimb;\n                if ( tLimb > 0 ) ri = MIN(ri, tLimb);\n/* rdii.c 1200 (getRainfall) */\n            rainDepth = Gage[g].rainfall * (double)rainInterval / 3600.0;",
      table: { head: ["One triangle, R = 0.1, 10 mm/hr storm", "RDII / (R × gage rain)", "Report RDII ratio"], rows: [
        ["T 1 h, K 2; 5-min gage and step (control)", "1.000", "0.100"],
        ["T 0.75 h, K 1; hourly gage and step; 1-h storm", "1.500", "0.100"],
        ["T 0.75 h, K 1; hourly; 6-h storm", "1.000", "0.100"],
        ["T 0.2 h, K 1.5; 15-min gage and step; 15-min storm", "1.467", "0.092"],
        ["T 0.05 h, K 1; 5-min; 10-min storm", "1.250", "0.104"],
        ["T 0.1 h, K 1; 5-min; 1-h storm (peak off the grid)", "0.972", "0.097"]] },
      after: "Long storms average out; short storms on coarse steps do not. The last row is the RTK midpoint-sum result (finding 25), reproduced here by the whole-loop model. Three volumes side by side (engine/rdii/rdii3_check.py, m3): gage rain / rain the RDII routine books / hand R × rain / RDII made. Control 5,000 / 5,000 / 500 / 500. Hourly 1-h storm starting at 02:00: 5,000 / 3,750 / 500 / 250 (made over hand 0.50, against 1.5 for the hourly deck in the table above, so the error depends on where the storm sits against the grid). Three triangles at 15 min: 4,750 / 5,800 / 427.5 / 513.3 (1.20). Three triangles at 5 min: exact. Month boundary: 8,000 / 8,000 / 600 / 550 (0.917), finding 23. Made equals routed in every case." },
    { n: 5, title: "The Preissmann slot's area falls while the head rises, and slot area adds conveyance",
      severity: "Medium", where: "dwflow.c 575-590, 618-619, 143-152, 267", status: "Proved in Lean (two exp values checked to 15 digits); measured in a network",
      text: [
        "Above the crown the flow area is the slot width at the current depth times the height above the crown, not the integral of the width. The Sjoberg width falls fast, so the area falls from 1.29 to 1.78 full depths and only regains its peak at 3.49 full depths. For a circular pipe it drops from 3.2% to 1.0% of the full area.",
        "This area is used in the momentum equation and in stored conduit volume (Link newVolume). The network test compares three versions: stock; the area integrated from the slot width (the obvious fix); and the integrated area for stored volume only, with the momentum equation's areas capped at the full area, so the slot adds storage but no conveyance. dwflow.c already holds that cap, commented out, at line 267.",
      ],
      code: "/* dwflow.c 586-589, 618 */\n    if (yNorm > 1.78) return 0.01 * xsect->wMax;\n    return xsect->wMax * 0.5423 * exp(-pow(yNorm, 2.4));\n...\n    if ( y >= xsect->yFull ) return xsect->aFull + (y - xsect->yFull) * wSlot;\n/* dwflow.c 266-267 */\n    aMid = (a1 + a2) / 2.0;\n//  aMid = MIN(aMid, xsect->aFull);  //Slot can have aMid > aFull ",
      table: { head: ["Five-pipe chain (four 0.6 m, one 0.45 m), steady surcharge", "J0 max head / drop over a 0.6 m pipe / % not converging", ""], rows: [
        ["Q 0.35 m3/s, 5 s: EXTRAN", "12.56 m / 0.33 m / 1.06%", "hand Manning drop 0.325 m"],
        ["SLOT stock", "12.52 m / 0.30 m / 0.00%", "conveyance 8% high"],
        ["SLOT integrated area", "12.24 m / 0.27 m / 0.00%", "conveyance 17% high"],
        ["SLOT, integrated area for storage only", "12.64 m / 0.33 m / 0.00%", "matches hand"],
        ["Q 0.35, 15 s: stock / integrated / storage only", "60.8% / 60.5% / 61.4% not converging", "continuity 0.675% / 5.330% / 0.177%"],
        ["Q 0.5, rims 1.6 m, 5 s: flooding", "2.716 / 2.490 / 2.767 ML", "EXTRAN 2.699 ML"]] },
      after: "Related upstream: USEPA #231 proposes clamping only the momentum velocity to the full area; the storage-only variant here also clamps the area in the gravity term. Integrating the slot width alone makes things worse: it lowers peak heads by up to 0.28 m and flooding by 8% because the extra area is treated as flowing pipe. Using the slot for storage only puts the full-pipe friction drop back on the hand value (0.33 m against 0.325 m per 100 m) and keeps the slot's convergence (0% not converging at 1 and 5 s, against 0.25% to 1.06% for EXTRAN). At a 15 s step all three slot versions fail to converge on about 60% of steps. Sources: engine/slot/run.sh and results.txt. Corpus (52 SLOT models under 200 KB): the storage-only version, now patch 01, changes 42, 11 errors better (Storage test model +1.812% → −0.074%, PhantomStorage +3.028% → +0.414%, CON-18 +5.769% → 0.000%) and 2 worse: the extran3_noInflow decks, which start with every node above the crowns. initLinkDepths clamps the starting conduit depths at the crown, so the starting volume leaves the slot out and the run fills it with unbooked water (−25.283% → −26.346%; EXTRAN gives −23.759% from the same start, and both give −7.883% started below the crowns)." },
    { n: 1, title: "Egg-shaped section factor jumps near empty",
      severity: "Medium", where: "xsect.c 1499-1504, xsect.dat S_Egg", status: "Proved in Lean; engine matches to every digit",
      text: ["The quadratic correction on the first table segments starts negative for the egg table, so the code falls back to the linear value and then jumps. S/Sfull is 6.01e-4 just below A/Afull = 0.0040756 and 1.9e-12 just above it. A discontinuity like this can make an iteration chatter."],
      code: "/* xsect.c 1499-1504 */\n    if ( i < 2 )\n    {\n        y2 = y + (x - x0) * (x - x1) / (delta*delta) *\n             (table[i]/2.0 - table[i+1] + table[i+2]/2.0) ;\n        if ( y2 > 0.0 ) y = y2;\n    }" },
    { n: 2, title: "Rect-triangular: a triangle taller than the section is accepted",
      severity: "Medium", where: "xsect.c 392, 407", status: "Proved in Lean; engine runs with no warning",
      text: ["Nothing checks that the triangle height is at most the full depth. With a 1 ft section and a 1.5 ft triangle, 5.2.4 reports a full area of 0.50 ft2 while its own area at full depth is 0.667 ft2. Errors appear only once the triangle reaches twice the depth."],
      code: "/* xsect.c 392, 407 */\n        if ( p[1] <= 0.0 || p[2] <= 0.0 ) return FALSE;\n        ...\n        xsect->aFull = xsect->wMax * (xsect->yFull - xsect->yBot / 2.0);" },
    { n: 8, title: "Evaporation and infiltration can both be charged for the same ponded water",
      severity: "Low to medium", where: "subcatch.c 938-962; infil.c 419", status: "Proved in Lean (counterexample and bound); counted in the engine and fixed in a test build",
      text: [
        "Evaporation is taken from the ponded depth, and Horton and Green-Ampt infiltration also count the whole ponded depth as available. When a pervious area's last ponded water drains, both are booked in full, the depth is set to zero, and the extra goes into the loss totals. The extra is never more than that step's evaporation.",
        "Lean: 0.003 ft of ponded water, no rain, 1e-5 ft/s evaporation over 300 s books 0.006 ft3 of losses per ft2 against 0.003 ft3 of water.",
      ],
      code: "/* subcatch.c 938-962 */\n    surfMoisture = subarea->depth / tStep;\n    surfEvap = MIN(surfMoisture, evap);\n    if ( i == PERV ) infil = getSubareaInfil(j, subarea, precip, tStep);\n    ...\n    Vevap += surfEvap * area * tStep;\n    ...\n    Vinfil += infil * area * tStep;\n    ...\n    if ( surfEvap + infil >= surfMoisture )\n    {\n        subarea->depth = 0.0;\n    }\n/* infil.c 419 (horton_getInfil) */\n    fa = irate + depth / tstep;",
      table: { head: ["8 subcatchments, 3 days (SI)", "Runoff continuity error: stock / extra removed"], rows: [
        ["Horton (16 steps, 3.42 m3 extra)", "−0.153% / −0.130%"], ["Green-Ampt (17 steps, 3.46 m3 extra)", "−0.150% / −0.127%"],
        ["Curve number (0 steps)", "−0.125% / −0.125%"]] },
      after: "Ledger (engine/ledger/run.sh, Horton deck): rain 15,102.007 m3 in; out evaporation 621.006, infiltration 8,107.822, runoff 6,396.266, final storage 0 = 15,125.095 m3. In − out = −23.088 m3 = −0.153%, the printed value. Taking back the 3.422 m3 charged twice leaves evaporation 617.584 m3 and −19.666 m3 = −0.130%. So 15% of this run's runoff error is the double charge, always the same sign." },
    { n: 11, title: "Groundwater books end-of-step fluxes, not what the ODE solver moved",
      severity: "Medium (shown in the report)", where: "gwater.c 566-584 and 620-624 (gwater_getGroundwater, updateMassBal)", status: "Proved in Lean (structural); measured in the engine",
      text: [
        "gwater_getGroundwater integrates the upper-zone moisture and lower-zone depth with the ODE solver, then calls getFluxes again at the end state and books those rates times the step (the lateral flow as the average of the last two end-of-step rates). Lean proves the booked volume depends only on the end state and the previous flow, so two steps that end alike from different starts book the same volume, and at least one of them cannot balance.",
        "In the engine the residual shrinks in proportion to the runoff step, so it is the booking rule, not the solver. No state was clamped in any test step.",
      ],
      code: "/* gwater.c 663 (getFluxes) */\n    LowerLoss = MIN(LowerLoss, lowerDepth/Tstep);\n/* gwater.c 554 */\n    MaxGWFlowPos = x[LOWERDEPTH]*A.porosity / tStep;\n/* gwater.c 566, 584 */\n    odesolve_integrate(x, 2, 0, tStep, GWTOL, tStep, getDxDt);\n    ...\n    getFluxes(GW->theta, GW->lowerDepth);\n/* gwater.c 620-624 (updateMassBal) */\n    vInfil     = Infil * ft2sec;\n    vUpperEvap = UpperEvap * ft2sec;\n    vLowerEvap = LowerEvap * ft2sec;\n    vLowerPerc = LowerLoss * ft2sec;\n    vGwater    = 0.5 * (GW->oldFlow + GW->newFlow) * ft2sec;",
      table: { head: ["20 ha aquifer, 20 days (SI)", "Groundwater continuity error"], rows: [
        ["a1 0.001, b1 1.5, hourly dry step", "0.013%"], ["a1 0.05", "0.642%"], ["a1 1", "6.463%"],
        ["a1 1, 15-min step", "2.732%"], ["a1 1, 5-min step", "1.037%"], ["a1 1, 1-min step", "0.218%"]] },
      after: "Unlike findings 9 and 10 this one shows in the report's Groundwater Continuity table. It matters for fast-draining aquifers on hourly dry steps. Ledger (a1 = 1, hourly): in 49,182.594 m3 infiltrated + 450,000.194 m3 initial storage; out 5,322.919 upper ET, 103,898.346 lateral flow, 357,700.046 final storage. In − out = 32,261.477 m3, which is the printed 6.463%. The per-step probe puts all 32,261.477 m3 in steps where nothing was clamped. The storage fell by 92,300 m3, so the water that left the aquifer was about 136,160 m3 against 103,898 m3 booked as lateral flow. The 6.463% looks small because initial storage is in the denominator: the residual is 66% of the infiltration. A second, smaller issue: the deep-loss cap is lowerDepth/Tstep (gwater.c 663), while the lateral-flow cap uses lowerDepth × porosity (line 554). With a deep-loss coefficient of 20,000 mm/h (water table 0.5 m), the cap binds on 192 steps and books 50,777 m3 more than the lower zone held; the error goes from 2.663% to 3.582%. Only absurd coefficients or a [GWF] DEEP expression reach it." },
    { n: 7, title: "The first variable step can be below MINIMUM_STEP",
      severity: "Low", where: "dynwave.c 213-226", status: "Proved in Lean; engine's first step 0.001 s with MINIMUM_STEP 0.0015",
      text: ["The step is rounded down to a whole millisecond after it is raised to MINIMUM_STEP, so a minimum that is not a whole number of milliseconds is undercut. The report's Minimum Time Step line (0.03 s) does not show the 0.001 s step."],
      code: "/* dynwave.c 213-226 */\n    if ( VariableStep == 0.0 )\n    {\n        VariableStep = MinRouteStep;\n    }\n    else VariableStep = getVariableStep(fixedStep);\n    VariableStep = floor(1000.0 * VariableStep) / 1000.0;" },
    { n: 3, title: "invLookup comment is wrong for semi-elliptical; three sMax constants differ from their tables",
      severity: "Low", where: "xsect.c 300, 310, 340, 1520-1522", status: "Proved in Lean",
      text: ["The code still works. Egg and semi-elliptical cap maximum flow slightly low (0.016% and 0.48%); horseshoe 0.006% high."],
      code: "/* xsect.c 300, 310, 340 */\n        xsect->sMax  = 1.065 * xsect->sFull;   // EGGSHAPED: table peak 1.06517\n        xsect->sMax  = 1.077 * xsect->sFull;   // HORSESHOE: table peak 1.07694\n        xsect->sMax  = 1.045 * xsect->sFull;   // SEMIELLIPTICAL: table peak 1.05" },
    { n: 4, title: "Linux Release build aborts on every run",
      severity: "Build", where: "swmm5.c 1593", status: "Seen while building the engine",
      text: ["realpath() needs a PATH_MAX (4096) buffer, but absPath is 260 bytes. With glibc's _FORTIFY_SOURCE, which CMake Release builds turn on here, runswmm aborts before reading the model.",
        "Workaround used for every engine in this work: compile with -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 (full flags in docs/REPRODUCE.md). A 4096-byte buffer for absPath on non-Windows builds would remove the need."],
      code: "/* swmm5.c 1593 */\n            realpath(fname, absPath);" }
  ],
  proved: [
    ["Thread count never changes a dynamic wave result", "fullTrial_parallel_indep; engine bit-identical at 1 and 8 threads in every test"],
    ["Junction order in the .inp never changes results", "fullTrial_parallel_indep; engine bit-identical"],
    ["Conduit order changes results only by rounding", "fullTrial_sched_indep (exact arithmetic); engine differs by up to 8e-10 relative, never more"],
    ["The friction denominator is at least 1 and dqdh is never negative", "denom_ge_one, momentum_dqdh_bounds, local losses included"],
    ["A surcharged junction always moves with its flow imbalance", "trial_surcharged_direction"],
    ["No node depth, overflow or outfall depth is ever negative", "setNodeDepth_nonneg, setNodeDepth_overflow_nonneg, outfallDepth_nonneg"],
    ["The variable step is order independent and within its limits", "variableStep_perm, variableStep_bounds"],
    ["Kinematic wave and steady flow give the same result for any topological link order (exact)", "kwRun_swapEq; engine bit-identical on a shuffled tree"],
    ["Subcatchment order never changes runoff (exact)", "runoffExecute_perm; engine bit-identical under Horton, Green-Ampt and curve number"],
    ["Ponded depth, runoff and runoff time are never negative; no division by zero in findSubareaRunoff", "subareaStep_nonneg, pondedDepth_time_pos"],
    ["Horton and curve number infiltration never exceed the water available", "hortonRate_bounds, curveNumber_bounds; Lean curve number matches 4,040 engine calls"],
    ["Green-Ampt infiltration and seepage never exceed the water available, in every branch, for any log function", "gaInfil_bounds, getF2_ge_min; Lean matches 112,744 engine calls (subcatchments and storage seepage) to 3e-11"],
    ["Initial abstraction passes on exactly the rain it does not absorb, and IA used stays in [0, IAmax]", "applyIA_split, applyIA_used"],
    ["When the RDII rain interval divides the gage interval, RDII sees exactly the gage's rain", "sampledRain_exact; the whole RDII loop (rdiiRun) matches the engine's RDII file at every step on 9 decks"],
    ["RDII reaches routing exactly as produced and carries no continuity error of its own", "Engine: 98,496.0374 m3 produced, 98,496.0373 m3 routed; the same flows as [INFLOWS] give the same −0.0095%. Halving R moved the error to −0.0114% here (the Quiet Failure bench moved the other way), because the routing residual stays near 15 to 17 m3 while the inflow it is divided by halves."],
    ["Quality mixing is a weighted average that carries exactly the old mass plus the inflow; decay books exactly what it removes; washoff never exceeds buildup and conserves it", "mixedQual_average, reactedQual_books, washoffCap_conserves; Lean matches 200,000 engine calls. Pond with evaporation, seepage and decay: quality continuity 0.002%"],
    ["Snowmelt pays cold content exactly, and melt routing conserves snow, free water and rain", "reduceCold_balance, routeMelt_conserves; Lean matches 898,516 engine calls. Snow runs with plowing: runoff continuity -0.005% or better"],
    ["All eight LID types close their own water balance", "Engine: LID continuity 0.00% to -0.02% for BC, RG, GR, IT, PP, RB, RD, VS over 10 days (finding 12 apart, which stores rather than loses)"],
    ["The Darcy-Weisbach friction factor is continuous at Re = 2000 and Re = 4000", "fricFactor_joins (for any Swamee-Jain value)"],
    ["The culvert transition zone joins the unsubmerged and submerged equations; a flap gate never adds flow", "culvertTransition_ends, flapQ_le"],
    ["An infiltration trench's storage stays between empty and full over every step", "trenchLimit_bounds (given evaporation within what is there)"],
    ["Rain gages deliver each entry for exactly one recording interval, and runoff lands on every rain change", "Engine: an hourly gage with sparse entries (WARNING 09) gives exactly 3.000 mm; the dense series gives 288.000 mm at a 30 s and a 7-minute wet step"],
    ["Dry weather flow patterns integrate to their nominal volume", "Engine: 80,026.6 m3 over 10 days against 80,028.0 m3 from the patterns (half a routing step at the start)"],
    ["A hotstart restart reproduces the continuous run", "Engine (engine/hotstart): restarting mid-storm, runoff, groundwater and subcatchment quality are identical; node depths differ by up to 9 mm for the first 20 minutes and once by 12 mm when the rain stops 6 h later; TSS in the pond differs by 0.01 mg/L of 23 for 13 hours. Small. Saving the routing states as doubles, adding each node's inflow and outflow, and adding each conduit's q1, q2, a1, a2 and volume changed none of these differences, so they do not come from single precision or from those states. The first day of the split run matches the continuous run exactly. Finding 34 found the cause: two states the restart loses (groundwater flow and the surcharge surface-area memory). With both carried, the restart matches to float precision (1.2e-7)."],
    ["The report writer prints what the binary output holds", "Engine (engine/report): 52,128 time-series cells on two decks, every one within half its last printed digit of the .out; Node Depth and Link Flow Summary maxima agree with the .out at report steps (the depth summary also sees routing steps between them); outfall volume 50.346 against 50.339 ML integrated from the .out"],
    ["Lean linkFlow and initNode match the engine call for call", "engine/dynwave/check_li.lean: initNode exact on 139,728 calls; linkFlow's depths within 8e-15 m on 115,993 calls (the C adds the invert before subtracting it), with the slot, capped at full depth and on storage, weir and orifice decks"],
    ["Dynamic wave reproduces Manning's normal depth and the M1 backwater curve", "engine/benchmark: 2 km rectangular channel, 3 and 8 m3/s: normal depth within 0.2 mm; backwater within 1.1 mm of the standard step method at two outfall stages each"],
    ["Kinematic wave Newton solves and flow dividers", "engine/kinwave: no failed solve in 73,189 calls over 16 runs (at most 14 evaluations); CUTOFF, OVERFLOW, TABULAR and WEIR dividers conserve flow and follow their rules exactly at every step (finding 28 apart)"],
    ["Pollutant buildup does not depend on the dry step", "Engine: POW, EXP and SAT buildup after 10 days equal the analytic values to 0.001 kg at 1 h, 6 h and 1 day dry steps; sat_roundtrip, sat_two_steps"],
    ["Observations, proved but not counted as defects", "roadway_equal_levels: a roadway weir passes 40% (paved) or 24% (gravel) of free flow at equal levels; in the engine dynamic wave's sign-flip reset holds it to ±0.001 cfs, flipping every step. sagCurb_no_blend: an on-sag curb opening with gutter depression over 0.4 h has no weir-orifice blend and steps between the two (about 3% in a typical case)."],
  ],
  limits: [
    "Lean checks the model, not the C. The link between them is reading the source and running each Lean function on inputs recorded from the compiled engine.",
    "The proofs are over exact rationals; floating-point gaps are measured, not proved.",
    "Weirs, orifices, outlets, pump curves, the runoff and groundwater ODE solvers, cross-section geometry, exp, pow and log are inputs to the model, not formulas in it.",
    "The RDII model covers one triangle per group with the same parameters every month; the groundwater fluxes are checked against the engine through the continuity residual, not call by call.",
    "Stage 5 is a first pass: of LID only the rooftop, of snow the cold content and melt routing, of quality the mixing, decay and washoff cap are in Lean. Bio-retention, pavement and trench layers, snow redistribution and areal depletion, buildup functions and treatment are checked only through the engine's continuity tables.",
    "Stage 6a covers side orifices, transverse surcharging weirs and the force main friction factor. V-notch, trapezoidal, side-flow and roadway weirs, bottom orifices and flap gates are read but not transcribed. Outlets leave dqdh at 0 (findNonConduitFlow sets it and outlet_getInflow never does), so they add nothing to a surcharged node's sumdqdh. Giving them a dqdh from their rating (link_q.c) did not help: on a surcharged junction it left non-convergence unchanged at coefficient 1 and raised it at 0.5 and 0.3 (for example 3.68% to 5.56% at a 10 s step). Recorded as an observation, not a defect.",
    "Culverts: the slope term and the submerged equation are in Lean; Form 1 and Form 2 unsubmerged flow and the transition are read, not transcribed. Control rules: only TIME/CLOCKTIME timing is in Lean; premise chaining (OR binds tighter than AND) was read and matches the manual.",
    "Street inlets: only the final grate and curb capture lines are in Lean; flow spread, Eo and on-sag capture are read, not transcribed. LID: the bio-retention full-layer branch is in Lean (biocellFull_balance); pavement, trench and green roof layers are checked only through the engine's LID continuity table, which closes for all eight types.",
    "The kinematic wave Newton solve, flow dividers, hotstart files and the report writer are checked in the engine, not transcribed into Lean. The hotstart differences were traced to two lost states (finding 34); the fix for the second needs a hotstart format change and was only tried through a side file.",
    "Inlets were run on street, rectangular, trapezoidal and irregular (transect) conduits. Grate, curb and slotted inlets are removed with WARNING 12 on anything but a street, drop inlets work only on rectangular and trapezoidal channels, and custom inlets work everywhere, as inlet.c intends; all closed their balance within 0.25%.",
    "Tested patches are evidence that a fix closes the case shown, on the decks shown, and on the 288 small corpus models that follow. They have not been run on large real models. The proportional pump rule does not count a gravity outlet on the same wet well, and it makes continuity slightly worse on some single-pump OWA decks (extran6: −0.054 to −0.163%).",
  ],
  corpus: {
    intro: [
      "Every fix was then run, one at a time, against stock EPA SWMM 5.2.4 on the small models of the 1729 corpus: the files under 300 KB in OWA_EXTRAN, OWA_ROUTING, OpenSWMM_Engine_Test_Decks, Orifices, Pumps and LID. Of 577 files, 288 run under 5.2.4; the rest are OpenSWMM 6 decks with keywords 5.2.4 rejects (ERROR 205, 209, 191, 361). Each model was run in its own folder, on one thread. Running stock twice gave byte-identical output for all 288, so any change below comes from the fix.",
      "A fix with nothing to act on leaves the binary output byte-identical. 'Models with the feature' comes from reading each .inp; 'changed' means the .out differs from stock. The largest change is the biggest difference in any node depth, link flow or subcatchment runoff at any report period, relative to that variable's peak over the network.",
    ],
    head: ["Fix", "Models with the feature / changed", "What changed"],
    rows: [
      ["6 Pumps (proportional rule)", "28 with pumps (3 with 2+ on one wet well) / 19", "The extran6 family moves 0.148 → 0.125%, but extran6 itself −0.054 → −0.163% and EXAM7 with three pumps −0.264 → −0.294%. It also turns extran7_type3_high_pump_rate from −220.034% to −0.078%, but that deck's fault is finding 32, not pump sharing"],
      ["32 Type 3 pump dq/dh not below 0", "10 Type 3 curves (6 rising with head) / 3", "extran7_type3_high_pump_rate −220.034 → −0.106%; exam1 −0.053 → 0.005%"],
      ["5 Slot, integrated area for storage only", "22 SLOT / 18", "Flooding 1.804 → 2.056 (extran1_slot), 0.176 → 0.393 (extran7_slot), 1.261 → 1.463 (slot_surcharge test deck); local flows up to 36% of peak; continuity within ±0.2 points except extran3_RTC (−0.575 → −0.840)"],
      ["19 Bottom orifice (no Villemonte on h1 − h2)", "13 / 11", "Flows through the bottom orifice up to 20% of peak (extran3_bottom_rect_orifice); continuity within 0.02 points; extran3_RTC swings because its control rules switch at different times"],
      ["28 KW capacity", "29 KINWAVE / 7", "OWA routing_kinwave: one link's flow 48% of peak, outfall volume 1.454 → 1.445, continuity 0.050 → 0.088%; six engine test decks go from about −0.18% to about 0.00%"],
      ["9 Green-Ampt Newton step", "35 Green-Ampt (plus LID soils) / 57", "All small: largest 0.30% of peak subcatchment runoff; no printed continuity changes"],
      ["8 Evaporation charged twice", "121 with subcatchments / 2", "Runoff continuity −2.099 → −2.026% (groundwater_month_horton), −0.053 → −0.031% (w_wo_GR)"],
      ["12 Rooftop roughness 0", "2 rooftop disconnection / 1", "lid2_rd_varied: outflow 0.810 → 1.096 (+35%); runoff continuity −0.168 → −0.206%"],
      ["14 Mitered culvert", "1 mitered / 1", "routing_culvert_codes: 0.0025 cfs, because its culverts are hardly ever under inlet control"],
      ["16, 31 Inlets", "3 / 0", "No grate went negative and no sag inlet took more than was there"],
      ["17 PID", "1 / 0", ""], ["18 V-notch or side-flow weir", "0 / 0", ""], ["23 RDII month", "1 / 0", "No storm crosses a month end"], ["29 Snow plowing", "1 / 0", "Its plowing does not move snow between subcatchments of different size"],
      ["33 Swale outflow balanced", "5 LID decks with swales / 5", "lid2_vs_steep_slope −946.807 → −0.398%; lid2_vs_gentle_slope −271.439 → −0.169%; lid_swale_varied_geometry −241.527 → −0.175%; w_wo_SWALE −19.749 → −0.037%; lid_multi_lids_one_subcatch −3.203 → −0.134%"],
      ["34 Hotstart groundwater flow", "0 restarts in the corpus run / 0", "The corpus run uses no hotstart pairs; see engine/hotstart"],
      ["35 Custom ellipse", "0 / 0", ""],
      ["36 CN inter-event time", "20 curve number / 0", "No model holds ponded water through a dry spell with its capacity used up"],
      ["Null control: stock run twice", "288 / 0", ""],
    ],
    after: "So in these small models, six fixes change no results at all. Two change results noticeably (pumps and slot). Two matter in one model each (roof and KW). The run also found a new defect: an OWA pump deck reports −220% continuity because its Type 3 curve rises with head (finding 32). Sources: engine/corpus/run.sh, table.tsv (every model × fix), census.tsv.",
  },
  issues: [
    "Drafts ready to paste, in docs/issues (12, ranked in RANKING.md): the bug_fixes washoff regression; Type 1 pump on an empty wet well (finding 37); start-up conduit volume (38); pump caps on storage-unit and junction wells (patch 24); swale outflow balance (16); mitered culvert slope term (14); on-sag inlet limit under dynamic wave (31); kinematic wave capacity double count (28); snow plowed to another subcatchment (29); rising Type 3 pump curve (32); hotstart groundwater flow (34); and outfall-end conduit volume (40), written as a discussion because its fix changes only the bookkeeping. Finding 39 is Caleb Buahin's NUM-09 and goes with his review rather than as a new issue. USEPA #231 (slot area in the momentum velocity) is already open and bears on finding 5. Each was checked against the open and closed USEPA issues (no duplicates; #211 is related to 29). Filed on 17 December 2026: the washoff regression as USEPA #249 and finding 37 as #250, the pump caps (patch 24) as #251 and finding 38 as #252, all labelled bug and in EPA's backlog. Finding 39 went in as a comment on #235, Caleb Buahin's code-review issue, since it is his NUM-09. The others have not been filed yet.",
  ],
  usepa: {
    "intro": [
      "Bob asked whether this work had found every SWMM issue on the USEPA GitHub. It had not. Of the 149 issues (63 open), the engine bugs below were rerun on stock EPA SWMM 5.2.4 with small decks: the issue author's deck where the issue text holds one, otherwise our own, in SI units where the issue allows. Feature requests, GUI and documentation issues are left out.",
      "'Confirmed' means the stock engine shows the reported behaviour on that deck. Every number below is from engine/usepa/results.txt (sh engine/usepa/run.sh)."
    ],
    "head": [
      "USEPA issue",
      "Result",
      "Number",
      "This work"
    ],
    "rows": [
      [
        "#248 Submerged side orifice flow falls past the crown",
        "Confirmed (author's deck)",
        "0.8468 cfs at 0.9978 ft head, 0.7131 at 1.0004",
        "Finding 13"
      ],
      [
        "#247 SLOT + VARIABLE_STEP runs past convergence",
        "Confirmed (author's deck)",
        "−22.657%, 83.74% of steps not converging",
        "Near finding 7; not covered"
      ],
      [
        "#244 LID drain to its own subcatchment left out of continuity",
        "Confirmed (our SI deck)",
        "Runoff continuity 42.595% = the drain volume",
        "Next to findings 8, 12, 33; not covered"
      ],
      [
        "#243 LID Final Storage is the start of the last step",
        "Confirmed (author's deck)",
        "Inflow 2.00, final 1.75 in, error 12.50% = one 15-min step",
        "Next to finding 33; not covered"
      ],
      ["#242 Ponded inlet capture node counts overflow twice", "Confirmed (our SI deck); the issue's suggested fix tested", "Aponded 500 m2: Flooding Loss −0.313 ML and 0.311 ML more left stored; continuity still −0.132%; fix gives the Aponded 0 result", "Next to finding 31; not covered"],
      [
        "#240 Adverse conduit reversed twice under DW",
        "Confirmed (author's decks)",
        "Drawn downhill −0.213%; drawn uphill ERROR 134",
        "Not covered"
      ],
      [
        "#238 Outfalls head the nonconverging-node table",
        "Confirmed",
        "#247 deck: outfall O1 83.74% = all steps",
        "Not covered"
      ],
      [
        "#236 Last routing interval overshoots the end",
        "Confirmed",
        "361000.999999973 ms for a 361000 ms run",
        "Not covered"
      ],
      [
        "#231 Slot area in the momentum velocity",
        "Code read",
        "",
        "Finding 5"
      ],
      [
        "#230 Land use coverage over 100% accepted",
        "Confirmed (our SI deck)",
        "Two uses at 100%, EMC 10 mg/L each: 20.0 mg/L",
        "Not covered"
      ],
      [
        "#229 Outfall pollutograph differs from the subcatchment's",
        "Reproduced as timing (attachment not reachable)",
        "Up to 28.88 mg/L apart at a 5-min wet step, 6.05 at 30 s; mass in = out",
        "Not covered"
      ],
      [
        "#227 storage_getDepth mixes indices and units",
        "Confirmed (our deck)",
        "SI: depth round trip off by 3.138, 3.383, 1.208 m; CFS ~1e-7",
        "Not covered"
      ],
      [
        "#217, #218 Zero transect roughness",
        "Confirmed for a later transect",
        "n = 0 takes the previous transect's n with no message (first transect: ERROR 227)",
        "Not covered"
      ],
      [
        "#216 Seepage larger than inflow",
        "Confirmed (author's deck)",
        "Continuity −304.589%; exfiltration 0.241 of 0.063 ML inflow",
        "Not covered"
      ],
      [
        "#210 Throttled storage outlet under EXTRAN",
        "Confirmed (our SI deck)",
        "EXTRAN 1.891%, outflow 3.641 of 7.232 ML; SLOT 0.007%, 5.259 ML",
        "Not covered"
      ],
      [
        "#207 No max-depth warning for a weir below storage",
        "Confirmed (author's deck)",
        "WARNING 02 for the junction only",
        "Not covered"
      ],
      [
        "#167 Exfiltration bank area assumes area rises with depth",
        "Code read",
        "exfil.c 184: MIN(area, bankMaxArea) − btmArea",
        "Not covered"
      ],
      [
        "#160 Masonry shape tables",
        "Confirmed (table check)",
        "Area or depth off by up to 2.5% of full (circle control 0.2%)",
        "Next to findings 1, 3"
      ],
      ["#144 Custom horizontal ellipse full area", "Confirmed (our SI deck); fixed in a test build", "Same 1.27 m2 and 4.44 m3/s for W = 1.2, 1.56 and 2.0 m; vertical ellipses the same", "Finding 35"],
      [
        "#104 Incompatible conduit and inlet",
        "Already handled in 5.2.4",
        "inlet.c 527-531 issues WARNING 12 and drops the inlet",
        "Seen while testing finding 31"
      ],
      ["#201 flap gate losses, #173 loads in reversed flow", "Not tested (deck is an attachment; #201 is a request)", "", "Not covered"],
    ["#140 (closed) Hotstart writes buildup for every pollutant N times", "Fixed on develop, still in 5.2.4: confirmed", "Two pollutants: pond restarts at 0.056 m instead of 2.705 m; develop's one-line fix restores it", "Found while tracing finding 34"],
    ["#206 CN inter-event time while water stays ponded", "Confirmed (our SI deck); fixed in a test build", "CN 90, no evaporation: second storm infiltrates 0.00 mm instead of 28.22", "Finding 36"]
    ],
    "after": "Two of the open issues are the same faults as findings here (#248 = 13, #231 bears on 5). #144 is a cross-section error that the cross-section stage should have caught and did not: it checked the tables, not the custom-size formula. It is now finding 35, and #206 is finding 36, each with a test fix. Most of the others are outside what this work covered. None of the issue-draft notes in docs/issues duplicates an open issue."
  },
  upstream: {
    "intro": [
      "Bob asked whether each issue had been fixed on the SWMM5 GitHub. On 12 December 2026 every branch of USEPA/Stormwater-Management-Model was fetched. The latest release is still 5.2.4 (October 2023). develop (last commit February 2025) differs from 5.2.4 only by the #140 hotstart fix and a report format. The most active branch is bug_fixes (= perf_imprv, April 2025, Caleb Buahin), which changes 56 solver files.",
      "Two checks: are the offending lines quoted in each finding and issue still in each branch; and every engine suite in this repository rebuilt from develop, bug_fixes and inlet_improvement and rerun (engine/upstream). Issue open/closed states are from 9 December; pull requests could not be read from this session."
    ],
    "head": [
      "Item",
      "develop",
      "bug_fixes / perf_imprv",
      "Other branch",
      "Verdict"
    ],
    "rows": [
      [
        "Findings 1–30, 32–34, 36–38",
        "Not fixed",
        "Not fixed (numbers move in the 3rd–4th digit)",
        "—",
        "Offending code unchanged on every branch; every suite rerun"
      ],
      [
        "Finding 31 (on-sag inlet under DW)",
        "Not fixed",
        "Not fixed",
        "inlet_improvement keeps the offending line (moved to line 657); symptom unchanged (−40.911%)",
        "Not fixed"
      ],
      [
        "Finding 35 = USEPA #144 (custom ellipse)",
        "Not fixed",
        "Fixed (same formula as our test fix)",
        "dev-elliptical_pipes, dev-constants, dev-flow_format",
        "Fixed on branches, not on develop or in a release"
      ],
      [
        "USEPA #140 (hotstart buildup, closed)",
        "Fixed",
        "Fixed",
        "all branches after 2023-08",
        "Fixed on develop, not in a release"
      ],
      [
        "USEPA #242 (ponded capture node)",
        "Not fixed",
        "Not fixed",
        "inlet_improvement (2023-09, Rossman): capture nodes cannot flood; no negative flooding",
        "Fixed only on a branch never merged"
      ],
      [
        "USEPA #229 (outfall pollutograph)",
        "Not fixed",
        "Cannot tell: washoff broken on this branch",
        "—",
        "Not fixed on develop"
      ],
      [
        "USEPA #160, #167, #206, #207, #210, #216, #218, #227, #230, #236, #238, #240, #243, #244, #247, #248",
        "Not fixed",
        "Not fixed",
        "—",
        "Not fixed anywhere"
      ],
      [
        "New: washoff regression",
        "Not present",
        "Present (b91f310, 2025-03-03): no washoff for any land use with buildup",
        "perf_imprv (same code)",
        "Filed as USEPA #249 (17 Dec 2026)"
      ]
    ],
    "after": "The bug_fixes branch also carries a new fault. Commit b91f310 changed one comparison in landuse_getWashoffQual, from buildup == 0.0 to buildup >= 0.0, so any land use with a buildup function returns zero washoff: on the hotstart test deck, 681.685 kg of TSS washes off under 5.2.4 and develop, 0.000 kg under bug_fixes. It is not in a release. Bob filed it as USEPA issue #249 on 17 December 2026 (https://github.com/USEPA/Stormwater-Management-Model/issues/249)."
  },
  epafixed: {
      "intro": [
          "How many of the 40 findings are fixed on the EPA GitHub? One, and not in a release. On 14 December 2026 every code branch of USEPA/Stormwater-Management-Model was checked for each finding. The latest release is still v5.2.4 (master, October 2023), the last commit on develop is from February 2025, and the last on bug_fixes and perf_imprv from April 2025.",
          "Count: 39 of the 40 findings are present on master, develop and every development branch. Finding 35 (the custom ellipse, USEPA #144) is fixed on five branches (bug_fixes, perf_imprv, dev-elliptical_pipes, dev-flow_format, dev-constants) but not on develop or in a release. None of findings 1 to 34 or 36 to 40 is fixed anywhere. Of the USEPA issues this project reproduced, #140 is fixed on develop (not released) and #242 only on inlet_improvement, a 2023 branch never merged.",
          "Method: for a finding with a test patch, the branch's solver source was extracted and the patch dry-run. Applying forward means the offending lines are unchanged (Present); applying in reverse means the branch already has the fix (Fixed). A finding without a patch was checked by the offending lines quoted in this document. Three were settled by hand: on bug_fixes dwflow.c renames j to linkIndex, so finding 5's patch cannot apply, but its slot-area line and the commented-out aMid cap are unchanged; finding 3's sMax constants are unchanged on every branch; and bug_fixes exempts only storage units from the frozen-depth branch of finding 39, so its junctions still freeze. A code check cannot see a fix made somewhere else, as inlet_improvement does for #242; the engine reruns in the previous section cover those cases. Script and table: engine/upstream/findings_check.py, engine/upstream/findings_by_branch.tsv."
      ],
      "branchHead": [
          "Branch",
          "Last commit",
          "Findings present (of 40)",
          "Fixed (of 40)",
          "Not comparable"
      ],
      "branchRows": [
          [
              "master",
              "2023-10-10",
              "40",
              "0",
              "0"
          ],
          [
              "develop",
              "2025-02-23",
              "40",
              "0",
              "0"
          ],
          [
              "bug_fixes",
              "2025-04-10",
              "39",
              "1 (finding 35)",
              "0"
          ],
          [
              "perf_imprv",
              "2025-04-10",
              "39",
              "1 (finding 35)",
              "0"
          ],
          [
              "dev-elliptical_pipes",
              "2024-10-08",
              "39",
              "1 (finding 35)",
              "0"
          ],
          [
              "dev-seasonal-cninfil",
              "2024-10-25",
              "40",
              "0",
              "0"
          ],
          [
              "dev-flow_format",
              "2024-10-08",
              "39",
              "1 (finding 35)",
              "0"
          ],
          [
              "dev-constants",
              "2024-10-04",
              "39",
              "1 (finding 35)",
              "0"
          ],
          [
              "dev-output-buffer",
              "2024-11-07",
              "40",
              "0",
              "0"
          ],
          [
              "dev-report_warning",
              "2024-10-09",
              "40",
              "0",
              "0"
          ],
          [
              "dev-swmm-api",
              "2024-10-09",
              "40",
              "0",
              "0"
          ],
          [
              "inlet_improvement",
              "2023-09-02",
              "40",
              "0",
              "0"
          ],
          [
              "owa_develop",
              "2018-06-03",
              "29",
              "0",
              "3, 4, 5, 15, 16, 17, 21, 31, 32, 38, 39 (code predates them)"
          ]
      ],
      "head": [
          "#",
          "Finding",
          "master (5.2.4)",
          "develop",
          "bug_fixes",
          "Fixed on"
      ],
      "rows": [
          [
              "1",
              "Egg-shaped section factor jumps near empty",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "2",
              "Rect-triangular: a triangle taller than the section is accepted",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "3",
              "invLookup comment is wrong for semi-elliptical; three sMax constants…",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "4",
              "Linux Release build aborts on every run",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "5",
              "The Preissmann slot's area falls while the head rises",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "6",
              "Two pumps on one wet well can pump twice the inflow",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "7",
              "The first variable step can be below MINIMUM_STEP",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "8",
              "Evaporation and infiltration can both be charged for the same ponded water",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "9",
              "Green-Ampt seepage and infiltration drop the suction term when a step's…",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "10",
              "RDII resamples rain on a grid set by the shortest RTK limb",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "11",
              "Groundwater books end-of-step fluxes",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "12",
              "Rooftop disconnection with surface roughness 0 never drains or overflows",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "13",
              "Orifices and surcharging weirs drop the submergence factor at the crown",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "14",
              "Mitered culverts use ten times HDS-5's slope correction",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "15",
              "A TIME = control premise between rule evaluations never fires",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "16",
              "A grate inlet can capture negative flow on steep streets",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "17",
              "PID control runs on the routing step when rules run every RULE_STEP",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "18",
              "A partly open V-notch weir corrects its rectangular centre for submergence…",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "19",
              "A submerged bottom orifice counts the tailwater twice",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "20",
              "A monthly evaporation adjustment can make evaporation negative",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "21",
              "Hargreaves evaporation is NaN above the Arctic Circle near the solstices",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "22",
              "Any continuity imbalance under 1 ft3 is reported as 0.000%",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "23",
              "RDII tags rain with the month of the RDII step",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "24",
              "A CLOCKTIME premise at midnight can be skipped: its window does not wrap",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "25",
              "The RTK unit hydrograph ordinates do not sum to R unless the rain interval…",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "26",
              "RTK tBase is truncated to the second and loses one in 17% of a T",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "27",
              "RTK accepts K = 0 and K < 0 without a warning",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "28",
              "A kinematic wave conduit above full flow passes its whole inflow on while…",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "29",
              "Snow plowed to another subcatchment is scaled by area fractions only",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "30",
              "A concentration-type treatment expression at a storage unit is reapplied…",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "31",
              "An on-sag inlet under dynamic wave can capture water that is not there",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "32",
              "A Type 3 pump curve that rises with head gives a negative dq/dh",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "33",
              "A vegetative swale's outflow is not tied to its storage change",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "34",
              "A hotstart restart loses half a runoff step of groundwater inflow",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "35",
              "A custom-size ellipse uses only its minor axis: every horizontal width",
              "Present",
              "Present",
              "Fixed",
              "bug_fixes, perf_imprv, dev-elliptical_pipes, dev-flow_format, dev-constants"
          ],
          [
              "36",
              "Curve number infiltration never starts a new event while depression…",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "37",
              "A Type 1 pump on a junction with no full volume is never limited",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "38",
              "A conduit's starting volume is booked differently from the way the dynamic…",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "39",
              "A junction drained only by outlets never changes depth under EXTRAN",
              "Present",
              "Present",
              "Present",
              "none"
          ],
          [
              "40",
              "Water a conduit books at its outfall end rises and falls with the outfall…",
              "Present",
              "Present",
              "Present",
              "none"
          ]
      ],
      "after": "owa_develop (June 2018) is code from before 5.2; eleven findings are in functions it does not have yet, and every finding its code can show is present there. Nothing in this project has been posted to the USEPA repository."
  },


  series: {
      "intro": [
          "Every test fix gathered into one patch series against 5.2.4 (patches/, probes removed), applied together and run on the corpus. The default series now has 25 patches, two of them fixes from Caleb Buahin's code review (NUM-09 as finding 39, and IO-34). Two fixes stay in patches/experimental/: the proportional pump rule (finding 6's order-independent fix) and the outfall-end booking for finding 40, which changes what the continuity table and the outfall-flow series report.",
          "Tracing every regression from the wider run found three new findings (37, 38 and 39, the last already in Caleb's review as NUM-09), a missing part of finding 6, and two faults in my own swale patch. The swale fix's regressions were the test patch itself. The Green-Ampt fix's one flagged deck is noise. The slot fix's two came from finding 38, a starting conduit volume booked differently from the solver. Most of the pump-sharing fix's gains were finding 37 (a Type 1 pump on an empty well) and a conserving pump cap, now patch 24.",
          "On 3,052 models under 200 KB (as asked, nothing very large), counting route and runoff continuity errors that move more than half a point: 169 better and 12 worse with the 23 patches, and each of the 12 is explained. In 7 of them stock was creating water that hid a separate loss; 2 are one deck that creates water under every engine (99.98% of its steps do not converge); 3 are one deck whose routing error moves 6 points with a 1% step change."
      ],
      "head": [
          "Fix",
          "Result after tracing",
          "Example",
          "Status"
      ],
      "rows": [
          [
              "Starting volume (38, new)",
              "75 better, 6 worse; the fixed start equals the solver's first step on every model checked",
              "EXAM2_WITH_Fixed_Stage: −99.965% → 0.000%",
              "Default series (23)"
          ],
          [
              "Type 1 pump, empty well (37, new)",
              "65 better, 2 worse, both where stock created the pumped water",
              "XPSWMM/2E-v1: −23.602% → −0.555%",
              "Default series (22)"
          ],
          [
              "Outlet-only junction frozen (39 = NUM-09) and rule settings (IO-34)",
              "7 better, none worse on 188 models with outlets or rules",
              "EPA High_Low_Flow: +5.848% → −0.751%",
              "Default series (25, 26)"
          ],
          [
              "Pump caps count water already leaving (6, part)",
              "8 better, 2 worse (a deck that creates water under every engine)",
              "vsp_pump_si_units: −11.528% → +0.245%",
              "Default series (24)"
          ],
          [
              "Swale outflow (33)",
              "Regressions were the test patch: an unset work array and a double-counted rim overflow",
              "CON-19_swale: +48.635% → 0.000%",
              "Default series (16)"
          ],
          [
              "Slot area (5)",
              "11 better; its 2 regressions cleared by finding 38",
              "Storage test model: +1.812% → −0.074%",
              "Default series (01)"
          ],
          [
              "Green-Ampt Newton step (9)",
              "Median change 0.001 points; the flagged deck is noise",
              "runoff47_sw5: stock itself −0.077% ↔ +6.014%",
              "Default series (04)"
          ],
          [
              "Outfall-end booking (40, new)",
              "Stage outfalls: 8 better, none worse; random 150: 6 better, 1 worse (+0.54, noise ±0.23)",
              "EXAM2_WITH_TIDE: +12.089% → +0.692%",
              "Experimental (27): changes bookkeeping only"
          ],
          [
              "Proportional pump sharing (6)",
              "Order-independent; costs LONGDA3 3.1 points from its junction cap",
              "LONGDA3: 2.937% → 6.018%",
              "Experimental"
          ],
          [
              "The other 17",
              "16 better, none worse",
              "—",
              "Default series"
          ]
      ],
      "after": "Three checks decided these. A noise floor: rerunning stock with the routing step changed by 1% shows which swings are stock's own. Tracing the water: pumped volume against wet-well inflow (finding 37), stored volume in decks with no inflow (finding 38). And the solver's own first step: the booked conduit volume after one routing step shows what the start-up should have booked. Details: engine/corpus/WIDER.md, patches/README.md and the corpus tables under engine/. The WebAssembly builds and the side-by-side page carry the 25 patches. Nothing is posted upstream."
  },


  swmm6: {
    "intro": [
      "Does OpenSWMM 6 carry these faults? SWMM6 (swmm6_rel 5ba6b2f, 12 December 2026, 6.0.0-alpha.4) was built and the same decks run on SWMM5 stock, SWMM5 with the fixes, and SWMM6 (engine/swmm6). Most of the SWMM5 faults carried over unchanged, which fits SWMM6's aim of legacy parity; a group of the USEPA issues is already fixed there."
    ],
    "head": [
      "Finding / issue",
      "SWMM5 stock",
      "SWMM5 fixed",
      "SWMM6",
      "SWMM6 verdict"
    ],
    "rows": [
      [
        "6, 32 pumps (extran7_type3_high_pump_rate)",
        "−220.034%",
        "−0.075%",
        "−220.034%",
        "Carried"
      ],
      [
        "8 evaporation and infiltration",
        "−2.099%",
        "−2.026%",
        "−2.100%",
        "Carried"
      ],
      [
        "9 Green-Ampt Newton step (exfiltration)",
        "0.124",
        "0.163",
        "0.124",
        "Carried"
      ],
      [
        "12 rooftop disconnection (outflow)",
        "0.810",
        "1.096",
        "0.810",
        "Carried"
      ],
      [
        "14 mitered culvert (outflow)",
        "2.600",
        "2.609",
        "2.600",
        "Carried"
      ],
      [
        "17 PID on the routing step (outflow)",
        "1.170",
        "0.996",
        "1.170",
        "Carried"
      ],
      [
        "20 negative monthly evaporation",
        "−6.000 mm",
        "—",
        "−6.000 mm",
        "Carried"
      ],
      [
        "21 Hargreaves above the Arctic Circle",
        "NaN",
        "—",
        "0.058",
        "Fixed"
      ],
      [
        "28 kinematic wave above full",
        "−2.000%",
        "−0.056%",
        "−2.002%",
        "Carried"
      ],
      [
        "29 snow plowed to a larger area",
        "−1.331%",
        "−0.004%",
        "−1.331%",
        "Carried"
      ],
      [
        "31 on-sag inlet under DW",
        "−37.185%",
        "−0.128%",
        "−37.183%",
        "Carried"
      ],
      [
        "33 swale, 30-min wet step",
        "−634.340%",
        "−0.711%",
        "−632.609%",
        "Carried"
      ],
      [
        "34 hotstart groundwater (legacy .hsf)",
        "−43.29 m3",
        "0.00 m3",
        "−43.01 m3",
        "Carried on the .hsf path"
      ],
      [
        "35 = #144 custom ellipse, W = 2 m",
        "4.44 m3/s",
        "6.16",
        "6.16",
        "Fixed"
      ],
      [
        "36 = #206 CN inter-event time (infiltration)",
        "0.028",
        "0.056",
        "0.056",
        "Fixed"
      ],
      [
        "40 outfall stage moves booked water, steep, falling",
        "89.378%",
        "−14.769%",
        "89.378%",
        "Carried"
      ],
      [
        "39 = NUM-09 junction drained only by an outlet",
        "71.571%",
        "0.461%",
        "71.571%",
        "Carried"
      ],
      [
        "38 water at rest, sloped pipes, EXTRAN",
        "−2.629%",
        "0.000%",
        "−2.629%",
        "Carried"
      ],
      [
        "37 Type 1 pump, zero-depth well, 0.02 m3/s in",
        "−400.510%",
        "−0.176%",
        "−0.176%",
        "Fixed"
      ],
      [
        "#140 hotstart, two pollutants (pond at restart)",
        "0.70 m",
        "2.463",
        "2.463",
        "Fixed"
      ],
      [
        "#242 ponded capture node (flooding)",
        "−0.031",
        "0.000",
        "0.000",
        "Fixed"
      ],
      [
        "#243 / #244 LID final storage / drain",
        "12.500% / 42.595%",
        "—",
        "−0.000% / −0.029%",
        "Fixed"
      ],
      [
        "#216 seepage above inflow",
        "−304.589%",
        "—",
        "1.021%",
        "Fixed"
      ],
      [
        "#247 / #238 SLOT + VARIABLE_STEP",
        "−22.657%",
        "—",
        "0.000%",
        "Fixed"
      ],
      [
        "#207, #230 missing warnings",
        "none",
        "—",
        "WARNING 14, WARNING 110",
        "Fixed"
      ],
      [
        "1 egg section factor near empty (code)",
        "jumps",
        "smooth",
        "same code",
        "Carried"
      ],
      [
        "2 rect-triangular, triangle taller than section",
        "accepted",
        "—",
        "accepted",
        "Carried"
      ],
      [
        "3 sMax constants (code)",
        "1.065 / 1.077 / 1.045",
        "table peaks",
        "1.06321 / 1.07299 / 1.06010",
        "Changed, not to the table peaks"
      ],
      [
        "4 Linux Release build",
        "aborts",
        "—",
        "runs",
        "Not present"
      ],
      [
        "7 step floored below MINIMUM_STEP (code)",
        "every step",
        "—",
        "after the first step",
        "Carried"
      ],
      [
        "10 RDII grid, K 1.5 (RDII ratio)",
        "0.093",
        "—",
        "0.093",
        "Carried"
      ],
      [
        "11 groundwater end-of-step booking (code)",
        "end state",
        "—",
        "end state",
        "Carried"
      ],
      [
        "15 TIME = premise, RULE_STEP 5 min (actions)",
        "0",
        "—",
        "0",
        "Carried"
      ],
      [
        "16 grate negative capture (code)",
        "no floor",
        "floor",
        "no floor",
        "Carried"
      ],
      [
        "19 bottom orifice tailwater twice (code)",
        "twice",
        "once",
        "twice (once under SEMI_IMPLICIT)",
        "Carried by default"
      ],
      [
        "25 RTK ordinates sum (code)",
        "midpoint",
        "—",
        "midpoint",
        "Carried"
      ],
      [
        "27 RTK K = −0.5 (RDII ratio, warnings)",
        "0.050, none",
        "—",
        "0.050, none",
        "Carried"
      ],
      [
        "30 CONCEN treatment at storage (kg reacted, 5 s)",
        "3451.541",
        "—",
        "3451.541",
        "Carried"
      ],
      [
        "13 = #248, #210, #218, #240, 22, 24",
        "as 5.2.4",
        "—",
        "as 5.2.4",
        "Carried"
      ]
    ],
    "after": "For finding 34 SWMM6 has two restart paths: its own checkpoint restores both ends of the first step (gw.gw_flow[ui] = gw.old_flow[ui] = gwf;), but the legacy .hsf reader copies 5.2.4 (gw.old_flow[ui] = x[2];) and loses the same water. The remaining findings were checked on 17 December 2026, by deck where the report shows the fault (2, 10, 15, 27, 30) and by reading the SWMM6 source otherwise: all carry over except 4 (not present) and 3 (SWMM6 changed the three constants, though not to the table peaks). Issues #160, #167, #227, #229 and #236 were not tested on SWMM6. Full table: engine/swmm6/README.md."
  },
  links: [
    ["Repository branch", "https://github.com/dickinsonre/swmm5-xsect-lean/tree/stage1-dynwave-order-independence"],
  ],
  ai: "Claude (Anthropic: Fable 5.2, then Opus 5.5) read the EPA SWMM 5.2.4 source, wrote the Lean definitions and proofs, the test models, the instrumented engine builds and the comparison scripts, ran them, and drafted this document. The Lean kernel checked every theorem. Bob Dickinson chose the targets and the order of the work. Bob is responsible for what is published.",
};
