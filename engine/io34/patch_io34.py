# Copy of controls.c (EPA SWMM v5.2.4) with Caleb Buahin's IO-34 fix
# (HydroCouple swmm-code-review, OpenSWMM_Code_Review_2026/4-io/IO-34, written
# for 5.3.0 and 6.0.0) ported to 5.2.4:
#   controls_io34.c - addAction rejects a negative numeric pump setting
#                     (ERROR 211, as it already does for regulators outside
#                     0..1), and updateActionValue keeps every action value
#                     >= 0, and <= 1 for a link that is not a pump, as
#                     getPIDSetting already does.
#   python3 patch_io34.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
s = open(os.path.join(src, "controls.c")).read()
a = """            err = setActionSetting(tok, nToks, &curve, &tseries,
                                   &attrib, values);
            if ( err > 0 ) return err;
        }
        else return error_setInpError(ERR_KEYWORD, tok[3]);"""
b = """            err = setActionSetting(tok, nToks, &curve, &tseries,
                                   &attrib, values);
            if ( err > 0 ) return err;
            if ( attrib == r_SETTING && values[0] < 0.0 )
                return error_setInpError(ERR_NUMBER, tok[5]);
        }
        else return error_setInpError(ERR_KEYWORD, tok[3]);"""
assert s.count(a) == 1
s = s.replace(a, b)
a2 = """        a->value = getPIDSetting(a, dt);
    }
}"""
b2 = """        a->value = getPIDSetting(a, dt);
    }

    // --- keep a curve or time series setting within its feasible
    //     range, as getPIDSetting() does (IO-34)
    if ( a->value < 0.0 ) a->value = 0.0;
    if ( Link[a->link].type != PUMP && a->value > 1.0 ) a->value = 1.0;
}"""
assert s.count(a2) == 1
s = s.replace(a2, b2)
open(os.path.join(out, "controls_io34.c"), "w").write(s)
