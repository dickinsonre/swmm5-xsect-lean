# Copy of dynwave.c (EPA SWMM v5.2.4):
#   dynwave_f.c - finding 6's sharing rule: a pump never takes more than the
#                 water left at its wet well after the outflows already
#                 assigned there in this trial (inflow + stored volume / dt
#                 - outflow so far). First come, first served: conserving,
#                 still order dependent (see Stage4.lean for the proportional rule).
#   python3 patch_pumps.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
s = open(os.path.join(src, "dynwave.c")).read()
def edit(s, a, b):
    assert s.count(a) == 1, a
    return s.replace(a, b)
s = edit(s, "    if ( Node[j].type == STORAGE ) return node_getMaxOutflow(j, q, dt); \n",
  "    if ( Node[j].type == STORAGE )\n"
  "        return MIN(node_getMaxOutflow(j, q, dt),\n"
  "                   MAX(0.0, Node[j].inflow + Node[j].oldVolume / dt - Node[j].outflow));\n")
s = edit(s, "         if ( y <= 0.0 ) return Node[j].inflow;\n",
            "         if ( y <= 0.0 ) return MAX(0.0, Node[j].inflow - Node[j].outflow);\n")
open(os.path.join(out, "dynwave_f.c"), "w").write(s)

# dynwave_p.c - the proportional rule proved in Lean (shareTwo_ok, extended to
#               n pumps): every pump's curve flow is found first; where the
#               pumps on one wet well ask for more than the water there
#               (inflow - conduit outflow + stored water / dt, where a junction's
#               stored water is its depth x surface area, as getModPumpFlow
#               uses), each gets the
#               same fraction of its request. No pump sees another's flow, so
#               the result does not depend on the order of the [PUMPS] lines.
#               A pump bypassed in this trial keeps its flow, which is taken
#               off the water available to the others.
p = open(os.path.join(src, "dynwave.c")).read()
a = """    // --- find new flows for all dummy conduits, pumps & regulators
    for ( i = 0; i < Nobjects[LINK]; i++)
    {
        if ( !isTrueConduit(i) )
        {
            if ( !Link[i].bypassed ) findNonConduitFlow(i, dt);
            updateNodeFlows(i);
        }
    }
"""
b = """    // --- pumps first: proportional sharing of each wet well's water
    {
        static double* demand = NULL; static double* fixed = NULL; static int nAlloc = 0;
        int j; double avail;
        if ( nAlloc < Nobjects[NODE] )
        {   demand = (double *) realloc(demand, Nobjects[NODE] * sizeof(double));
            fixed = (double *) realloc(fixed, Nobjects[NODE] * sizeof(double));
            nAlloc = Nobjects[NODE]; }
        for ( j = 0; j < Nobjects[NODE]; j++ ) { demand[j] = 0.0; fixed[j] = 0.0; }
        for ( i = 0; i < Nobjects[LINK]; i++ ) if ( Link[i].type == PUMP )
        {   if ( Link[i].bypassed ) { fixed[Link[i].node1] += Link[i].newFlow; continue; }
            Link[i].dqdh = 0.0;
            Link[i].newFlow = MAX(0.0, link_getInflow(i));
            demand[Link[i].node1] += Link[i].newFlow; }
        for ( i = 0; i < Nobjects[LINK]; i++ ) if ( Link[i].type == PUMP && !Link[i].bypassed )
        {   j = Link[i].node1;
            avail = ( Node[j].type == STORAGE ? Node[j].oldVolume
                      : Node[j].oldDepth * Xnode[j].newSurfArea ) / dt;
            avail = MAX(0.0, Node[j].inflow + avail - Node[j].outflow - fixed[j]);
            if ( demand[j] > avail && demand[j] > 0.0 )
                Link[i].newFlow *= avail / demand[j];
            findNonConduitSurfArea(i); }
        for ( i = 0; i < Nobjects[LINK]; i++ ) if ( Link[i].type == PUMP ) updateNodeFlows(i);
    }

    // --- then dummy conduits & regulators
    for ( i = 0; i < Nobjects[LINK]; i++)
    {
        if ( !isTrueConduit(i) && Link[i].type != PUMP )
        {
            if ( !Link[i].bypassed ) findNonConduitFlow(i, dt);
            updateNodeFlows(i);
        }
    }
"""
assert p.count(a) == 1
p = p.replace(a, b)
open(os.path.join(out, "dynwave_p.c"), "w").write(p)
