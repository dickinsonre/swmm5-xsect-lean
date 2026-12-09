# Copy of kinwave.c (EPA SWMM v5.2.4):
#   kinwave_k.c - counts solveContinuity's return codes (>0 Newton
#                 evaluations, -1 failure, -2 flow above full, -3 below zero)
#                 and records the largest |f(aout)| at the area Newton returns,
#                 f = Beta1 S(a) + C1 a + C2, the equation it solves.
#   python3 patch_kw.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
s = open(os.path.join(src, "kinwave.c")).read()
def edit(a, b):
    global s
    assert s.count(a) == 1, a
    s = s.replace(a, b)
edit('#include "headers.h"\n', '#include "headers.h"\nlong KW_N = 0, KW_FAIL = 0, KW_FULL = 0, KW_ZERO = 0, KW_EVALS = 0, KW_MAXEV = 0; double KW_MAXF = 0;\n')
edit("        result = solveContinuity(qin, ain, &aout);\n",
     "        result = solveContinuity(qin, ain, &aout);\n"
     "        { double f_, df_; KW_N++;\n"
     "          if (result == -1) KW_FAIL++; else if (result == -2) KW_FULL++; else if (result == -3) KW_ZERO++;\n"
     "          else { KW_EVALS += result; if (result > KW_MAXEV) KW_MAXEV = result;\n"
     "                 evalContinuity(aout, &f_, &df_, NULL); if (fabs(f_) > KW_MAXF) KW_MAXF = fabs(f_); } }\n")
open(os.path.join(out, "kinwave_k.c"), "w").write(s)

# kinwave_f.c - finding 28's fix: cap the normalised inflow at full flow
#               before the continuity solve, as is already done for the inflow
#               the conduit books (Conduit.q1) after it. Stock solves with the
#               uncapped inflow, so the conduit passes the whole inflow on while
#               flowrout.c also floods the excess at the upstream node.
s2 = s.replace("    if ( qin >= 1.0 ) ain = 1.0;\n", "    if ( qin >= 1.0 ) { ain = 1.0; qin = 1.0; }\n")
assert s2 != s
open(os.path.join(out, "kinwave_f.c"), "w").write(s2)
