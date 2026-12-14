// Finding 39 probe: after start-up, counts junctions whose crown is less than
// 1e-5 ft above the invert but above it (raised only by an outlet's TINY depth)
// under dynamic wave with EXTRAN surcharge.
//   frozen_probe <inp> <rpt> <out>  ->  "<n junctions> <first id>" or "-"
#include <stdio.h>
#include "headers.h"
int swmm_open(const char*, const char*, const char*); int swmm_start(int);
int swmm_end(void); int swmm_close(void);
int main(int argc, char* argv[])
{
    int i, n = 0; const char* first = "";
    if ( argc < 4 ) return 1;
    if ( swmm_open(argv[1], argv[2], argv[3]) || swmm_start(0) ) { printf("error\n"); return 0; }
    if ( RouteModel == DW && SurchargeMethod == EXTRAN )
        for ( i = 0; i < Nobjects[NODE]; i++ )
        {
            double yc = Node[i].crownElev - Node[i].invertElev;
            if ( Node[i].type == JUNCTION && yc > 0.0 && yc < 1.0e-5 ) { if (!n) first = Node[i].ID; n++; }
        }
    if ( n ) printf("%d %s\n", n, first); else printf("-\n");
    swmm_end(); swmm_close(); return 0;
}
