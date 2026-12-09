# Minimal reader for the EPA SWMM 5 binary output file (.out), version 5.2.
#   from swmmout import Out;  o = Out(path);  o.names['node'], o.series('node', name, var)
# Variables (index): subcatch 0 rain, 1 snow, 2 evap, 3 infil, 4 runoff, 5 gw flow,
# 6 gw elev, 7 soil moisture, 8+ pollutants; node 0 depth, 1 head, 2 volume,
# 3 lateral inflow, 4 total inflow, 5 flooding, 6+ pollutants; link 0 flow,
# 1 depth, 2 velocity, 3 volume, 4 capacity, 5+ pollutants.
import struct
class Out:
    def __init__(self, path):
        b = open(path, "rb").read()
        self.b = b
        idpos, inpos, outpos, self.nper, self.err, magic = struct.unpack("<6i", b[-24:])
        assert magic == 516114522
        _, self.version, self.units, ns, nn, nl, npol = struct.unpack("<7i", b[:28])
        p = idpos
        def name():
            nonlocal p
            n = struct.unpack("<i", b[p:p+4])[0]; s = b[p+4:p+4+n].decode(); p += 4 + n; return s
        self.names = {"subcatch": [name() for _ in range(ns)], "node": [name() for _ in range(nn)],
                      "link": [name() for _ in range(nl)], "pollut": [name() for _ in range(npol)]}
        p = inpos
        def ints(k):
            nonlocal p
            v = struct.unpack(f"<{k}i", b[p:p+4*k]); p += 4 * k; return v
        n = ints(1)[0]; ints(n); p += 4 * n * ns
        n = ints(1)[0]; ints(n); p += 4 * n * nn
        n = ints(1)[0]; ints(n); p += 4 * n * nl
        self.nv = {}
        for k in ("subcatch", "node", "link", "sys"):
            n = ints(1)[0]; ints(n); self.nv[k] = n
        self.start = struct.unpack("<d", b[p:p+8])[0]; self.step = struct.unpack("<i", b[p+8:p+12])[0]
        self.outpos = outpos
        self.count = {"subcatch": ns, "node": nn, "link": nl}
        self.rec = 8 + 4 * (ns * self.nv["subcatch"] + nn * self.nv["node"] + nl * self.nv["link"] + self.nv["sys"])
    def value(self, period, kind, name, var):
        off = self.outpos + period * self.rec + 8
        if kind in ("node", "link"): off += 4 * self.count["subcatch"] * self.nv["subcatch"]
        if kind == "link": off += 4 * self.count["node"] * self.nv["node"]
        i = self.names[kind].index(name)
        return struct.unpack("<f", self.b[off + 4 * (i * self.nv[kind] + var): off + 4 * (i * self.nv[kind] + var) + 4])[0]
    def date(self, period):
        return struct.unpack("<d", self.b[self.outpos + period * self.rec: self.outpos + period * self.rec + 8])[0]
    def series(self, kind, name, var):
        return [self.value(k, kind, name, var) for k in range(self.nper)]
