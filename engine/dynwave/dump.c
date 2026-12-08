// Runs a SWMM 5.2.4 model and prints every node depth and link flow at every
// routing step as an exact hex float, keyed by object name.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "swmm5.h"
typedef struct { char name[64]; int idx; } Obj;
static int cmp(const void* a, const void* b) { return strcmp(((Obj*)a)->name, ((Obj*)b)->name); }
int main(int argc, char** argv)
{
    int nN, nL, i, err; double t = 0; long step = 0;
    Obj *N, *L;
    if ((err = swmm_open(argv[1], argv[2], argv[3]))) { printf("open error %d\n", err); return 1; }
    if ((err = swmm_start(0))) { printf("start error %d\n", err); return 1; }
    nN = swmm_getCount(swmm_NODE); nL = swmm_getCount(swmm_LINK);
    N = calloc(nN, sizeof(Obj)); L = calloc(nL, sizeof(Obj));
    for (i = 0; i < nN; i++) { swmm_getName(swmm_NODE, i, N[i].name, 63); N[i].idx = i; }
    for (i = 0; i < nL; i++) { swmm_getName(swmm_LINK, i, L[i].name, 63); L[i].idx = i; }
    qsort(N, nN, sizeof(Obj), cmp); qsort(L, nL, sizeof(Obj), cmp);
    do {
        if ((err = swmm_step(&t))) break;
        step++;
        printf("S %ld %a\n", step, t);
        for (i = 0; i < nN; i++) printf("N %s %a\n", N[i].name, swmm_getValue(swmm_NODE_DEPTH, N[i].idx));
        for (i = 0; i < nL; i++) printf("L %s %a\n", L[i].name, swmm_getValue(swmm_LINK_FLOW, L[i].idx));
    } while (t > 0);
    swmm_end(); swmm_close();
    return 0;
}
