# Test fix: a hotstart restores the groundwater flow into gw->oldFlow only;
# the first groundwater step then copies newFlow (still 0) over it, so the
# node's groundwater inflow ramps up from zero over the first runoff step.
# Restore newFlow as well.
import sys
s = open(sys.argv[1] + '/gwater.c').read()
old = "    gw->oldFlow = x[2];\n"
assert s.count(old) == 1
open(sys.argv[2] + '/gwater_hs.c', 'w').write(s.replace(old, old + "    gw->newFlow = x[2];\n"))
