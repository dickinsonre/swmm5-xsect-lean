# USEPA #144 test fix: a custom horizontal or vertical ellipse's full area and
# hydraulic radius from both axes. Both reduce to the old formulas when the
# major axis is 1.5636 times the minor one, the proportion of the standard sizes.
import sys
s = open(sys.argv[1] + '/xsect.c').read()
for minor in ("yFull", "wMax"):
    old = (f"            xsect->aFull = 1.2692 * xsect->{minor} * xsect->{minor};\n"
           f"            xsect->rFull = 0.3061 * xsect->{minor};\n")
    new = ("            xsect->aFull = 0.8117 * xsect->yFull * xsect->wMax;\n"
           "            xsect->rFull = 0.2448 * sqrt(xsect->yFull * xsect->wMax);\n")
    assert s.count(old) == 1
    s = s.replace(old, new)
open(sys.argv[2] + '/xsect_144.c', 'w').write(s)
