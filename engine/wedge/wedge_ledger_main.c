// Finding 40 ledger: per routing step, total stored water (conduits + nodes),
// the flow into the outfall, the outfall depth, and whether each conduit's
// oldVolume equals its newVolume from the step before.
//   wedge_ledger <inp> <rpt> <out> <print every n steps>
#include <stdio.h>
#include <stdlib.h>
#include "headers.h"
int swmm_open(const char*, const char*, const char*); int swmm_start(int);
int swmm_step(double*); int swmm_end(void); int swmm_close(void);
int main(int argc, char* argv[])
{
    int i, n = 0, every, mism = 0, out = -1; double t = 0.0, s, sPrev, qSum = 0.0, *vPrev;
    double dt, tPrev = 0.0;
    if ( argc < 5 ) return 1;
    every = atoi(argv[4]);
    if ( swmm_open(argv[1], argv[2], argv[3]) || swmm_start(0) ) return 1;
    for ( i = 0; i < Nobjects[NODE]; i++ ) if ( Node[i].type == OUTFALL ) out = i;
    vPrev = calloc(Nobjects[LINK], sizeof(double));
    sPrev = 0.0;
    for ( i = 0; i < Nobjects[LINK]; i++ ) { vPrev[i] = Link[i].newVolume; sPrev += Link[i].newVolume; }
    for ( i = 0; i < Nobjects[NODE]; i++ ) sPrev += Node[i].newVolume;
    printf("start stored %.3f m3\n", sPrev * 0.0283168);
    for (;;)
    {
        swmm_step(&t); if ( t == 0.0 ) break; n++;
        dt = (t - tPrev) * 86400.0; tPrev = t;
        s = 0.0;
        for ( i = 0; i < Nobjects[LINK]; i++ )
        {   if ( Link[i].oldVolume != vPrev[i] ) mism++;
            vPrev[i] = Link[i].newVolume; s += Link[i].newVolume; }
        for ( i = 0; i < Nobjects[NODE]; i++ ) s += Node[i].newVolume;
        qSum += Node[out].inflow * dt;
        if ( n % every == 0 )
            printf("t %6.0f s  stored %8.3f m3  change %+8.4f  outfall inflow x dt %+8.4f  outfall depth %.3f m  cum. out %8.3f\n",
                t * 86400.0, s * 0.0283168, (s - sPrev) * 0.0283168, Node[out].inflow * dt * 0.0283168,
                Node[out].newDepth * 0.3048, qSum * 0.0283168);
        sPrev = s;
    }
    printf("steps %d, steps where a conduit's oldVolume != its previous newVolume: %d\n", n, mism);
    swmm_end(); swmm_close(); return 0;
}
