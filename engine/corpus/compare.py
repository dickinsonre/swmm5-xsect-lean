# For every model the stock engine ran, and every fix engine: is the .out
# byte-identical to stock? If not, how far do the report's continuity
# errors, flooding and outflow move, and what is the largest change in any
# node depth, link flow or subcatchment runoff at any report period (absolute, and relative to
# that variable's largest stock value over the network)?
#   python3 compare.py <work_dir> <corpus_list_ids> > table.tsv
import sys, os, re, glob
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "common"))
from swmmout import Out
W = sys.argv[1]
ids = dict(l.rstrip("\n").split("|", 1) for l in open(os.path.join(W, "ids.txt")))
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
print("id\tmodel\tfix\tidentical\troute_stock\troute_fix\trunoff_stock\trunoff_fix\tflood_stock\tflood_fix\tout_stock\tout_fix\tmax_abs_change\tmax_rel_change_pct")
for d in sorted(glob.glob(os.path.join(W, "r", "*")), key=lambda p: int(os.path.basename(p))):
    i = os.path.basename(d)
    if open(os.path.join(d, "stock.rc")).read().strip() != "0": continue
    BASE = sys.argv[2] if len(sys.argv) > 2 else "stock"      # reference engine
    PAT = sys.argv[3] if len(sys.argv) > 3 else "f*"          # engines to compare with it
    if not os.path.exists(os.path.join(d, BASE + ".rpt")) or open(os.path.join(d, BASE + ".rc")).read().strip() != "0": continue
    st = rpt(os.path.join(d, BASE + ".rpt")); so = open(os.path.join(d, BASE + ".out"), "rb").read()
    for f in sorted(glob.glob(os.path.join(d, PAT + ".out"))):
        fix = os.path.basename(f)[:-4]
        rc = open(f[:-4] + ".rc").read().strip()
        same = open(f, "rb").read() == so
        if same:
            print(f"{i}\t{ids[i]}\t{fix}\tyes\t" + "\t" * 9); continue
        fr = rpt(f[:-4] + ".rpt"); a, r = outdiff(os.path.join(d, BASE + ".out"), f)
        print(f"{i}\t{ids[i]}\t{fix}\tno (rc {rc})\t{st['route']}\t{fr['route']}\t{st['runoff']}\t{fr['runoff']}\t{st['flood']}\t{fr['flood']}\t{st['outflow']}\t{fr['outflow']}\t{a}\t{r}")
