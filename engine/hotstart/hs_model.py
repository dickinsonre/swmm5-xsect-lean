# Hotstart test deck (SI: CMS, mm, m, ha). Four Horton subcatchments (one over
# an aquifer, one with snow off), TSS buildup and washoff, three junctions, a
# storage unit with an orifice, a weir and an outfall, dynamic wave. A 12-hour
# storm runs from 18:00 on day 1 to 06:00 on day 2, so the restart at 24:00
# lands mid-storm with the system full and the pond rising.
#   python3 hs_model.py <out.inp> start_day(1|2) end_day(2|3) [SAVE|USE|NONE] hotstart_file [routing_step]
import sys
def make(path, d0, d1, mode, hsf, step=10):
    L = ["[TITLE]", "hotstart test", "", "[OPTIONS]", "FLOW_UNITS CMS", "INFILTRATION HORTON", "FLOW_ROUTING DYNWAVE",
         f"START_DATE 01/0{d0}/2026", "START_TIME 00:00:00", f"REPORT_START_DATE 01/0{d0}/2026", "REPORT_START_TIME 00:00:00",
         f"END_DATE 01/0{d1}/2026", "END_TIME 00:00:00", "REPORT_STEP 00:05:00", "WET_STEP 00:01:00", "DRY_STEP 00:05:00",
         f"ROUTING_STEP {step}", "VARIABLE_STEP 0", "", "[EVAPORATION]", "CONSTANT 3.0", ""]
    if mode != "NONE": L += ["[FILES]", f"{mode} HOTSTART \"{hsf}\"", ""]
    L += ["[RAINGAGES]", "RG1  INTENSITY  0:15  1.0  TIMESERIES  RAIN", "",
          "[SUBCATCHMENTS]", "S1  RG1  J1  10  50  300  1.0  0", "S2  RG1  J1  8  30  250  1.5  0",
          "S3  RG1  J2  12  70  350  0.8  0", "S4  RG1  J3  20  10  400  2.0  0", "",
          "[SUBAREAS]"] + [f"S{i}  0.015  0.20  1.5  5.0  25  OUTLET" for i in range(1, 5)] + ["",
          "[INFILTRATION]"] + [f"S{i}  60  8  3.0  7  0" for i in range(1, 5)] + ["",
          "[AQUIFERS]", "AQ1  0.45  0.10  0.25  15  10  15  0.35  2.0  0.5  0  3  0.30", "",
          "[GROUNDWATER]", "S4  AQ1  J3  22  0.002  1.5  0  0  0  0  1.5", "",
          "[JUNCTIONS]", "J1  20.0  2.5  0  0  0", "J2  19.5  2.5  0  0  0", "J3  19.0  2.5  0  0  0", "J4  15.5  3  0  0  0", "",
          "[OUTFALLS]", "OUT  15.0  FREE  NO", "",
          "[STORAGE]", "POND  17.0  4  0.5  FUNCTIONAL  0  0  3000  0  0", "",
          "[CONDUITS]", "C1  J1  J2  200  0.013  0  0  0  0", "C2  J2  J3  200  0.013  0  0  0  0",
          "C3  J3  POND  150  0.013  0  0  0  0", "C4  POND  J4  100  0.013  0  0  0  0", "C5  J4  OUT  50  0.013  0  0  0  0", "",
          "[ORIFICES]", "OR1  POND  J4  SIDE  0  0.65  NO  0", "",
          "[WEIRS]", "W1  POND  J4  TRANSVERSE  2.5  1.84  NO  0  0  NO", "",
          "[XSECTIONS]", "C1  CIRCULAR  0.6  0  0  0  1", "C2  CIRCULAR  0.75  0  0  0  1", "C3  CIRCULAR  0.9  0  0  0  1",
          "C4  CIRCULAR  0.3  0  0  0  1", "C5  CIRCULAR  1.2  0  0  0  1", "OR1  CIRCULAR  0.3  0  0  0", "W1  RECT_OPEN  0.5  3  0  0", "",
          "[POLLUTANTS]", "TSS  MG/L  0  0  0  0.05  NO  *  0  0  0", "",
          "[LANDUSES]", "URBAN", "", "[COVERAGES]"] + [f"S{i}  URBAN  100" for i in range(1, 5)] + ["",
          "[BUILDUP]", "URBAN  TSS  SAT  50  0  2  AREA", "", "[WASHOFF]", "URBAN  TSS  EXP  0.1  1.5  0  0", "",
          "[TIMESERIES]"]
    t = 0
    for h4 in range(0, 4 * 72 + 1):
        h = h4 / 4; day = 1 + int(h // 24); hh = h % 24
        i = 12.0 if 18 <= h < 30 else 0.0
        if d0 <= day < d1 or (day == d1 and hh == 0):
            L.append(f"RAIN  01/0{day}/2026 {int(hh):02d}:{int(round((hh % 1) * 60)):02d}  {i}")
    L += ["", "[REPORT]", "INPUT NO", "SUBCATCHMENTS ALL", "NODES ALL", "LINKS ALL", ""]
    open(path, "w").write("\n".join(L))
if __name__ == "__main__":
    a = sys.argv
    make(a[1], int(a[2]), int(a[3]), a[4], a[5], int(a[6]) if len(a) > 6 else 10)
