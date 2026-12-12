# USEPA #206 test fix: advance the curve number inter-event time on every
# rain-free step, also while ponded water is still infiltrating or held.
import sys
s = open(sys.argv[1] + '/infil.c').read()
old = """        if ( depth > MIN_TOTAL_DEPTH && infil->S > 0.0 )
        {
            f1 = infil->f;
            if ( f1*tstep > infil->S ) f1 = infil->S / tstep;
        }

        // --- otherwise update inter-event time
        else infil->T += tstep;"""
new = """        if ( depth > MIN_TOTAL_DEPTH && infil->S > 0.0 )
        {
            f1 = infil->f;
            if ( f1*tstep > infil->S ) f1 = infil->S / tstep;
        }

        // --- update inter-event time on every rain-free step
        infil->T += tstep;"""
assert s.count(old) == 1
open(sys.argv[2] + '/infil_206.c', 'w').write(s.replace(old, new))
