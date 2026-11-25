#include <stdio.h>
#include "headers.h"
/* Calls the real 5.2.4 engine's xsect functions (compiled from xsect.c). */
int main(void){
  TXsect x; double p[4]={1.0,0,0,0};   /* 1 ft egg */
  if(!xsect_setParams(&x, EGGSHAPED, p, 1.0)){puts("setParams failed");return 1;}
  printf("aFull %.10f sFull %.10f sMax %.10f\n", x.aFull, x.sFull, x.sMax);
  double al[]={0.004,0.0040755,0.00407557354,0.0040755736,0.004076,0.005,0.006,0.007,0.02};
  for(int i=0;i<9;i++){double a=al[i]*x.aFull; printf("A/Afull %.10f  S/Sfull %.12e\n", al[i], xsect_getSofA(&x,a)/x.sFull);}
  /* RECT_TRIANG yFull=1, wMax=2, yBot=1.5 */
  double q[4]={1.0,2.0,1.5,0}; TXsect r;
  int ok=xsect_setParams(&r, RECT_TRIANG, q, 1.0);
  printf("rect_triang ok=%d aFull %.6f  getAofY(yFull) %.6f  wMax %.3f getWofY(yFull) %.6f\n", ok, r.aFull, xsect_getAofY(&r,1.0), r.wMax, xsect_getWofY(&r,1.0));
  return 0;
}
