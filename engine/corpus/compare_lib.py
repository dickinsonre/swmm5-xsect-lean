# rpt() and outdiff() shared by compare.py and stream_pass.py
import os, re, sys
import sys, os, re, glob
def rpt(path):
    t = open(path, errors="replace").read()
    def grab(section, label):
        m = re.search(section + r".*?" + label + r"\s*\.+\s*(-?[\d.]+|nan|-nan)", t, re.S)
        return m.group(1) if m else ""
    return {"route": grab("Flow Routing Continuity", r"Continuity Error \(%\)"),
            "runoff": grab("Runoff Quantity Continuity", r"Continuity Error \(%\)"),
            "flood": grab("Flow Routing Continuity", "Flooding Loss"),
            "outflow": grab("Flow Routing Continuity", "External Outflow")}
def outdiff(a, b):
    try:
        A, B = Out(a), Out(b)
    except Exception as e:
        return ("", "")
    if A.nper != B.nper: return ("nper", "")
    worst = (0.0, ""); rel = 0.0
    for kind, var in (("node", 0), ("link", 0), ("subcatch", 4)):
        for n in A.names[kind]:
            sa = A.series(kind, n, var); sb = B.series(kind, n, var)
            peak = max(abs(x) for x in sa) or 1.0
            for x, y in zip(sa, sb):
                d = abs(x - y)
                if d > worst[0]: worst = (d, f"{kind} {n}")
                if d / peak > rel: rel = d / peak
    return (f"{worst[0]:.4g} ({worst[1]})", f"{100*rel:.2f}")
