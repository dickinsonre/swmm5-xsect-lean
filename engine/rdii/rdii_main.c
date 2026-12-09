// Runs a model, recording RDII steps (rdii_p.c) to the probe file if given,
// and prints the flow routing totals (m3) and continuity error.
#include <stdio.h>
#include "headers.h"
#include "swmm5.h"
extern TRoutingTotals FlowTotals;
extern FILE* RDPROBE;
int main(int argc, char** argv)
{
    double t = 0; const double M3 = 0.0283168466;
    if (argc > 4) RDPROBE = fopen(argv[4], "w");
    if (swmm_open(argv[1], argv[2], argv[3])) return 1;
    swmm_start(0);
    do { if (swmm_step(&t)) break; } while (t > 0);
    swmm_end();
    printf("RDII inflow %.6f m3, external inflow %.6f, DWF %.6f, outflow %.6f, flooding %.6f, storage %.6f -> %.6f, continuity error %.4f %%\n",
        FlowTotals.iiInflow * M3, FlowTotals.exInflow * M3, FlowTotals.dwInflow * M3, FlowTotals.outflow * M3,
        FlowTotals.flooding * M3, FlowTotals.initStorage * M3, FlowTotals.finalStorage * M3, FlowTotals.pctError);
    swmm_close();
    if (RDPROBE) fclose(RDPROBE);
    return 0;
}
