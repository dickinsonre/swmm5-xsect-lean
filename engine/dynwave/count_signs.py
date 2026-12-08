# Writes copies of dwflow.c and dynwave.c (EPA SWMM tag v5.2.4) that count, over
# EVERY call, the signs the Bounds.lean theorems are about.
#   python3 count_signs.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
def patch(name, edits):
    s = open(os.path.join(src, name)).read()
    for a, b in edits:
        assert s.count(a) == 1, (name, a)
        s = s.replace(a, b)
    open(os.path.join(out, name.replace(".c", "_c.c")), "w").write(s)
patch("dwflow.c", [
  ('static const  double MAXVELOCITY =  50.;     // max. allowable velocity (ft/sec)',
   'static const  double MAXVELOCITY =  50.;     // max. allowable velocity (ft/sec)\n'
   'long C_calls = 0, C_wet = 0, C_negdqdh = 0, C_rwtd_nonpos = 0; double C_mindenom = 1e300, C_mindqdh = 1e300;\n'),
  ('        Link[j].dqdh  = GRAVITY * dt * aMid / length * barrels;\n',
   '        Link[j].dqdh  = GRAVITY * dt * aMid / length * barrels;\n'
   '        C_calls++; if (Link[j].dqdh < 0) C_negdqdh++; if (Link[j].dqdh < C_mindqdh) C_mindqdh = Link[j].dqdh;\n'),
  ('    else dq1 = dt * Conduit[k].roughFactor / pow(rWtd, 1.33333) * fabs(v);\n',
   '    else dq1 = dt * Conduit[k].roughFactor / pow(rWtd, 1.33333) * fabs(v);\n    if (rWtd <= 0.0) C_rwtd_nonpos++;\n'),
  ('    Link[j].dqdh = 1.0 / denom  * GRAVITY * dt * aWtd / length * barrels;\n',
   '    Link[j].dqdh = 1.0 / denom  * GRAVITY * dt * aWtd / length * barrels;\n'
   '    C_calls++; C_wet++; if (denom < C_mindenom) C_mindenom = denom;\n'
   '    if (Link[j].dqdh < 0) C_negdqdh++; if (Link[j].dqdh < C_mindqdh) C_mindqdh = Link[j].dqdh;\n'),
])
patch("dynwave.c", [
  ('static int     Steps;                  // number of Picard iterations\n',
   'static int     Steps;                  // number of Picard iterations\n'
   'long C_sur = 0, C_negsum = 0, C_negden = 0, C_wrongway = 0;\n'),
  ('        if ( denom == 0.0 ) dy = 0.0;\n        else dy = corr * dQ / denom;\n',
   '        if ( denom == 0.0 ) dy = 0.0;\n        else dy = corr * dQ / denom;\n'
   '        C_sur++; if (Xnode[i].sumdqdh < 0) C_negsum++; if (denom < 0) C_negden++;\n'
   '        if (dQ * dy < 0) C_wrongway++;\n'),
])
