# Kinematic wave decks (SI: CMS, m). Five conduits of different shapes in a
# chain (circular, egg, horseshoe, closed rectangle, trapezoid) take a pulse
# that peaks at 1.5 times the first pipe's capacity; then divider D1 splits
# the flow between a main and a diversion branch, each to its own outfall.
#   python3 kw_model.py <out.inp> CUTOFF|OVERFLOW|TABULAR|WEIR routing_step_s peak_cms
import sys
def make(path, dtype, step, peak):
    div = {"CUTOFF": "CUTOFF  0.3", "OVERFLOW": "OVERFLOW", "TABULAR": "TABULAR  DC",
           "WEIR": "WEIR  0.2  0.5  1.84"}[dtype]
    L = ["[TITLE]", f"kw, {dtype} divider", "", "[OPTIONS]", "FLOW_UNITS CMS", "FLOW_ROUTING KINWAVE",
         "START_DATE 01/01/2026", "START_TIME 00:00:00", "REPORT_START_DATE 01/01/2026", "REPORT_START_TIME 00:00:00",
         "END_DATE 01/01/2026", "END_TIME 08:00:00", "REPORT_STEP 00:05:00", f"ROUTING_STEP {step}", "", "[JUNCTIONS]"]
    inv = [20.0, 19.6, 19.2, 18.8, 18.4]
    L += [f"J{i}  {e}  3  0  0  0" for i, e in enumerate(inv)]
    L += ["", "[DIVIDERS]", f"D1  18.0  CD  {div}  3  0  0  0", "",
          "[OUTFALLS]", "OM  16.0  FREE  NO", "OD  16.0  FREE  NO", "", "[CONDUITS]"]
    names = [f"J{i}" for i in range(5)] + ["D1"]
    L += [f"C{i}  {names[i]}  {names[i+1]}  200  0.013  0  0  0  0" for i in range(5)]
    L += ["CM  D1  OM  200  0.013  0  0  0  0", "CD  D1  OD  200  0.013  0  0  0  0", "",
          "[XSECTIONS]", "C0  CIRCULAR  0.9  0  0  0  1", "C1  EGG  1.1  0  0  0  1", "C2  HORSESHOE  1.0  0  0  0  1",
          "C3  RECT_CLOSED  0.9  1.2  0  0  1", "C4  TRAPEZOIDAL  1.0  1.0  1  1  1",
          "CM  CIRCULAR  0.9  0  0  0  1", "CD  CIRCULAR  0.9  0  0  0  1", "",
          "[CURVES]", "DC  DIVERSION  0  0", "DC  0.3  0", "DC  1.0  0.5", "DC  3.0  2.0", "",
          "[INFLOWS]", "J0  FLOW  PULSE  FLOW  1.0  1.0", "",
          "[TIMESERIES]", "PULSE  0:00  0.02", "PULSE  1:00  %g" % peak, "PULSE  3:00  %g" % peak, "PULSE  4:00  0.02", "PULSE  8:00  0.02", "",
          "[REPORT]", "INPUT NO", "NODES NONE", "LINKS NONE", ""]
    open(path, "w").write("\n".join(L))
if __name__ == "__main__":
    a = sys.argv; make(a[1], a[2], a[3], float(a[4]))
