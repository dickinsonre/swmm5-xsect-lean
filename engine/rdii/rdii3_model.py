# Finding 10 regression decks: three volumes side by side (SI: LPS, mm, ha).
# One node with RTK inflow from up to three triangles, monthly parameter sets
# allowed, storms given on the gage's own grid. Also returns the expected RDII
# volume from integrating the RTK triangles independently: each gage interval's
# rain depth times the sum of its month's R values (a triangle's area is 1).
#   import rdii3_model; rdii3_model.make(path, case)
CASES = {
  # name: (gage_min, wet_s, {month: [(R, T, K), ...]}, [(start_h, dur_min, mm_per_hr)], area_ha, start_date)
  "control":      (5, 300,  {0: [(0.1, 1.0, 2.0)]},                                  [(2.0, 60, 10.0)], 50, "01/10/2026"),
  "hourly_1h":    (60, 3600, {0: [(0.1, 0.75, 1.0)]},                                [(2.0, 60, 10.0)], 50, "01/10/2026"),
  "three_tri":    (15, 900, {0: [(0.02, 0.2, 1.5), (0.03, 1.0, 2.0), (0.04, 4.0, 3.0)]}, [(1.0, 15, 20.0), (8.25, 45, 6.0)], 50, "01/10/2026"),
  "three_tri_5m": (5, 300,  {0: [(0.02, 0.25, 1.0), (0.03, 1.0, 2.0), (0.04, 4.0, 3.0)]}, [(1.0, 15, 20.0), (8.25, 45, 6.0)], 50, "01/10/2026"),
  "month_edge":   (15, 900, {1: [(0.10, 0.5, 2.0)], 2: [(0.05, 0.5, 2.0)]},          [(23.0, 120, 8.0)], 50, "01/31/2026"),
}
MONTHS = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
def hms(s): return f"{s//3600:02d}:{(s%3600)//60:02d}:{s%60:02d}"
def make(path, case):
    gi, wet, sets, storms, area, start = CASES[case]
    m0, d0, y0 = map(int, start.split("/"))
    L = ["[TITLE]", f"rdii three volumes: {case}", "", "[OPTIONS]", "FLOW_UNITS LPS", "FLOW_ROUTING DYNWAVE",
         f"START_DATE {start}", "START_TIME 00:00:00", f"REPORT_START_DATE {start}", "REPORT_START_TIME 00:00:00",
         f"END_DATE {m0:02d}/{d0+4 if d0 < 27 else 4:02d}/2026" if d0 < 27 else "END_DATE 02/04/2026", "END_TIME 00:00:00",
         "REPORT_STEP 00:15:00", f"WET_STEP {hms(wet)}", f"DRY_STEP {hms(wet)}", "ROUTING_STEP 5", "",
         "[RAINGAGES]", f"RG1  INTENSITY  {hms(gi*60)[:5]}  1.0  TIMESERIES  RAIN", "",
         "[JUNCTIONS]", "J1  10  3  0  0  0", "", "[OUTFALLS]", "OUT  9  FREE  NO", "",
         "[CONDUITS]", "C1  J1  OUT  200  0.013  0  0  0  0", "", "[XSECTIONS]", "C1  CIRCULAR  0.9  0  0  0  1", "",
         "[HYDROGRAPHS]", "UH1  RG1"]
    for m, tris in sets.items():
        mon = "ALL" if m == 0 else MONTHS[m - 1]
        for (R, T, K), resp in zip(tris, ("SHORT", "MEDIUM", "LONG")):
            L.append(f"UH1  {mon}  {resp}  {R}  {T}  {K}  0  0  0")
    L += ["", "[RDII]", f"J1  UH1  {area}", "", "[TIMESERIES]"]
    expected = 0.0; gage = 0.0
    for h0, dur, i in storms:
        n = dur // gi
        for k in range(n):
            t = int(h0 * 3600) + k * gi * 60
            L.append(f"RAIN  {start} {hms(t)[:5]}  {i}" if t < 86400 else f"RAIN  {'02/01/2026' if case == 'month_edge' else start} {hms(t - 86400)[:5]}  {i}")
            depth = i * gi / 60.0                                   # mm
            mon = 1 if (case == "month_edge" and t < 86400) else (2 if case == "month_edge" else 0)
            tris = sets.get(mon, sets.get(0))
            gage += depth; expected += depth * sum(R for R, _, _ in tris)
        t_end = int(h0 * 3600) + n * gi * 60
        L.append(f"RAIN  {start} {hms(t_end)[:5]}  0" if t_end < 86400 else f"RAIN  {'02/01/2026' if case == 'month_edge' else start} {hms(t_end - 86400)[:5]}  0")
    L += ["", "[REPORT]", "INPUT NO", "NODES NONE", "LINKS NONE", ""]
    open(path, "w").write("\n".join(L))
    m3 = lambda mm: mm / 1000 * area * 1e4
    return m3(gage), m3(expected)
