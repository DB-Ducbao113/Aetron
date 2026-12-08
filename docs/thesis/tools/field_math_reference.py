
"""Analytic reference cases for the thesis; does not execute Dart or phone sensors."""
import json
from math import sin, cos, pi, sqrt, isclose
from statistics import variance

def check(actual, expected):
    assert isclose(actual, expected, rel_tol=1e-12, abs_tol=1e-12), (actual, expected)
    return actual

out = {}
for name, theta, expected in (("north", 0, (10, 23)), ("east", pi/2, (13, 20))):
    x = (10 + 2*sin(theta)*1.5, 20 + 2*cos(theta)*1.5)
    out[name] = [check(a,b) for a,b in zip(x,expected)]
out["nis"] = [check(d*d/25, q) for d,q in ((5,1),(15,9),(20,16))]
out["inflated_accuracy_m"] = 3*sqrt(9/5.991)
out["walking_m_100_steps"] = [check(100*1.75*k, d) for k,d in ((.415,72.625),(.413,72.275))]
out["running_m_per_step"] = check(1.75*(0.3210564550962659*3+0.7252540911327735)-1.680950042382748,1.273791006355001600)
out["nis_correlated"] = check((6*6*25-2*6*4*5+4*4*16)/(16*25-5*5),916/375)
out["magnetic_sample_variance"] = check(variance([40,44]*5),40/9)
print(json.dumps({"scope":"independent analytical reference only; Dart execution pending","results":out},indent=2))
