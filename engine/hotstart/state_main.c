// Prints the full routing state in doubles after each of the first N routing
// steps that end at or after time T0 (decimal days from start). Used to find
// the first quantity a hotstart restart gets wrong.
//   state <inp> <rpt> <out> <skip_days> <nsteps>
#include <stdio.h>
#include <stdlib.h>
#include "swmm5.h"
#include "headers.h"
int main(int argc, char** argv)
{
    double t = 0, skip = atof(argv[4]); int n = atoi(argv[5]), k = 0, i;
    if (swmm_open(argv[1], argv[2], argv[3])) return 1;
    swmm_start(0);
    do {
        if (swmm_step(&t)) break;
        if (t < skip - 1e-9) continue;
        k++;
        printf("t=%.8f\n", t - skip);
        for (i = 0; i < Nobjects[NODE]; i++)
            printf(" N %-5s d %.10f v %.6f in %.8f out %.8f lat %.8f ovf %.8f\n", Node[i].ID, Node[i].newDepth,
                   Node[i].newVolume, Node[i].inflow, Node[i].outflow, Node[i].newLatFlow, Node[i].overflow);
        for (i = 0; i < Nobjects[LINK]; i++)
            printf(" L %-5s q %.10f d %.10f v %.6f set %.4f dqdh %.8f fc %d\n", Link[i].ID, Link[i].newFlow, Link[i].newDepth,
                   Link[i].newVolume, Link[i].setting, Link[i].dqdh, Link[i].flowClass);
    } while (t > 0 && k < n);
    swmm_end(); swmm_close();
    return 0;
}
