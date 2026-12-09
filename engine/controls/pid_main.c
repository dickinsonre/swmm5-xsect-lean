// Runs a PID deck; prints each minute the storage depth (m) and the orifice setting.
#include <stdio.h>
#include "headers.h"
#include "swmm5.h"
int main(int argc, char** argv)
{
    double t = 0, next = 0; int n, r;
    if (swmm_open(argv[1], argv[2], argv[3])) return 1;
    n = project_findObject(NODE, "UP"); r = project_findObject(LINK, "R1");
    swmm_start(0);
    do {
        if (swmm_step(&t)) break;
        if (t >= next) { printf("%.6f %.5f %.5f\n", t * 24, Node[n].newDepth * 0.3048, Link[r].setting); next += 1.0 / 1440; }
    } while (t > 0);
    swmm_end(); swmm_close();
    return 0;
}
