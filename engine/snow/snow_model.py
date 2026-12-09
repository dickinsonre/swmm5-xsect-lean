# Snowmelt test deck (SI: CMS, mm, C, ha). Four 5 ha subcatchments with a
# snowpack; 20 days of temperatures crossing freezing; precipitation as snow
# below the dividing temperature. Optional plowing (redistribution).
#   python3 snow_model.py <out.inp> [wet_step_s] [dry_step_s] [plow 0/1]
import sys, math
def hms(s): return f"{s//3600:02d}:{(s%3600)//60:02d}:{s%60:02d}"
def make(path, wet=300, dry=3600, plow=0):
    L = ["[TITLE]", "snow test", "", "[OPTIONS]", "FLOW_UNITS CMS", "INFILTRATION HORTON", "FLOW_ROUTING KINWAVE",
         "START_DATE 01/01/2026", "START_TIME 00:00:00", "REPORT_START_DATE 01/01/2026", "REPORT_START_TIME 00:00:00",
         "END_DATE 01/21/2026", "END_TIME 00:00:00", "REPORT_STEP 01:00:00", f"WET_STEP {hms(wet)}",
         f"DRY_STEP {hms(dry)}", "ROUTING_STEP 30", "", "[TEMPERATURE]", "TIMESERIES  TEMP", "SNOWMELT  1.0  0.5  0.6  50  50  0", "",
         "[RAINGAGES]", "RG1  INTENSITY  1:00  1.0  TIMESERIES  RAIN", "", "[SUBCATCHMENTS]"]
    L += [f"S{i}  RG1  OUT  5  {[20, 40, 60, 80][i]}  {200 + 50*i}  1.0  0  SP1" for i in range(4)]
    L += ["", "[SUBAREAS]"] + [f"S{i}  0.015  0.20  1.5  5.0  25  OUTLET" for i in range(4)]
    L += ["", "[INFILTRATION]"] + [f"S{i}  60  8  3.0  7  0" for i in range(4)]
    L += ["", "[SNOWPACKS]",
          "SP1  PLOWABLE    0.03  0.06  0.0  0.10  0.00  0.00  0.10",
          "SP1  IMPERVIOUS  0.03  0.06  0.0  0.10  0.00  0.00  25",
          "SP1  PERVIOUS    0.03  0.06  0.0  0.20  0.00  0.00  25"]
    if plow:
        L.append("SP1  REMOVAL    2.0  0.3  0.2  0.3  0.1  0.0")
    L += ["", "[OUTFALLS]", "OUT  0  FREE  NO", "", "[TIMESERIES]"]
    for h in range(0, 481):                     # hourly temperature: a cold week, a thaw, refreeze, a warm spell
        base = -8 if h < 150 else (4 if h < 260 else (-5 if h < 380 else 7))
        L.append(f"TEMP  {h}:00  {base + 5*math.sin(2*math.pi*(h % 24 - 9)/24):.2f}")
    for h in range(0, 481):
        i = 2.0 if (20 <= h < 40 or 90 <= h < 100 or 300 <= h < 315) else (4.0 if 200 <= h < 206 else 0.0)
        L.append(f"RAIN  {h}:00  {i}")
    L += ["", "[REPORT]", "INPUT NO", "SUBCATCHMENTS NONE", "NODES NONE", "LINKS NONE", ""]
    open(path, "w").write("\n".join(L))
if __name__ == "__main__":
    a = sys.argv
    make(a[1], *(int(x) for x in a[2:]))
