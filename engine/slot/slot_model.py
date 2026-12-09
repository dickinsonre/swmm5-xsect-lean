# Surcharged pipe chain for the Preissmann slot (SI: CMS, m). Four 0.6 m pipes
# on a mild slope into a 0.45 m outlet pipe; a 3-hour pulse surcharges the
# chain to roughly two to three pipe depths; junctions 4 m deep, ponding off.
#   python3 slot_model.py <out.inp> SLOT|EXTRAN routing_step_s peak_cms
import sys
DEPTH = 1.6
def make(path, method, step, peak):
    L = ["[TITLE]", f"surcharged chain, {method}", "", "[OPTIONS]", "FLOW_UNITS CMS", "FLOW_ROUTING DYNWAVE",
         f"SURCHARGE_METHOD {method}", "START_DATE 01/01/2026", "START_TIME 00:00:00", "REPORT_START_DATE 01/01/2026",
         "REPORT_START_TIME 00:00:00", "END_DATE 01/01/2026", "END_TIME 06:00:00", "REPORT_STEP 00:01:00",
         f"ROUTING_STEP {step}", "VARIABLE_STEP 0", "", "[JUNCTIONS]"]
    inv = [10.0, 9.9, 9.8, 9.7, 9.6]
    L += [f"J{i}  {e}  {DEPTH}  0  0  0" for i, e in enumerate(inv)]
    L += ["", "[OUTFALLS]", "OUT  9.4  FREE  NO", "", "[CONDUITS]"]
    names = [f"J{i}" for i in range(5)] + ["OUT"]
    L += [f"C{i}  {names[i]}  {names[i+1]}  100  0.013  0  0  0  0" for i in range(5)]
    L += ["", "[XSECTIONS]"] + [f"C{i}  CIRCULAR  {0.6 if i < 4 else 0.45}  0  0  0  1" for i in range(5)]
    L += ["", "[INFLOWS]", "J0  FLOW  PULSE  FLOW  1.0  1.0", "",
          "[TIMESERIES]", "PULSE  0:00  0.05", "PULSE  1:00  %g" % peak, "PULSE  4:00  %g" % peak, "PULSE  5:00  0.05", "",
          "[REPORT]", "INPUT NO", "NODES ALL", "LINKS NONE", ""]
    open(path, "w").write("\n".join(L))
if __name__ == "__main__":
    a = sys.argv
    if len(a) > 5: DEPTH = float(a[5])
    make(a[1], a[2], a[3], float(a[4]))
