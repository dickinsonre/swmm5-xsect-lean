# More inlet decks (SI: CMS, m). A street (or open channel) conduit S1 from J1
# to J2 carries a ramped flow; inlet G1 on S1 drains to sewer node M1.
#   python3 inlet2_model.py <out.inp> design placement street [peak_cms]
#   design:    GRATE (P_BAR-50), CURB, COMBO (grate + curb), SLOTTED, CUSTOM (capture curve), DROP_GRATE
#   placement: ON_GRADE (J2 drains to an outfall) or ON_SAG (J2 is a dead end)
#   street:    TWO (two-sided street), ONE (one-sided), RECT (rectangular open channel),
#              TRAP (trapezoidal channel), IRR (irregular transect shaped like a street)
import sys
def make(path, design, place, street, peak=1.0):
    ins = {"GRATE": ["G1  GRATE  0.9  0.6  P_BAR-50"], "CURB": ["G1  CURB  1.5  0.15  HORIZONTAL"],
           "COMBO": ["G1  GRATE  0.9  0.6  P_BAR-50", "G1  CURB  1.5  0.15  HORIZONTAL"],
           "SLOTTED": ["G1  SLOTTED  2.0  0.05"], "CUSTOM": ["G1  CUSTOM  CAP"],
           "DROP_GRATE": ["G1  DROP_GRATE  0.9  0.6  P_BAR-50"]}[design]
    xs = {"TWO": "S1  STREET  ST1", "ONE": "S1  STREET  ST2", "RECT": "S1  RECT_OPEN  0.5  3  0  0",
          "TRAP": "S1  TRAPEZOIDAL  0.5  2  2  2", "IRR": "S1  IRREGULAR  TR1"}[street]
    xs2 = xs.replace("S1", "S2", 1)
    L = ["[TITLE]", f"{design} inlet {place} on {street}", "", "[OPTIONS]", "FLOW_UNITS CMS", "FLOW_ROUTING DYNWAVE",
         "START_DATE 01/01/2026", "START_TIME 00:00:00", "REPORT_START_DATE 01/01/2026", "REPORT_START_TIME 00:00:00",
         "END_DATE 01/01/2026", "END_TIME 02:00:00", "REPORT_STEP 00:01:00", "ROUTING_STEP 1", "VARIABLE_STEP 0", "",
         "[JUNCTIONS]", "J1  22.00  0.5  0  0  0", "J2  20  0.5  0  0  0", "M1  17  3  0  0  0", "",
         "[OUTFALLS]", "OUT  16.5  FREE  NO"] + (["OUT2  19.9  FREE  NO"] if place == "ON_GRADE" else []) + ["",
         "[CONDUITS]", "S1  J1  J2  100  0.016  0  0  0  0"] + (["S2  J2  OUT2  10  0.016  0  0  0  0"] if place == "ON_GRADE" else []) + [
         "P1  M1  OUT  50  0.013  0  0  0  0", "",
         "[XSECTIONS]", xs] + ([xs2] if place == "ON_GRADE" else []) + ["P1  CIRCULAR  0.9  0  0  0  1", "",
         "[STREETS]", "ST1  8  0.15  2  0.016", "ST2  8  0.15  1  0.016", "",
         "[INLETS]"] + ins + ["", "[INLET_USAGE]", f"S1  G1  M1  1  0  0  0  0  {place}", "",
         "[TRANSECTS]", "NC  0.016  0.016  0.016", "X1  TR1  7  0  0  0  0  0  0  0  0",
         "GR  0.5  0  0.15  0.3  0  0.5  0.02  4  0.12  7.7  0.15  8  0.5  8.3", "",
         "[CURVES]", "CAP  DIVERSION  0  0", "CAP  0.2  0.1", "CAP  1.0  0.3", "CAP  3.0  0.5", "",
         "[INFLOWS]", "J1  FLOW  RAMP  FLOW  1.0  1.0", "",
         "[TIMESERIES]", "RAMP  0:00  0.0", f"RAMP  1:30  {peak}", f"RAMP  2:00  {peak}", "",
         "[REPORT]", "INPUT NO", "NODES NONE", "LINKS NONE", ""]
    open(path, "w").write("\n".join(L))
if __name__ == "__main__":
    a = sys.argv; make(a[1], a[2], a[3], a[4], float(a[5]) if len(a) > 5 else 1.0)
