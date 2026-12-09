# USEPA #160: compare SWMM 5.2.4 normalized area tables (A(y) and its inverse y(A))
# with the area found by integrating the same shape's width table W(y).
import re, sys
s = open(sys.argv[1]).read()
s = re.sub(r'//[^\n]*', '', s)
tabs = {}
for m in re.finditer(r'double\s+(\w+)\s*\[\s*\w*\s*\]\s*=\s*\{(.*?)\}', s, re.S):
    tabs[m.group(1)] = [float(x) for x in re.findall(r'[-+]?\d*\.?\d+(?:[eE][-+]?\d+)?', m.group(2))]
def cumW(W):
    n = len(W); c = [0.0]
    for i in range(1, n): c.append(c[-1] + 0.5*(W[i]+W[i-1])/(n-1))
    return [x/c[-1] for x in c]
def interp(xs, ys, x):
    for i in range(1, len(xs)):
        if x <= xs[i]:
            f = (x-xs[i-1])/(xs[i]-xs[i-1]) if xs[i] > xs[i-1] else 0
            return ys[i-1] + f*(ys[i]-ys[i-1])
    return ys[-1]
print('USEPA #160: shape tables vs area from integrating the width table (SWMM 5.2.4 xsect.dat)')
print('%-15s %-5s %s' % ('shape', 'table', 'max error, fraction of full'))
for shape, a, y, w in [('Circular','A_Circ','Y_Circ','W_Circ'), ('Egg','A_Egg','Y_Egg','W_Egg'),
    ('Horseshoe','A_Horseshoe','Y_Horseshoe','W_Horseshoe'), ('Gothic',None,'Y_Gothic','W_Gothic'),
    ('Catenary',None,'Y_Catenary','W_Catenary'), ('SemiElliptical',None,'Y_SemiEllip','W_SemiEllip'),
    ('BasketHandle','A_Baskethandle','Y_BasketHandle','W_BasketHandle'), ('SemiCircular',None,'Y_SemiCirc','W_SemiCirc'),
    ('HorizEllipse','A_HorizEllipse',None,'W_HorizEllipse'), ('VertEllipse','A_VertEllipse',None,'W_VertEllipse'),
    ('Arch','A_Arch',None,'W_Arch')]:
    W = tabs[w]; c = cumW(W); yg = [i/(len(W)-1) for i in range(len(W))]
    if a and a in tabs:
        A = tabs[a]; e = max((abs(A[j]-interp(yg, c, j/(len(A)-1))), j/(len(A)-1)) for j in range(len(A)))
        print('%-15s A(y)  %.3f at y/yFull = %.2f' % (shape, e[0], e[1]))
    if y and y in tabs:
        Y = tabs[y]; e = max((abs(Y[j]-interp(c, yg, j/(len(Y)-1))), j/(len(Y)-1)) for j in range(len(Y)))
        print('%-15s y(A)  %.3f at A/Afull = %.2f' % (shape, e[0], e[1]))
