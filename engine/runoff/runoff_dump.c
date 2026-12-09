// Runs a model and prints every subcatchment's runoff at every runoff/routing
// step as an exact hex float, keyed by name (sorted).
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "swmm5.h"
typedef struct { char name[64]; int idx; } Obj;
static int cmp(const void* a, const void* b) { return strcmp(((Obj*)a)->name, ((Obj*)b)->name); }
int main(int argc, char** argv)
{
    int n, i; double t = 0; long step = 0; Obj* S;
    if (swmm_open(argv[1], argv[2], argv[3])) return 1;
    swmm_start(0);
    n = swmm_getCount(swmm_SUBCATCH); S = calloc(n, sizeof(Obj));
    for (i = 0; i < n; i++) { swmm_getName(swmm_SUBCATCH, i, S[i].name, 63); S[i].idx = i; }
    qsort(S, n, sizeof(Obj), cmp);
    do {
        if (swmm_step(&t)) break;
        printf("S %ld %a\n", ++step, t);
        for (i = 0; i < n; i++) printf("R %s %a\n", S[i].name, swmm_getValue(swmm_SUBCATCH_RUNOFF, S[i].idx));
    } while (t > 0);
    swmm_end(); swmm_close();
    return 0;
}
