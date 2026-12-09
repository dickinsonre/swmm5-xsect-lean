# Copies of subcatch.c and infil.c (EPA SWMM v5.2.4):
#   subcatch_c.c  - counts the losses booked beyond the water available (finding 8)
#   subcatch_f.c  - the same counter, plus the fix: take the excess back off Vevap
#   infil_p.c     - records the inputs and outputs of curvenum_getInfil
#   python3 patch_runoff.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
def patch(name, newname, edits):
    s = open(os.path.join(src, name)).read()
    for a, b in edits:
        assert s.count(a) == 1, (name, a)
        s = s.replace(a, b)
    open(os.path.join(out, newname), "w").write(s)
anchor = "    if ( surfEvap + infil >= surfMoisture )\n    {\n        subarea->depth = 0.0;\n"
count = ("    if ( surfEvap + infil >= surfMoisture )\n    {\n"
         "        { extern double XS_VOL; extern long XS_N; double xs = surfEvap + infil - surfMoisture;\n"
         "          if (xs > 0.0) { XS_VOL += xs * area * tStep; XS_N++; }%s }\n"
         "        subarea->depth = 0.0;\n")
glob = ("#include \"headers.h\"\n", "#include \"headers.h\"\ndouble XS_VOL = 0.0; long XS_N = 0;\n")
patch("subcatch.c", "subcatch_c.c", [glob, (anchor, count % "")])
patch("subcatch.c", "subcatch_f.c", [glob, (anchor, count %
      "\n          if (xs > 0.0) { if (xs > surfEvap) xs = surfEvap; Vevap -= xs * area * tStep; }")])
patch("infil.c", "infil_p.c", [
  ("#include \"headers.h\"\n", "#include \"headers.h\"\n#include <stdio.h>\nFILE* CNPROBE = NULL;\n"),
  ("double curvenum_getInfil(TCurveNum *infil, double tstep, double irate,\n    double depth)\n",
   "static double curvenum_getInfil_orig(TCurveNum *infil, double tstep, double irate, double depth);\n"
   "double curvenum_getInfil(TCurveNum *infil, double tstep, double irate,\n    double depth)\n"
   "{\n    TCurveNum a = *infil; double f = curvenum_getInfil_orig(infil, tstep, irate, depth);\n"
   "    if (CNPROBE) fprintf(CNPROBE, \"C %a %a %a %a %a %a %a %a %a %a %a %a %a %a %a %a %a %a %a %a\\n\",\n"
   "        a.Smax, a.regen, a.Tmax, Evap.recoveryFactor, a.P, a.F, a.f, a.Se, a.S, a.T, tstep, irate, depth,\n"
   "        f, infil->P, infil->F, infil->f, infil->Se, infil->S, infil->T);\n"
   "    return f;\n}\n"
   "static double curvenum_getInfil_orig(TCurveNum *infil, double tstep, double irate,\n    double depth)\n"),
])
