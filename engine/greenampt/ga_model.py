# Green-Ampt test decks (SI: CMS, mm, m).
#   ga_clay.inp   - four clay subcatchments (Ksat 0.25 mm/hr, suction 300 mm,
#                   IMD 0.30) under 4 days of steady 3 mm/hr rain, WET_STEP 30 s
#   ga_pond.inp   - a storage pond seeping through clay (Green-Ampt seepage,
#                   Ksat 0.5 mm/hr), held about 2 m deep for 30 days, ROUTING_STEP 10 s
#   python3 ga_model.py
def head(title, start_end, wet, route, routing, infil="GREEN_AMPT"):
    return ["[TITLE]", title, "", "[OPTIONS]", "FLOW_UNITS CMS", f"INFILTRATION {infil}",
            f"FLOW_ROUTING {routing}", "START_DATE 01/01/2026", "START_TIME 00:00:00",
            "REPORT_START_DATE 01/01/2026", "REPORT_START_TIME 00:00:00",
            f"END_DATE {start_end}", "END_TIME 00:00:00", "REPORT_STEP 01:00:00",
            f"WET_STEP {wet}", "DRY_STEP 01:00:00", f"ROUTING_STEP {route}", ""]
def clay():
    L = head("clay subcatchments", "01/06/2026", "00:00:30", "30", "KINWAVE")
    L += ["[RAINGAGES]", "RG1  INTENSITY  1:00  1.0  TIMESERIES  RAIN", "", "[SUBCATCHMENTS]"]
    for i in range(4):
        L.append(f"S{i}  RG1  OUT  {2 + i}  {5 * i}  {100 + 40 * i}  1.0  0")
    L += ["", "[SUBAREAS]"] + [f"S{i}  0.015  0.20  1.5  5.0  25  OUTLET" for i in range(4)]
    L += ["", "[INFILTRATION]"] + [f"S{i}  300  0.25  0.30" for i in range(4)]
    L += ["", "[OUTFALLS]", "OUT  0  FREE  NO", "", "[TIMESERIES]"] + [f"RAIN  {h}:00  {3.0 if h < 96 else 0.0}" for h in range(121)] + [
          "", "[REPORT]", "INPUT NO", "SUBCATCHMENTS NONE", "NODES NONE", "LINKS NONE", ""]
    return L
def pond():
    L = head("clay-lined pond", "01/31/2026", "00:05:00", "10", "DYNWAVE")
    L += ["[JUNCTIONS]", "J1  100  3  0  0  0", "", "[OUTFALLS]", "OUT  95  FREE  NO", "",
          "[STORAGE]", ";;name elev maxD initD shape area-params fevap  suction Ksat IMD",
          "POND  96  4  2  FUNCTIONAL  2000  0  0  0  0  300  0.5  0.30", "",
          "[CONDUITS]", "C1  J1  POND  50  0.013  0  0  0  0",
          "C2  POND  OUT  50  0.013  2  0  0  0", "",
          "[XSECTIONS]", "C1  CIRCULAR  0.5  0  0  0  1", "C2  CIRCULAR  0.3  0  0  0  1", "",
          "[INFLOWS]", "J1  FLOW  \"\"  FLOW  1.0  1.0  0.0035", "",
          "[REPORT]", "INPUT NO", "NODES NONE", "LINKS NONE", ""]
    return L
if __name__ == "__main__":
    open("ga_clay.inp", "w").write("\n".join(clay()))
    open("ga_pond.inp", "w").write("\n".join(pond()))
