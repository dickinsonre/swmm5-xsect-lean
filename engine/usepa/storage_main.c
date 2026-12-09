// #227 probe: for every storage node, depth -> volume -> depth round trip
// through node_getVolume and node_getDepth at 20 depths; prints the worst error.
//   stor <inp> <rpt> <out>
#include <stdio.h>
#include <math.h>
#include "headers.h"
#include "swmm5.h"
int main(int c, char** v){ int j, i;
  if (swmm_open(v[1], v[2], v[3])) return 1; swmm_start(0);
  for (j = 0; j < Nobjects[NODE]; j++) if (Node[j].type == STORAGE) {
    double worst = 0, at = 0;
    for (i = 1; i <= 20; i++) { double y = Node[j].fullDepth * i / 20.0;
      double vol = node_getVolume(j, y), y2 = node_getDepth(j, vol);
      if (fabs(y2 - y) > worst) { worst = fabs(y2 - y); at = y; } }
    printf("storage %s (node index %d, storage index %d): worst depth round-trip error %.6g m at depth %.3g m\n",
      Node[j].ID, j, Node[j].subIndex, worst * UCF(LENGTH), at * UCF(LENGTH)); }
  swmm_end(); swmm_close(); return 0; }
