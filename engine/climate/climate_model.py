# Climate and rain gage test decks, built from engine/runoff/runoff_model.py
# (8 Horton subcatchments, SI) and engine/greenampt/ga_model.py (clay).
#   python3 climate_model.py <outdir>
import sys, os
here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(here, "..", "runoff")); sys.path.insert(0, os.path.join(here, "..", "greenampt"))
import runoff_model as r, ga_model as g
out = sys.argv[1]
# finding 20: constant 1 mm/day evaporation, with and without a -3 mm/day monthly adjustment
r.make(f"{out}/adj0.inp", "HORTON")
s = open(f"{out}/adj0.inp").read().replace("[EVAPORATION]\nCONSTANT 5.0", "[EVAPORATION]\nCONSTANT 1.0")
open(f"{out}/adj0.inp", "w").write(s)
open(f"{out}/adjneg.inp", "w").write(s.replace("[RAINGAGES]", "[ADJUSTMENTS]\nEVAPORATION  " + "  ".join(["-3"] * 12) + "\n\n[RAINGAGES]"))
# finding 21: Hargreaves (temperature-based) evaporation, 18-21 June, latitude 60 and 70
for lat in (60, 70):
    r.make(f"{out}/harg{lat}.inp", "HORTON")
    s = open(f"{out}/harg{lat}.inp").read()
    s = s.replace("START_DATE 01/01/2026", "START_DATE 06/18/2026").replace("REPORT_START_DATE 01/01/2026", "REPORT_START_DATE 06/18/2026")
    s = s.replace("END_DATE 01/04/2026", "END_DATE 06/21/2026")
    s = s.replace("[EVAPORATION]\nCONSTANT 5.0\nDRY_ONLY NO", "[EVAPORATION]\nTEMPERATURE\nDRY_ONLY NO\n\n[TEMPERATURE]\nFILE  clim.txt\nSNOWMELT  1.0  0.5  0.6  50  %d  0" % lat)
    open(f"{out}/harg{lat}.inp", "w").write(s)
with open(f"{out}/clim.txt", "w") as f:
    for d in range(1, 31): f.write(f"STA1 2026 06 {d:02d} 20 8 0 2\n")
# rain gages: an hourly gage fed by a sparse series (WARNING 09), the dense series, and a 7-minute wet step
s = "\n".join(g.clay())
a = s.index("[TIMESERIES]"); b = s.index("[REPORT]")
open(f"{out}/sparse.inp", "w").write(s[:a] + "[TIMESERIES]\nRAIN  0:00  3.0\nRAIN  96:00  0.0\nRAIN  120:00  0.0\n\n" + s[b:])
open(f"{out}/dense.inp", "w").write(s)
open(f"{out}/dense7.inp", "w").write(s.replace("WET_STEP 00:00:30", "WET_STEP 00:07:00"))
