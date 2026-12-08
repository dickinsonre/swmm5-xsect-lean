# Compares two dump.c outputs value by value (exact hex floats, keyed by object name).
#   python3 compare_runs.py base.txt other.txt
import sys
def load(p): return [l.split() for l in open(p)]
def compare(a, b):
    A, B = load(a), load(b)
    if len(A) != len(B): return f"different length {len(A)} vs {len(B)}"
    nd, mx, mxrel, first = 0, 0.0, 0.0, None
    for x, y in zip(A, B):
        if x[:2] != y[:2]: return f"key mismatch {x} {y}"
        if x[2] != y[2]:
            nd += 1
            u, v = float.fromhex(x[2]), float.fromhex(y[2])
            d = abs(u - v); mx = max(mx, d)
            if max(abs(u), abs(v)) > 0: mxrel = max(mxrel, d / max(abs(u), abs(v)))
            if first is None: first = (x, y[2])
    if nd == 0: return f"bit-identical ({len(A)} values)"
    return f"{nd} of {len(A)} values differ; max abs {mx:.3e}; max rel {mxrel:.3e}; first {first}"
if __name__ == "__main__":
    print(compare(sys.argv[1], sys.argv[2]))
