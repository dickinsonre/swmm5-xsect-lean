# USEPA #206: curve number inter-event time while water stays ponded (SI).
# One fully pervious subcatchment, CN 80, 2-day drying time, 5 mm depression
# storage, two identical 150 mm storms 6 days apart. Evaporation in mm/day as argv[2].
import sys
ev = sys.argv[2]
L = ["[TITLE]", "USEPA #206 CN inter-event time with ponded water", "", "[OPTIONS]", "FLOW_UNITS CMS",
     "INFILTRATION CURVE_NUMBER", "FLOW_ROUTING KINWAVE", "START_DATE 01/01/2024", "START_TIME 00:00:00",
     "REPORT_START_DATE 01/01/2024", "REPORT_START_TIME 00:00:00", "END_DATE 01/09/2024", "END_TIME 00:00:00",
     "WET_STEP 00:05:00", "DRY_STEP 00:05:00", "REPORT_STEP 00:05:00", "ROUTING_STEP 0:00:30", "",
     "[EVAPORATION]", f"CONSTANT {ev}", "", "[RAINGAGES]", "RG1 INTENSITY 6:00 1.0 TIMESERIES R", "",
     "[SUBCATCHMENTS]", "S1 RG1 O1 1 0 100 1.0 0", "", "[SUBAREAS]", "S1 0.012 0.15 1 5 0 OUTLET", "",
     "[INFILTRATION]", "S1 80 0 2", "", "[OUTFALLS]", "O1 0 FREE", "", "[TIMESERIES]"]
for d in ("01/01/2024", "01/07/2024"):
    L += [f"R {d} 00:00 25", f"R {d} 06:00 0"]
L += ["", "[REPORT]", "SUBCATCHMENTS ALL"]
open(sys.argv[1], "w").write("\n".join(L) + "\n")
