# Copies of dwflow.c and flowrout.c (EPA SWMM v5.2.4) for finding 38:
#   dwflow_s.c   - adds dwflow_getStartVolume(j): a conduit's volume booked the way
#                  dwflow_execute books it (the mean of the end areas at the end
#                  depths set by the node heads, slot included under SLOT, times
#                  the conduit length and barrels).
#   flowrout_s.c - initLinks uses it under dynamic wave for conduits started from
#                  node depths (q0 = 0). Stock books the area at the mean depth,
#                  capped at the crown, so the first step finds water it never
#                  booked: a sloped pipe's wedge, and any slot above the crown.
#   python3 patch_start.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
d = open(os.path.join(src, "dwflow.c")).read()
d += """
//=============================================================================

double dwflow_getStartVolume(int j)
//
//  Input:   j = link index
//  Output:  returns starting volume of a conduit (ft3)
//  Purpose: books a conduit's starting volume the way dwflow_execute books its
//           volume, so the first routing step finds no water it did not book.
//
{
    int    k = Link[j].subIndex;
    int    n1 = Link[j].node1, n2 = Link[j].node2;
    TXsect* xsect = &Link[j].xsect;
    double z1 = Node[n1].invertElev + Link[j].offset1;
    double z2 = Node[n2].invertElev + Link[j].offset2;
    double y1 = MAX(Node[n1].newDepth + Node[n1].invertElev - z1, FUDGE);
    double y2 = MAX(Node[n2].newDepth + Node[n2].invertElev - z2, FUDGE);
    double a1, a2;
    if ( SurchargeMethod != SLOT )
    {
        y1 = MIN(y1, xsect->yFull);
        y2 = MIN(y2, xsect->yFull);
    }
    a1 = getArea(xsect, y1, getSlotWidth(xsect, y1));
    a2 = getArea(xsect, y2, getSlotWidth(xsect, y2));
    return 0.5 * (a1 + a2) * link_getLength(j) * Conduit[k].barrels;
}
"""
open(os.path.join(out, "dwflow_s.c"), "w").write(d)
f = open(os.path.join(src, "flowrout.c")).read()
a = """            // --- compute initial volume from area
            {
                Link[i].newVolume = Conduit[k].a1 * link_getLength(i) *
                                    Conduit[k].barrels;
            }"""
b = """            // --- compute initial volume from area
            //     (under dynamic wave, as dwflow_execute will book it)
            if ( routingModel == DW && Link[i].q0 == 0.0 )
                Link[i].newVolume = dwflow_getStartVolume(i);
            else
            {
                Link[i].newVolume = Conduit[k].a1 * link_getLength(i) *
                                    Conduit[k].barrels;
            }"""
assert f.count(a) == 1
f = f.replace(a, b)
a2 = "static void   initLinks(int routingModel);"
assert f.count(a2) == 1
f = f.replace(a2, a2 + "\ndouble        dwflow_getStartVolume(int j);")
open(os.path.join(out, "flowrout_s.c"), "w").write(f)
