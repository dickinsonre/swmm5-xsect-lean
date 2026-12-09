# Buildup and treatment decks (SI: CMS, kg/ha, mg/L).
#   python3 bt_model.py <out.inp> buildup POW|EXP|SAT <dry_step_s>
#     One 10 ha subcatchment, no rain for 10 days (the run ends as rain starts);
#     buildup per unit area with max 50 kg/ha. Analytic buildup at 10 days:
#     POW 4·t^0.5, EXP 50(1 - e^-0.3t), SAT 50 t/(3 + t).
#   python3 bt_model.py <out.inp> treat REMOVAL|CONCEN|HRT <routing_step_s>
#     A constant 0.2 m3/s at 100 mg/L into storage unit ST (treated), then a
#     conduit to an outfall. REMOVAL: R = 0.6; CONCEN: C = 0.25*TSS;
#     HRT: R = 1 - exp(-0.5 HRT), HRT in hours (first-order removal over the
#     hydraulic residence time).
import sys
def make(path, mode, kind, step):
    step = int(step)
    if mode == "buildup":
        f = {"POW": "POW  50  4  0.5", "EXP": "EXP  50  0.3  0", "SAT": "SAT  50  0  3"}[kind]
        L = ["[TITLE]", f"buildup {kind}", "", "[OPTIONS]", "FLOW_UNITS CMS", "INFILTRATION HORTON", "FLOW_ROUTING KINWAVE",
             "START_DATE 01/01/2026", "START_TIME 00:00:00", "REPORT_START_DATE 01/01/2026", "REPORT_START_TIME 00:00:00",
             "END_DATE 01/11/2026", "END_TIME 00:00:00", "REPORT_STEP 01:00:00", "WET_STEP 00:05:00",
             f"DRY_STEP {step//3600:02d}:{(step%3600)//60:02d}:00", "ROUTING_STEP 30", "", "[RAINGAGES]",
             "RG1  INTENSITY  1:00  1.0  TIMESERIES  RAIN", "", "[SUBCATCHMENTS]", "S1  RG1  OUT  10  80  300  1.0  0", "",
             "[SUBAREAS]", "S1  0.015  0.20  1.5  5.0  25  OUTLET", "", "[INFILTRATION]", "S1  60  8  3.0  7  0", "",
             "[OUTFALLS]", "OUT  0  FREE  NO", "", "[POLLUTANTS]", "TSS  MG/L  0  0  0  0  NO  *  0  0  0", "",
             "[LANDUSES]", "URBAN", "", "[COVERAGES]", "S1  URBAN  100", "", "[BUILDUP]", f"URBAN  TSS  {f}  AREA", "",
             "[WASHOFF]", "URBAN  TSS  EXP  0.2  1.2  0  0", "", "[TIMESERIES]",
             "RAIN  01/01/2026 00:00  0", "RAIN  01/11/2026 00:00  10", "RAIN  01/11/2026 02:00  0", "",
             "[REPORT]", "INPUT NO", "SUBCATCHMENTS NONE", "NODES NONE", "LINKS NONE", ""]
    else:
        t = {"REMOVAL": "ST  TSS  R = 0.6", "CONCEN": "ST  TSS  C = 0.25 * TSS", "HRT": "ST  TSS  R = 1 - EXP(-0.5 * HRT)"}[kind]
        L = ["[TITLE]", f"treatment {kind}", "", "[OPTIONS]", "FLOW_UNITS CMS", "FLOW_ROUTING DYNWAVE",
             "START_DATE 01/01/2026", "START_TIME 00:00:00", "REPORT_START_DATE 01/01/2026", "REPORT_START_TIME 00:00:00",
             "END_DATE 01/03/2026", "END_TIME 00:00:00", "REPORT_STEP 00:15:00", f"ROUTING_STEP {step}", "VARIABLE_STEP 0", "",
             "[JUNCTIONS]", "J1  12  3  0  0  0", "", "[STORAGE]", "ST  10  3  1  FUNCTIONAL  0  0  2000  0  0", "",
             "[OUTFALLS]", "OUT  5  FREE  NO", "", "[CONDUITS]", "C1  J1  ST  100  0.013  0  0  0  0",
             "C2  ST  OUT  100  0.013  0  0  0  0", "", "[XSECTIONS]", "C1  CIRCULAR  0.6  0  0  0  1",
             "C2  CIRCULAR  0.3  0  0  0  1", "", "[POLLUTANTS]", "TSS  MG/L  0  0  0  0  NO  *  0  0  0", "",
             "[INFLOWS]", "J1  FLOW  \"\"  FLOW  1.0  1.0  0.2", "J1  TSS  \"\"  CONCEN  1.0  1.0  100", "",
             "[TREATMENT]", t, "", "[REPORT]", "INPUT NO", "NODES ALL", "LINKS NONE", ""]
    open(path, "w").write("\n".join(L))
if __name__ == "__main__":
    make(*sys.argv[1:5])
