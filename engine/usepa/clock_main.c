// #236 probe: the routing clock after the last step against the duration.
//   clock <inp> <rpt> <out>
#include <stdio.h>
#include "headers.h"
#include "swmm5.h"
int main(int c, char** v){ double t = 0, last = 0; long n = 0;
  if (swmm_open(v[1], v[2], v[3])) return 1; swmm_start(0);
  do { if (swmm_step(&t)) break; if (t > 0) { n++; last = NewRoutingTime - OldRoutingTime; } } while (t > 0);
  printf("steps %ld, final routing time %.9f ms, duration %.9f ms, last interval %.9g ms\n", n, NewRoutingTime, TotalDuration, last);
  swmm_end(); swmm_close(); return 0; }
