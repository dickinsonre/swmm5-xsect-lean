import re,json,sys
src=open(sys.argv[1]).read()
src=re.sub(r'//[^\n]*','',src); src=re.sub(r'/\*.*?\*/','',src,flags=re.S)
tabs={}
for m in re.finditer(r'double\s+(\w+)\s*\[(\d+)\]\s*=\s*\{([^}]*)\}',src):
    vals=[v.strip() for v in m.group(3).split(',') if v.strip()]
    tabs[m.group(1)]=(int(m.group(2)),vals)
json.dump(tabs,open('tables.json','w'))
for k,(n,v) in tabs.items():
    f=[float(x) for x in v]
    inc=all(f[i]<f[i+1] for i in range(len(f)-1))
    bad=[i for i in range(len(f)-1) if not f[i]<f[i+1]]
    mx=max(f); im=f.index(mx)
    print(f"{k:22s} n={n:3d} len={len(f):3d} strictInc={inc} firstNonInc={bad[:6]} max={mx} at {im}/{len(f)-1}")
