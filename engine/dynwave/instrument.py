# Writes instrumented copies of dwflow.c and dynwave.c (EPA SWMM tag v5.2.4) that record
# the inputs and outputs of dwflow_findConduitFlow and setNodeDepth as hex floats.
#   python3 instrument.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
def patch(name, edits):
    s = open(os.path.join(src, name)).read()
    for a, b in edits:
        assert s.count(a) == 1, (name, a)
        s = s.replace(a, b)
    open(os.path.join(out, name.replace(".c", "_p.c")), "w").write(s)

dump = ('if (p_dump) fprintf(PROBE, "M %d %a %a %a %a %a %a %a %a %a %a %a %a %a %a %a %d %d %d %d %a %d %a %a %a %a %d %a %a %a %a %a %d %d %a %a %a %a\\n",\n'
        '        steps, dt, length, barrels, qOld, qLast, aOld, p_h1, p_h2, p_y1, xsect->yFull, a1, a2, p_aMid, r1, rMid,\n'
        '        p_fc0, (int)isFull, (int)!xsect_isOpen(xsect->type), (int)InertDamping, Conduit[k].roughFactor,\n'
        '        (int)(NormalFlowLtd != NEITHER), Node[n1].newDepth, Node[n2].newDepth, p_fr, p_pow, p_napp, p_qB,\n'
        '        Conduit[k].q1, Link[j].dqdh, Conduit[k].a1, Link[j].newFlow, (int)Link[j].flowClass,\n'
        '        (int)Conduit[k].hasLosses, Link[j].cLossInlet, Link[j].cLossOutlet, Link[j].cLossAvg, yMid);\n')
