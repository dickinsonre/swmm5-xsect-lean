# Copy of gwater.c (EPA SWMM v5.2.4):
#   gwater_p.c - for every groundwater step, records the aquifer water before
#                and after (upper depth x theta + lower depth x porosity), the
#                volumes booked to the mass balance, and whether the state was
#                clamped after the ODE solve; also the deep loss booked, the
#                steps where the deep-loss cap lowerDepth/Tstep binds, and the
#                booked loss beyond the lower zone's water (depth x porosity)
#                on those steps. Sums are printed by gw_main.c.
#   python3 patch_gw.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
s = open(os.path.join(src, "gwater.c")).read()
def edit(s, a, b):
    assert s.count(a) == 1, a
    return s.replace(a, b)
s = edit(s, "#include \"headers.h\"\n", "#include \"headers.h\"\n#include <stdio.h>\n"
  "double GW_RES_CLAMP = 0, GW_RES_FREE = 0, GW_W0 = -1, GW_BOOKED = 0; long GW_N_CLAMP = 0, GW_N = 0;\n"
  "double GW_RES_CAP = 0, GW_DEEP = 0, GW_DEEP_OVER = 0; long GW_N_CAP = 0;\n"
  "int GW_CLAMPED;\n")
s = edit(s, "    odesolve_integrate(x, 2, 0, tStep, GWTOL, tStep, getDxDt);\n",
  "    double w0_ = (TotalDepth - x[LOWERDEPTH]) * x[THETA] + x[LOWERDEPTH] * A.porosity;\n"
  "    if (GW_W0 < 0) GW_W0 = w0_ * Area;\n"
  "    odesolve_integrate(x, 2, 0, tStep, GWTOL, tStep, getDxDt);\n"
  "    { double t0 = x[THETA], d0 = x[LOWERDEPTH];\n")
s = edit(s, "    // --- save new values of state values\n",
  "    GW_CLAMPED = (x[THETA] != t0 || x[LOWERDEPTH] != d0); }\n"
  "    // --- save new values of state values\n")
s = edit(s, "    updateMassBal(Area, tStep);\n",
  "    updateMassBal(Area, tStep);\n"
  "    { double w1 = (TotalDepth - x[LOWERDEPTH]) * x[THETA] + x[LOWERDEPTH] * A.porosity;\n"
  "      double booked = (Infil - UpperEvap - LowerEvap - LowerLoss) * tStep - 0.5 * (GW->oldFlow + GW->newFlow) * tStep;\n"
  "      double res = (booked - (w1 - w0_)) * Area;\n"
  "      GW_BOOKED += booked * Area; GW_N++;\n"
  "      if (GW_CLAMPED) { GW_RES_CLAMP += res; GW_N_CLAMP++; } else GW_RES_FREE += res;\n"
  "      GW_DEEP += LowerLoss * tStep * Area;\n"
  "      if ( A.lowerLossCoeff > 0 && LowerLoss >= x[LOWERDEPTH]/Tstep * (1 - 1e-12) && x[LOWERDEPTH] > 0 )\n"
  "      {   GW_N_CAP++; GW_RES_CAP += res;\n"
  "          GW_DEEP_OVER += (LowerLoss * tStep - x[LOWERDEPTH] * A.porosity) * Area; } }\n")
open(os.path.join(out, "gwater_p.c"), "w").write(s)
