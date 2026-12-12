# USEPA #242 test fix (the issue's first suggestion): an inlet's capture node
# cannot pond, so its overflow goes back to the street only.
import sys
s = open(sys.argv[1] + '/dynwave.c').read()
old = "    canPond = (AllowPonding && Node[i].pondedArea > 0.0);\n"
assert s.count(old) == 1
s = s.replace(old, "    canPond = (AllowPonding && Node[i].pondedArea > 0.0 &&\n               Node[i].inlet != CAPTURE);\n")
open(sys.argv[2] + '/dynwave_242.c', 'w').write(s)
