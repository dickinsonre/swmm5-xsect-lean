// Runs a regulator deck and prints, every routing step, the upstream and
// downstream heads (m) and the flow in link 0 (m3/s).
#include <stdio.h>
#include "headers.h"
#include "swmm5.h"
int main(int argc, char** argv)
{
    double t = 0; const double FT = 0.3048;
    if (swmm_open(argv[1], argv[2], argv[3])) return 1;
    swmm_start(0);
    do {
        if (swmm_step(&t)) break;
        int n1 = Link[0].node1, n2 = Link[0].node2;
        printf("%.10f %.6f %.6f %.6f\n", t, (Node[n1].newDepth + Node[n1].invertElev) * FT,
               (Node[n2].newDepth + Node[n2].invertElev) * FT, Link[0].newFlow * FT * FT * FT);
    } while (t > 0);
    swmm_end(); swmm_close();
    return 0;
}
