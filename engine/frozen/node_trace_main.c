// Prints a node's state after chosen routing steps: depth, inflow, outflow,
// full depth, crown depth and degree.
//   node_trace <inp> <rpt> <out> <node id> <every n steps> <max steps>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "headers.h"
int  swmm_open(const char*, const char*, const char*);
int  swmm_start(int); int swmm_step(double*); int swmm_end(void); int swmm_close(void);
int main(int argc, char* argv[])
{
    int i, j = -1, n = 0, every, nmax; double t = 0.0;
    if ( argc < 7 ) return 1;
    every = atoi(argv[5]); nmax = atoi(argv[6]);
    if ( swmm_open(argv[1], argv[2], argv[3]) || swmm_start(0) ) { printf("error\n"); return 1; }
    for ( i = 0; i < Nobjects[NODE]; i++ ) if ( strcmp(Node[i].ID, argv[4]) == 0 ) j = i;
    if ( j < 0 ) { printf("no node\n"); return 1; }
    printf("node %s: type %d invert %.3f fullDepth %.3f crown-invert %.3f degree %d initDepth %.3f\n",
        Node[j].ID, Node[j].type, Node[j].invertElev, Node[j].fullDepth,
        Node[j].crownElev - Node[j].invertElev, Node[j].degree, Node[j].initDepth);
    while ( n < nmax )
    {
        swmm_step(&t); n++;
        if ( t == 0.0 ) break;
        if ( n % every == 0 )
            printf("step %5d t %.4f d  depth %.4f  inflow %.4f  outflow %.4f  newVolume %.2f\n",
                n, t, Node[j].newDepth, Node[j].inflow, Node[j].outflow, Node[j].newVolume);
    }
    swmm_end(); swmm_close(); return 0;
}
