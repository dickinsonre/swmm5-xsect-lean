# Copies of infil.c (EPA SWMM v5.2.4):
#   infil_g.c   - records the inputs and outputs of every grnampt_getInfil call
#                 (subcatchments and storage-node seepage alike)
#   infil_gf.c  - the same probe, plus finding 9's fix: grnampt_getF2 takes the
#                 Newton step before testing it against the tolerance
#   infil_gr.c  - the fix run to a 1e-13 ft tolerance, as a reference solution
#   python3 patch_ga.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
s0 = open(os.path.join(src, "infil.c")).read()
def edit(s, a, b):
    assert s.count(a) == 1, a
    return s.replace(a, b)
s = edit(s0, "#include \"headers.h\"\n", "#include \"headers.h\"\n#include <stdio.h>\nFILE* GAPROBE = NULL;\n")
s = edit(s, "double grnampt_getInfil(TGrnAmpt *infil, double tstep, double irate,\n    double depth, int modelType) \n",
 "static double grnampt_getInfil_orig(TGrnAmpt *infil, double tstep, double irate, double depth, int modelType);\n"
 "double grnampt_getInfil(TGrnAmpt *infil, double tstep, double irate,\n    double depth, int modelType)\n"
 "{\n    TGrnAmpt a = *infil; double f = grnampt_getInfil_orig(infil, tstep, irate, depth, modelType);\n"
 "    if (GAPROBE) fprintf(GAPROBE, \"G %a %a %a %a %a %a %d %a %a %a %a %a %a %d %a %a %a %a %a %d %a\\n\",\n"
 "        Fumax, a.Ks * InfilFactor, a.Lu * sqrt(InfilFactor), Evap.recoveryFactor, a.S, a.IMDmax,\n"
 "        modelType == GREEN_AMPT, tstep, irate, depth, a.IMD, a.F, a.Fu, (int)a.Sat, a.T,\n"
 "        f, infil->IMD, infil->F, infil->Fu, (int)infil->Sat, infil->T);\n"
 "    return f;\n}\n"
 "static double grnampt_getInfil_orig(TGrnAmpt *infil, double tstep, double irate,\n    double depth, int modelType) \n")
open(os.path.join(out, "infil_g.c"), "w").write(s)
s = edit(s, "        if ( fabs(df2) < 0.00001 )\n        {\n            return MAX(f2, f2min);\n        }\n        f2 -= df2;\n",
            "        f2 -= df2;\n        if ( fabs(df2) < 0.00001 )\n        {\n            return MAX(f2, f2min);\n        }\n")
open(os.path.join(out, "infil_gf.c"), "w").write(s)
# infil_gr.c - a reference: the same Newton loop run to 1e-13 ft, 100 iterations
s = edit(s, "fabs(df2) < 0.00001", "fabs(df2) < 1.0e-13")
s = edit(s, "for ( i = 1; i <= 20; i++ )", "for ( i = 1; i <= 100; i++ )")
open(os.path.join(out, "infil_gr.c"), "w").write(s)
