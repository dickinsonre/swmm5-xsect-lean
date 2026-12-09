# Subcatchment test models (SI units: CMS, mm, m). Eight subcatchments in two
# rows; the upper row drains onto the lower row (subcatchment outlets), the
# lower row to one outfall. Rain with dry gaps, 5 mm/day evaporation.
#   python3 runoff_model.py
import random
def make(path, infil="HORTON", shuffle=None, ignore_routing=True):
    subs = []
    polys = []
    for r in range(2):
        for c in range(4):
            name = f"S{r}{c}"
            outlet = f"S1{c}" if r == 0 else "OUT"
            area = 1.5 + 0.4 * c + 0.3 * r            # ha
            imperv = [15, 35, 55, 80][c] if r else [10, 25, 40, 60][c]
            width = 60 + 25 * c
            subs.append(f"{name}  RG1  {outlet}  {area:.2f}  {imperv}  {width}  {0.5 + 0.3 * c:.2f}  0")
            x0, y0 = c * 200, r * 200
            polys += [f"{name}  {x0}  {y0}", f"{name}  {x0+190}  {y0}", f"{name}  {x0+190}  {y0+190}", f"{name}  {x0}  {y0+190}"]
    names = [s.split()[0] for s in subs]
    if shuffle is not None:
        random.Random(shuffle).shuffle(subs)
    areas = [f"{n}  0.015  0.20  1.5  5.0  25  OUTLET" for n in names]
    if infil == "HORTON":
        inf = [f"{n}  60  8  3.0  7  0" for n in names]
    elif infil == "GREEN_AMPT":
        inf = [f"{n}  110  8  0.25" for n in names]
    else:
        inf = [f"{n}  {70 + 3 * i}  0.5  7" for i, n in enumerate(names)]
    L = ["[TITLE]", "runoff test", "", "[OPTIONS]", "FLOW_UNITS CMS", f"INFILTRATION {infil}",
         "FLOW_ROUTING KINWAVE", f"IGNORE_ROUTING {'YES' if ignore_routing else 'NO'}",
         "START_DATE 01/01/2026", "START_TIME 00:00:00", "REPORT_START_DATE 01/01/2026", "REPORT_START_TIME 00:00:00",
         "END_DATE 01/04/2026", "END_TIME 00:00:00", "REPORT_STEP 00:15:00", "WET_STEP 00:05:00", "DRY_STEP 00:15:00",
         "ROUTING_STEP 30", "", "[EVAPORATION]", "CONSTANT 5.0", "DRY_ONLY NO", "",
         "[RAINGAGES]", "RG1  INTENSITY  1:00  1.0  TIMESERIES  RAIN", "",
         "[SUBCATCHMENTS]"] + subs + ["", "[SUBAREAS]"] + areas + ["", "[INFILTRATION]"] + inf + ["",
         "[OUTFALLS]", "OUT  0  FREE  NO", "",
         "[TIMESERIES]"]
    rain = [(0, 0), (1, 2), (2, 12), (3, 30), (4, 8), (5, 0), (20, 0), (21, 1.5), (22, 0.8), (23, 0), (44, 0),
            (45, 25), (46, 4), (47, 0.6), (48, 0)]
    for hh, i in rain:
        L.append(f"RAIN  {hh}:00  {i}")
    L += ["", "[REPORT]", "INPUT NO", "CONTROLS NO", "SUBCATCHMENTS ALL", "NODES NONE", "LINKS NONE", "",
          "[POLYGONS]"] + polys + [""]
    open(path, "w").write("\n".join(L))
if __name__ == "__main__":
    for inf, tag in (("HORTON", "horton"), ("GREEN_AMPT", "ga"), ("CURVE_NUMBER", "cn")):
        make(f"runoff_{tag}.inp", inf)
        make(f"runoff_{tag}_shuffled.inp", inf, shuffle=5)
