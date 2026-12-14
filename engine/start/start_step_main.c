// Finding 38 check: books each conduit's starting volume (Link.newVolume after
// swmm_start) and its volume after the first routing step, and prints the totals
// and the conduit with the largest change.
//   start_step <inp> <rpt> <out>
#include <stdio.h>
#include <math.h>
#include "headers.h"
int main(int argc, char* argv[])
{
    int i, jMax = -1; double t = 0.0, v0 = 0.0, v1 = 0.0, dMax = 0.0, *s;
    if ( argc < 4 ) return 1;
    if ( swmm_open(argv[1], argv[2], argv[3]) || swmm_start(0) ) { printf("error\n"); return 1; }
    s = (double *) calloc(Nobjects[LINK], sizeof(double));
    for ( i = 0; i < Nobjects[LINK]; i++ ) if ( Link[i].type == CONDUIT ) { s[i] = Link[i].newVolume; v0 += s[i]; }
    swmm_step(&t);
    for ( i = 0; i < Nobjects[LINK]; i++ ) if ( Link[i].type == CONDUIT )
    {   v1 += Link[i].newVolume;
        if ( fabs(Link[i].newVolume - s[i]) > dMax ) { dMax = fabs(Link[i].newVolume - s[i]); jMax = i; } }
    printf("start %.1f  after step 1 %.1f ft3", v0, v1);
    if ( jMax >= 0 ) printf("  | largest: %s %.1f -> %.1f", Link[jMax].ID, s[jMax], Link[jMax].newVolume);
    printf("\n"); swmm_end(); swmm_close(); return 0;
}
