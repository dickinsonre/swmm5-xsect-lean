# RDII test decks (SI: LPS, mm, ha). One sewershed node J1 with RTK inflow,
# one conduit to an outfall. A 10 mm/hr storm (1 hour by default), then 2 days dry.
#   python3 rdii_model.py <out.inp> T K R wet_step_s gage_interval_min [area_ha] [storm_min] [ia_max ia_rec ia_init]
import sys
def hms(s): return f"{s//3600:02d}:{(s%3600)//60:02d}:{s%60:02d}"
def make(path, T, K, R, wet, gi, area=50.0, ia=(0, 0, 0), routing="DYNWAVE", rdii_as_inflow=None, end="01/03/2026", storm=60):
    L = ["[TITLE]", "rdii test", "", "[OPTIONS]", "FLOW_UNITS LPS", "INFILTRATION HORTON", f"FLOW_ROUTING {routing}",
         "START_DATE 01/01/2026", "START_TIME 00:00:00", "REPORT_START_DATE 01/01/2026", "REPORT_START_TIME 00:00:00",
         f"END_DATE {end}", "END_TIME 00:00:00", "REPORT_STEP 00:05:00", f"WET_STEP {hms(wet)}", f"DRY_STEP {hms(wet)}",
         "ROUTING_STEP 5", "", "[RAINGAGES]", f"RG1  INTENSITY  {hms(gi*60)[:5]}  1.0  TIMESERIES  RAIN", "",
         "[JUNCTIONS]", "J1  10  3  0  0  0", "", "[OUTFALLS]", "OUT  9  FREE  NO", "",
         "[CONDUITS]", "C1  J1  OUT  200  0.013  0  0  0  0", "", "[XSECTIONS]", "C1  CIRCULAR  0.6  0  0  0  1", ""]
    if rdii_as_inflow is None:
        L += ["[HYDROGRAPHS]", "UH1  RG1",
              f"UH1  ALL  SHORT  {R}  {T}  {K}  {ia[0]}  {ia[1]}  {ia[2]}", "",
              "[RDII]", f"J1  UH1  {area}", ""]
    else:
        L += ["[INFLOWS]", "J1  FLOW  QIN  FLOW  1.0  1.0", ""]
    L += ["[TIMESERIES]"]
    steps = storm // gi
    for i in range(steps + 1):
        L.append(f"RAIN  {hms(i*gi*60)[:5]}  {10.0 if i < steps else 0.0}")
    L.append(f"RAIN  48:00  0.0")
    if rdii_as_inflow is not None:
        L += rdii_as_inflow
    L += ["", "[REPORT]", "INPUT NO", "NODES NONE", "LINKS NONE", ""]
    open(path, "w").write("\n".join(L))
if __name__ == "__main__":
    a = sys.argv
    make(a[1], float(a[2]), float(a[3]), float(a[4]), int(a[5]), int(a[6]), float(a[7]) if len(a) > 7 else 50.0,
         storm=int(a[8]) if len(a) > 8 else 60, ia=tuple(a[9:12]) if len(a) > 11 else (0, 0, 0))
