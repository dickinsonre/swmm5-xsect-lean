#include <stdio.h>
#include "headers.h"
/* Calls OpenSWMM's legacy engine (src/legacy/engine/xsect.c, commit 03becde) directly. */
static void shape(const char* name, int type) {
  TXsect x; double p[4] = {1.0, 0, 0, 0};
  if (!xsect_setParams(&x, type, p, 1.0)) { printf("%s setParams failed\n", name); return; }
  printf("%-14s aFull %.6f  sFull %.6f  sMax/sFull %.5f\n", name, x.aFull, x.sFull, x.sMax / x.sFull);
  double al[] = {0.94, 0.96, 0.97, 0.98, 0.99, 1.0};
  printf("   S/Sfull at A/Afull:");
  for (int i = 0; i < 6; i++) printf("  %.2f->%.5f", al[i], xsect_getSofA(&x, al[i] * x.aFull) / x.sFull);
  printf("\n   A/Afull returned by xsect_getAofS at S/Sfull:");
  double ps[] = {0.99, 1.0, 1.000001, 1.02, 1.05, 1.057, 1.06, x.sMax / x.sFull};
  for (int i = 0; i < 8; i++) printf("  %.6f->%.5f", ps[i], xsect_getAofS(&x, ps[i] * x.sFull) / x.aFull);
  printf("\n");
}
int main(void) {
  shape("CIRCULAR", CIRCULAR); shape("EGGSHAPED", EGGSHAPED); shape("HORSESHOE", HORSESHOE); shape("GOTHIC", GOTHIC);
  shape("CATENARY", CATENARY); shape("SEMIELLIPTICAL", SEMIELLIPTICAL); shape("BASKETHANDLE", BASKETHANDLE); shape("SEMICIRCULAR", SEMICIRCULAR);
  return 0;
}
