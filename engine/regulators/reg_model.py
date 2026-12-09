# Regulator test deck (SI: CMS, m). An upstream storage unit fills slowly
# through a side orifice or a transverse weir into a downstream storage held
# at a fixed level by an outfall, so the tailwater sits above the crest.
#   python3 reg_model.py <out.inp> ORIFICE|WEIR [tailwater_above_crest_m] [surcharge YES/NO]
import sys
def make(path, kind="ORIFICE", tw=0.15, surch="YES"):
    L = ["[TITLE]", f"{kind} through the crown, tailwater {tw} m above crest", "", "[OPTIONS]", "FLOW_UNITS CMS",
         "FLOW_ROUTING DYNWAVE", "START_DATE 01/01/2026", "START_TIME 00:00:00", "REPORT_START_DATE 01/01/2026",
         "REPORT_START_TIME 00:00:00", "END_DATE 01/01/2026", "END_TIME 12:00:00", "REPORT_STEP 00:01:00",
         "ROUTING_STEP 1", "VARIABLE_STEP 0", "", "[STORAGE]",
         "UP  10  4  0.0  FUNCTIONAL  0  0  400  0  0",
         "DN  10  4  " + f"{0.5 + tw:.3f}" + "  FUNCTIONAL  0  0  5000  0  0", "",
         "[OUTFALLS]", f"OUT  10  FIXED  {10.5 + tw:.3f}  NO", ""]
    if kind == "ORIFICE":
        L += ["[ORIFICES]", "R1  UP  DN  SIDE  0.5  0.65  NO  0", ""]
        L += ["[XSECTIONS]", "R1  RECT_CLOSED  0.4  1.0  0  0", "C2  CIRCULAR  1.5  0  0  0  1", ""]
    else:
        L += ["[WEIRS]", f"R1  UP  DN  TRANSVERSE  0.5  1.84  NO  0  0  {surch}", ""]
        L += ["[XSECTIONS]", "R1  RECT_OPEN  0.4  1.0  0  0", "C2  CIRCULAR  1.5  0  0  0  1", ""]
    L += ["[CONDUITS]", "C2  DN  OUT  50  0.013  0  0  0  0", "",
          "[INFLOWS]", "UP  FLOW  RAMP  FLOW  1.0  1.0", "",
          "[TIMESERIES]", "RAMP  0:00  0.0", "RAMP  12:00  1.2", "",
          "[REPORT]", "INPUT NO", "NODES NONE", "LINKS NONE", ""]
    open(path, "w").write("\n".join(L))
if __name__ == "__main__":
    a = sys.argv
    make(a[1], a[2], float(a[3]) if len(a) > 3 else 0.15, a[4] if len(a) > 4 else "YES")
