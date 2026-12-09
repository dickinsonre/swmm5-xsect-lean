# Vegetative swale deck (SI: CMS, mm, m, ha). Subcatchment S1, 2 ha, 50%
# impervious, all of it routed through five swale units of 46.5 m2 each
# (9.3 m top width, so each unit is 5 m long), 75 mm deep, side slopes run/rise
# as given, 5% longitudinal slope; 50 mm of rain in 6 h; wet step as given.
#   python3 swale_model.py <out.inp> side_slope wet_step_min
import sys
def make(path, side, wet):
    L = ["[TITLE]", "vegetative swale", "", "[OPTIONS]", "FLOW_UNITS CMS", "INFILTRATION GREEN_AMPT", "FLOW_ROUTING KINWAVE",
         "START_DATE 01/01/2026", "START_TIME 00:00:00", "REPORT_START_DATE 01/01/2026", "REPORT_START_TIME 00:00:00",
         "END_DATE 01/03/2026", "END_TIME 00:00:00", "REPORT_STEP 00:15:00", f"WET_STEP 00:{int(wet):02d}:00", "DRY_STEP 01:00:00",
         "ROUTING_STEP 30", "", "[RAINGAGES]", "RG1  INTENSITY  1:00  1.0  TIMESERIES  RAIN", "",
         "[SUBCATCHMENTS]", "S1  RG1  OUT  2  50  100  1  0", "", "[SUBAREAS]", "S1  0.01  0.1  1.27  1.27  25  OUTLET", "",
         "[INFILTRATION]", "S1  50  10  0.25", "", "[OUTFALLS]", "OUT  0  FREE  NO", "",
         "[LID_CONTROLS]", "VS  VS", f"VS  SURFACE  75  0.1  0.1  5.0  {side}", "",
         "[LID_USAGE]", "S1  VS  5  46.5  9.3  0  50  0  *  *  0", "",
         "[TIMESERIES]", "RAIN  0:00  2", "RAIN  1:00  8", "RAIN  2:00  20", "RAIN  3:00  12", "RAIN  4:00  6", "RAIN  5:00  2", "RAIN  6:00  0", "",
         "[REPORT]", "INPUT NO", "SUBCATCHMENTS NONE", "NODES NONE", "LINKS NONE", ""]
    open(path, "w").write("\n".join(L))
if __name__ == "__main__":
    make(sys.argv[1], sys.argv[2], sys.argv[3])
