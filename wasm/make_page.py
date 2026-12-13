# Re-embed the two .wasm builds in swmm524-stock-vs-fixed.html (run after build.sh).
import base64, re
p = 'swmm524-stock-vs-fixed.html'; s = open(p).read()
b = lambda f: base64.b64encode(open(f, 'rb').read()).decode()
s = re.sub(r'const W0="[^"]*", W1="[^"]*";', lambda m: f'const W0="{b("swmm524_stock.wasm")}", W1="{b("swmm524_fixed.wasm")}";', s)
open(p, 'w').write(s)
