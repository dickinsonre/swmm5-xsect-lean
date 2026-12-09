# Shared wet-well pump decks (SI: CMS, m). One, two or three pumps draw from one
# wet well, a junction or a storage unit; optionally a gravity overflow weir
# also leaves the wet well. Inflow ramps 0.02 -> 0.10 -> 0.01 m3/s over 4 h.
#   python3 pump_model.py <out.inp> JUNCTION|STORAGE P1|P2 npumps gravity(0/1) curve(FLAT|HEAD)
import sys
def make(path, ww="JUNCTION", first="P1", npumps=2, gravity=0, curve="FLAT"):
    c = {"FLAT": (("PUMP4  0  0.08", "3  0.08"), ("PUMP4  0  0.05", "3  0.05")),
         "HEAD": (("PUMP3  6  0.08", "10  0.02"), ("PUMP3  6  0.05", "10  0.01")),
         "SMALL": (("PUMP4  0  0.03", "3  0.03"), ("PUMP4  0  0.02", "3  0.02"))}[curve]
    c3 = {"FLAT": ("PUMP4  0  0.04", "3  0.04"), "HEAD": ("PUMP3  6  0.04", "10  0.01"), "SMALL": ("PUMP4  0  0.01", "3  0.01")}[curve]
    pumps = {"P1": "P1  WW  O1  C1  ON  0  0", "P2": "P2  WW  O2  C2  ON  0  0", "P3": "P3  WW  O4  C3  ON  0  0"}
    order = ((["P1", "P2"] if first == "P1" else ["P2", "P1"]) + ["P3"])[:npumps]
    wwline = ("[JUNCTIONS]", "J0  12.0  3  0  0  0", "WW  10.0  3  0  0  0") if ww == "JUNCTION" else \
             ("[JUNCTIONS]", "J0  12.0  3  0  0  0", "", "[STORAGE]", "WW  10.0  3  0  FUNCTIONAL  0  0  12.566  0  0")
    L = ["[TITLE]", f"pumps: {ww} wet well, {npumps} pumps, {first} first, gravity {gravity}", "", "[OPTIONS]",
         "FLOW_UNITS CMS", "FLOW_ROUTING DYNWAVE", "START_DATE 01/01/2026", "START_TIME 00:00:00",
         "REPORT_START_DATE 01/01/2026", "REPORT_START_TIME 00:00:00", "END_DATE 01/01/2026", "END_TIME 04:00:00",
         "REPORT_STEP 00:05:00", "ROUTING_STEP 5", "VARIABLE_STEP 0", "", *wwline, "",
         "[OUTFALLS]", "O1  5.0  FREE  NO", "O2  5.0  FREE  NO", "O3  5.0  FREE  NO", "O4  5.0  FREE  NO", "",
         "[CONDUITS]", "C0  J0  WW  80  0.013  0  0  0  0", "",
         "[PUMPS]"] + [pumps[p] for p in order] + [""]
    if gravity:
        L += ["[WEIRS]", "W1  WW  O3  TRANSVERSE  1.5  1.84  NO  0  0  NO", ""]
    L += ["[XSECTIONS]", "C0  CIRCULAR  0.6  0  0  0  1"] + (["W1  RECT_OPEN  1.0  0.5  0  0"] if gravity else []) + ["",
          "[CURVES]", f"C1  {c[0][0]}", f"C1  {c[0][1]}", f"C2  {c[1][0]}", f"C2  {c[1][1]}", f"C3  {c3[0]}", f"C3  {c3[1]}", "",
          "[INFLOWS]", "J0  FLOW  TSIN  FLOW  1.0  1.0", "",
          "[TIMESERIES]", "TSIN  0:00  0.02", "TSIN  1:00  0.10", "TSIN  2:00  0.10", "TSIN  2:30  0.03", "TSIN  4:00  0.01", "",
          "[REPORT]", "INPUT NO", "NODES NONE", "LINKS NONE", ""]
    open(path, "w").write("\n".join(L))
if __name__ == "__main__":
    a = sys.argv
    make(a[1], a[2], a[3], int(a[4]), int(a[5]), a[6])
