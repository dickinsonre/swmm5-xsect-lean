# Copies of hotstart.c and flowrout.c (EPA SWMM v5.2.4), for an experiment on
# which unsaved states make a restart differ from a continuous run:
#   hotstart_n.c - also saves and restores each node's inflow and outflow, so
#                  the first restarted step's oldNetInflow is what it was
#   hotstart_c.c - the same, plus each conduit's q1, q2, a1, a2 and volume;
#   flowrout_c.c - initLinks keeps those conduit values after a hotstart
#                  instead of rebuilding them from the link's midpoint depth
#   Both write their extras after the stock records, as doubles.
#   python3 patch_hs_more.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
h = open(os.path.join(src, "hotstart.c")).read()
def edit(s, a, b):
    assert s.count(a) == 1, a
    return s.replace(a, b)
glob = '#include "headers.h"\n'
hn = edit(h, glob, glob + "int HS_CONDUITS = 0; double* HS_C = NULL;\n")
# write extras at the end of saveRouting
endsave = """            fwrite(&x[0], sizeof(float), 1, Fhotstart2.file);
        }
    }
}
"""
nodes_w = """    for (i = 0; i < Nobjects[NODE]; i++)
    {   double y[2] = { Node[i].inflow, Node[i].outflow };
        fwrite(y, sizeof(double), 2, Fhotstart2.file); }
"""
cond_w = """    for (i = 0; i < Nobjects[LINK]; i++) if ( Link[i].type == CONDUIT )
    {   int k = Link[i].subIndex;
        double y[5] = { Conduit[k].q1, Conduit[k].q2, Conduit[k].a1, Conduit[k].a2, Link[i].newVolume };
        fwrite(y, sizeof(double), 5, Fhotstart2.file); }
"""
endread = """            Link[i].newQual[j] = x;
        }

    }
}
"""
nodes_r = """    for (i = 0; i < Nobjects[NODE]; i++)
    {   if ( !readDouble(&Node[i].inflow, f) ) return;
        if ( !readDouble(&Node[i].outflow, f) ) return; }
"""
cond_r = """    HS_C = (double *) calloc(5 * Nobjects[LINK], sizeof(double));
    for (i = 0; i < Nobjects[LINK]; i++) if ( Link[i].type == CONDUIT )
    {   for (j = 0; j < 5; j++) if ( !readDouble(&HS_C[5*i+j], f) ) return; }
    HS_CONDUITS = 1;
"""
n = edit(hn, endsave, endsave[:-2] + nodes_w + "}\n")
n = edit(n, endread, endread[:-2] + nodes_r + "}\n")
open(os.path.join(out, "hotstart_n.c"), "w").write(n)
c = edit(hn, endsave, endsave[:-2] + nodes_w + cond_w + "}\n")
c = edit(c, endread, endread[:-2] + nodes_r + cond_r + "}\n")
open(os.path.join(out, "hotstart_c.c"), "w").write(c)
fr = open(os.path.join(src, "flowrout.c")).read()
fr = edit(fr, glob, glob + "extern int HS_CONDUITS; extern double* HS_C;\n")
a = """            Link[i].oldVolume = Link[i].newVolume;
        }
    }
}
"""
fr = edit(fr, a, """            if ( HS_CONDUITS )
            {   Conduit[k].q1 = HS_C[5*i]; Conduit[k].q2 = HS_C[5*i+1];
                Conduit[k].a1 = HS_C[5*i+2]; Conduit[k].a2 = HS_C[5*i+3];
                Link[i].newVolume = HS_C[5*i+4]; }
""" + a)
open(os.path.join(out, "flowrout_c.c"), "w").write(fr)
