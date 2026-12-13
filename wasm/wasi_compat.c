#include <stdio.h>
#include <string.h>
#include <fcntl.h>
#include <unistd.h>
#include "wasi_compat.h"
int mkstemp(char *tmpl)
{
    static unsigned n = 0;
    size_t L = strlen(tmpl);
    if (L < 6) return -1;
    snprintf(tmpl + L - 6, 7, "%06u", ++n);
    return open(tmpl, O_RDWR | O_CREAT | O_TRUNC, 0600);
}
char *realpath(const char *path, char *resolved)
{
    if (path[0] == '/') strcpy(resolved, path);
    else { strcpy(resolved, "/"); strcat(resolved, path); }
    return resolved;
}
// WASI's ctime() traps (no local time zone support). Write the same 26-character
// layout in UTC from first principles.
char *swmm_wasi_ctime(const time_t *t)
{
    static char buf[32];
    static const char *wd[] = {"Thu","Fri","Sat","Sun","Mon","Tue","Wed"};
    static const char *mo[] = {"Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"};
    long long s = (long long)*t, days = s / 86400, r = s % 86400;
    long long z = days + 719468, era = (z >= 0 ? z : z - 146096) / 146097;
    unsigned doe = (unsigned)(z - era * 146097);
    unsigned yoe = (doe - doe/1460 + doe/36524 - doe/146096) / 365;
    long long y = (long long)yoe + era * 400;
    unsigned doy = doe - (365*yoe + yoe/4 - yoe/100);
    unsigned mp = (5*doy + 2)/153, d = doy - (153*mp + 2)/5 + 1, m = mp < 10 ? mp + 3 : mp - 9;
    if (m <= 2) y++;
    snprintf(buf, sizeof buf, "%s %s %2u %02d:%02d:%02d %lld\n", wd[days % 7], mo[m - 1], d,
             (int)(r / 3600), (int)(r % 3600 / 60), (int)(r % 60), y);
    return buf;
}