patch("dwflow.c", [
  ('static const  double MAXVELOCITY =  50.;     // max. allowable velocity (ft/sec)',
   'static const  double MAXVELOCITY =  50.;     // max. allowable velocity (ft/sec)\n#include <stdio.h>\nFILE* PROBE = NULL; static long PCALL = 0;\n'),
  ('    char   isClosed = FALSE;           // TRUE if conduit closed\n',
   '    char   isClosed = FALSE;           // TRUE if conduit closed\n    int p_fc0 = 0, p_napp = 0, p_dump = 0; double p_h1=0,p_h2=0,p_y1=0,p_fr=0,p_pow=1,p_qB=0,p_aMid=0;\n'),
  ('    // --- set new flow to zero if conduit is dry or if flap gate is closed\n',
   '    p_dump = (PROBE && (++PCALL % 53 == 0) && !isClosed && xsect->culvertCode == 0 && xsect->type != FORCE_MAIN\n'
   '              && Link[j].qLimit <= 0.0 && !Link[j].hasFlapGate);\n'
   '    p_fc0 = Link[j].flowClass; p_h1 = h1; p_h2 = h2; p_y1 = y1; p_aMid = aMid;\n'
   '    // --- set new flow to zero if conduit is dry or if flap gate is closed\n'),
  ('        Link[j].newFlow = 0.0;\n        return;\n', '        Link[j].newFlow = 0.0;\n        ' + dump + '        return;\n'),
  ('    else dq1 = dt * Conduit[k].roughFactor / pow(rWtd, 1.33333) * fabs(v);\n',
   '    else dq1 = dt * Conduit[k].roughFactor / pow(rWtd, 1.33333) * fabs(v);\n    p_fr = Link[j].froude; p_pow = pow(rWtd, 1.33333);\n'),
  ('            q = checkNormalFlow(j, q, y1, y2, a1, r1);\n    }\n',
   '            { q = checkNormalFlow(j, q, y1, y2, a1, r1); p_napp = 1; }\n    }\n    p_qB = q;\n'),
  ('    Link[j].newFlow = q * barrels;\n}', '    Link[j].newFlow = q * barrels;\n    ' + dump + '}'),
])
patch("node.c", [
  ('void outfall_setOutletDepth(int j, double yNorm, double yCrit, double z)\n//',
   'extern FILE* PROBE;\n'
   'static void outfall_setOutletDepth_orig(int j, double yNorm, double yCrit, double z);\n'
   'void outfall_setOutletDepth(int j, double yNorm, double yCrit, double z)\n'
   '{\n'
   '    static long OCALL = 0; int i = Node[j].subIndex; int t = Outfall[i].type;\n'
   '    double stage = (t == FIXED_OUTFALL) ? Outfall[i].fixedStage : 0.0;\n'
   '    outfall_setOutletDepth_orig(j, yNorm, yCrit, z);\n'
   '    if (PROBE && (t == FREE_OUTFALL || t == NORMAL_OUTFALL || t == FIXED_OUTFALL) && (++OCALL % 7 == 0))\n'
   '        fprintf(PROBE, "O %d %a %a %a %a %a %a\\n", t == FREE_OUTFALL ? 0 : t == NORMAL_OUTFALL ? 1 : 2,\n'
   '                yNorm, yCrit, z, stage, Node[j].invertElev, Node[j].newDepth);\n'
   '}\n'
   'static void outfall_setOutletDepth_orig(int j, double yNorm, double yCrit, double z)\n//'),
])
patch("dynwave.c", [
  ('static int     Steps;                  // number of Picard iterations\n',
   'static int     Steps;                  // number of Picard iterations\n#include <stdio.h>\nextern FILE* PROBE; static long NCALL = 0;\n'),
  ('    double  f;                         // relative surcharge depth\n',
   '    double  f;                         // relative surcharge depth\n    double p_ns = Xnode[i].newSurfArea, p_e = 0.0, p_osa = Xnode[i].oldSurfArea; int p_dump;\n'),
  ('                      Xnode[i].sumdqdh) * exp(-15.0 * f);\n',
   '                      Xnode[i].sumdqdh) * exp(-15.0 * f);\n            p_e = exp(-15.0 * f);\n'),
  ('    // --- save new depth for node\n    Node[i].newDepth = yNew;\n',
   '    // --- save new depth for node\n    Node[i].newDepth = yNew;\n'
   '    p_dump = (PROBE && (++NCALL % 29 == 0) && Node[i].type == JUNCTION && !canPond);\n'
   '    if (p_dump) fprintf(PROBE, "D %d %a %a %a %a %a %a %a %a %a %a %a %a %d %a %a %a %a %d %a %a %d %d\\n",\n'
   '        Steps, dt, yOld, yLast, Node[i].inflow, Node[i].outflow, Node[i].oldNetInflow, p_ns, MinSurfArea,\n'
   '        yCrown, Node[i].fullDepth, Node[i].surDepth, HeadTol, (int)isSurcharged, p_e,\n'
   '        yNew, Node[i].overflow, Xnode[i].oldSurfArea, (int)!(fabs(yLast - yNew) > HeadTol),\n'
   '        Xnode[i].sumdqdh, p_osa, (int)(Node[i].degree < 0), (int)(SurchargeMethod == SLOT));\n'
   '    if (PROBE && (NCALL % 13 == 0)) fprintf(PROBE, "S %d %a %a %a %a %a %a %a %a %a %a %a %a %a %a %d %d %d %d %a %a %a %a %a %a %a %d %d\\n",\n'
   '        Steps, dt, yOld, yLast, Node[i].inflow, Node[i].outflow, Node[i].oldNetInflow, p_ns, MinSurfArea,\n'
   '        yCrown, Node[i].fullDepth, Node[i].surDepth, HeadTol, Xnode[i].sumdqdh, p_osa,\n'
   '        (int)(Node[i].degree < 0), (int)(SurchargeMethod == SLOT), (int)(Node[i].type == STORAGE), canPond,\n'
   '        Node[i].oldVolume, Node[i].fullVolume, p_e, yNew, Node[i].overflow, Xnode[i].oldSurfArea,\n'
   '        Node[i].newVolume, isSurcharged, (int)!(fabs(yLast - yNew) > HeadTol));\n'),
])
