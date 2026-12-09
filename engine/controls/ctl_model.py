# Control rule test deck (SI: CMS, m). A storage unit drains through an
# orifice; one rule closes the orifice halfway at a given simulation time.
#   python3 ctl_model.py <out.inp> rule_step(hh:mm:ss) premise_hours routing_step_s [variable 0/1]
import sys
def make(path, rule_step, hours, route, var=0):
    L = ["[TITLE]", "rule timing", "", "[OPTIONS]", "FLOW_UNITS CMS", "FLOW_ROUTING DYNWAVE",
         "START_DATE 01/01/2026", "START_TIME 00:00:00", "REPORT_START_DATE 01/01/2026", "REPORT_START_TIME 00:00:00",
         "END_DATE 01/01/2026", "END_TIME 01:00:00", "REPORT_STEP 00:01:00", f"ROUTING_STEP {route}",
         f"VARIABLE_STEP {0.75 if var else 0}", f"RULE_STEP {rule_step}", "",
         "[STORAGE]", "UP  10  4  3  FUNCTIONAL  0  0  2000  0  0", "",
         "[OUTFALLS]", "OUT  9  FREE  NO", "",
         "[ORIFICES]", "R1  UP  OUT  SIDE  10  0.65  NO  0", "",
         "[XSECTIONS]", "R1  CIRCULAR  0.3  0  0  0", "",
         "[CONTROLS]", "RULE R_TIME", f"IF SIMULATION TIME = {hours}", "THEN ORIFICE R1 SETTING = 0.5", "",
         "[REPORT]", "INPUT NO", "CONTROLS YES", "NODES NONE", "LINKS NONE", ""]
    open(path, "w").write("\n".join(L))
if __name__ == "__main__":
    a = sys.argv
    make(a[1], a[2], a[3], a[4], int(a[5]) if len(a) > 5 else 0)
