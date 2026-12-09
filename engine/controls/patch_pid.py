# Copy of routing.c (EPA SWMM v5.2.4):
#   routing_f.c - passes the controls the time since the last rule evaluation
#                 (RULE_STEP when it is set) instead of the routing step
#   python3 patch_pid.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
s = open(os.path.join(src, "routing.c")).read()
a = "        controls_evaluate(currentDate, currentDate - StartDateTime,\n            routingStep / SECperDAY);\n"
assert s.count(a) == 1
s = s.replace(a, "        controls_evaluate(currentDate, currentDate - StartDateTime,\n            (RuleStep > 0 ? RuleStep : routingStep) / SECperDAY);\n")
open(os.path.join(out, "routing_f.c"), "w").write(s)
