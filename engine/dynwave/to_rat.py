# Turns a probe file (hex floats) into exact integer ratios for check_engine.lean.
#   python3 to_rat.py probe.txt probe.rat
import sys
MI = {1, 17, 18, 19, 20, 22, 27, 33, 34}   # integer fields of an M record
DI = {1, 14, 19, 22, 23}
SI = {1, 16, 17, 18, 19, 27, 28}             # integer fields of an S record
OI = {1}                                      # integer fields of an O record                       # integer fields of a D record
with open(sys.argv[2], "w") as out:
    for line in open(sys.argv[1]):
        f = line.split()
        ints = {"M": MI, "D": DI, "S": SI, "O": OI}[f[0]]
        r = [f[0]]
        for k, x in enumerate(f[1:], 1):
            if k in ints: r += [x, "1"]
            else:
                n, d = float.fromhex(x).as_integer_ratio(); r += [str(n), str(d)]
        out.write(" ".join(r) + "\n")
