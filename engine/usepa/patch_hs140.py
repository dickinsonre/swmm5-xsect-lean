# USEPA #140 test fix (the same change develop already has): write one double per pollutant.
import sys
s = open(sys.argv[1] + '/hotstart.c').read()
old = "                    x[0] = Subcatch[i].landFactor[k].buildup[j];\n                    fwrite(x, sizeof(double), Nobjects[POLLUT], f);"
assert s.count(old) == 1
open(sys.argv[2] + '/hotstart_140.c', 'w').write(s.replace(old, old.replace("Nobjects[POLLUT], f", "1, f")))
