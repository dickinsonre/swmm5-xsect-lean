// Runs an inlet deck and prints, every routing step, the flow in the street
// conduit (link 0) and the lateral inflow the sewer node M1 receives (m3/s).
#include <stdio.h>
#include "headers.h"
#include "swmm5.h"
int main(int argc, char** argv)
{
    double t = 0; const double M3 = 0.0283168466; int m;
    if (swmm_open(argv[1], argv[2], argv[3])) return 1;
    m = project_findObject(NODE, "M1");
    swmm_start(0);
    do {
        if (swmm_step(&t)) break;
        printf("%.8f %.6f %.6f\n", t, Link[0].newFlow * M3, Node[m].newLatFlow * M3);
    } while (t > 0);
    swmm_end(); swmm_close();
    return 0;
}
