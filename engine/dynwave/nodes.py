# Variants of the test grid for the node checks: storage units (one closed,
# with a surcharge depth), ponding, and the three outfall types.   python3 nodes.py
import gen
def variant(src, dst, pond=False, storage=False, outfall="FREE", slot=False):
    gen.make(src, slot=slot)
    t = open(src).read()
    if pond:
        t = t.replace("ALLOW_PONDING NO", "ALLOW_PONDING YES")
        for n in ("J11", "J12", "J22", "J02"):
            t = __import__("re").sub(rf"^({n}\s+\S+\s+6\s+0\s+0\s+)0$", r"\g<1>300", t, flags=__import__("re").M)
    if storage:
        lines = t.split("\n"); out = []; sto = []
        for l in lines:
            f = l.split()
            if f and f[0] in ("J21", "J13", "J31") and len(f) == 6:
                sur = "1.5" if f[0] == "J13" else "0"
                sto.append(f"{f[0]}  {f[1]}  6  0  FUNCTIONAL  0  0  60  {sur}  0")
                continue
            out.append(l)
        t = "\n".join(out).replace("[OUTFALLS]", "[STORAGE]\n" + "\n".join(sto) + "\n\n[OUTFALLS]")
    if outfall != "FREE":
        import re
        m = re.search(r"^O1\s+(\S+)\s+FREE\s+NO", t, re.M)
        elev = float(m.group(1))
        new = f"O1  {elev:.3f}  FIXED  {elev + 0.8:.3f}  NO" if outfall == "FIXED" else f"O1  {elev:.3f}  NORMAL  NO"
        t = t[:m.start()] + new + t[m.end():]
    open(dst, "w").write(t)
if __name__ == "__main__":
    variant("tmp.inp", "node_store_pond.inp", pond=True, storage=True)
    variant("tmp.inp", "node_fixed.inp", outfall="FIXED", storage=True)
    variant("tmp.inp", "node_normal.inp", outfall="NORMAL", pond=True)
    variant("tmp.inp", "node_store_slot.inp", storage=True, pond=True, slot=True)
