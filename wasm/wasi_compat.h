// WASI has no mkstemp() or realpath(); SWMM uses them only for scratch-file names
// and to turn relative paths absolute. These stand-ins are enough for a sandboxed run.
#ifndef WASI_COMPAT_H
#define WASI_COMPAT_H
int mkstemp(char *tmpl);
char *realpath(const char *path, char *resolved);

#include <time.h>
char *swmm_wasi_ctime(const time_t *t);
#define ctime(t) swmm_wasi_ctime(t)
#endif
