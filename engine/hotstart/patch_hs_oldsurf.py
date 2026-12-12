# Experiment (not a fix): carry dynwave's Xnode[].oldSurfArea across a restart
# through a side file. HSX_OUT=<file> writes it when routing closes;
# HSX_IN=<file> loads it when dynamic wave routing starts.
import sys
s = open(sys.argv[1] + '/dynwave.c').read()
a = "        Xnode[i].oldSurfArea = 0.0;\n        Node[i].crownElev = Node[i].invertElev;\n    }\n"
assert s.count(a) == 1
s = s.replace(a, a + """    { char *fn = getenv("HSX_IN"); FILE *fx;
      if ( fn && (fx = fopen(fn, "rb")) ) {
        for (i = 0; i < Nobjects[NODE]; i++) if ( fread(&Xnode[i].oldSurfArea, sizeof(double), 1, fx) != 1 ) break;
        fclose(fx); } }
""")
b = "{\n    FREE(Xnode);\n}"
assert s.count(b) == 1
s = s.replace(b, """{
    { char *fn = getenv("HSX_OUT"); FILE *fx; int i;
      if ( fn && Xnode && (fx = fopen(fn, "wb")) ) {
        for (i = 0; i < Nobjects[NODE]; i++) fwrite(&Xnode[i].oldSurfArea, sizeof(double), 1, fx);
        fclose(fx); } }
    FREE(Xnode);
}""")
if '#include <stdlib.h>' not in s: s = '#include <stdlib.h>\n' + s
open(sys.argv[2] + '/dynwave_x.c', 'w').write(s)
