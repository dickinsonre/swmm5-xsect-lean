# V-notch weir test deck (SI: CMS, m). Same layout as reg_model.py's weir: an
# upstream storage fills through a V-notch weir into a downstream storage held
# above the crest; a rule sets the weir to a given opening from the start.
#   python3 vnotch_model.py <out.inp> setting [tailwater_above_crest_m]
import sys
sys.path.insert(0, __import__("os").path.dirname(__file__))
import reg_model
def make(path, setting, tw=0.15):
    reg_model.make(path, "WEIR", tw, "NO")
    s = open(path).read()
    s = s.replace("R1  UP  DN  TRANSVERSE  0.5  1.84  NO  0  0  NO", "R1  UP  DN  V-NOTCH  0.5  1.38  NO  0  0  NO")
    s = s.replace("R1  RECT_OPEN  0.4  1.0  0  0", "R1  TRIANGULAR  0.4  0.8  0  0")
    s = s.replace("[REPORT]", f"[CONTROLS]\nRULE OPENING\nIF SIMULATION TIME > 0\nTHEN WEIR R1 SETTING = {setting}\n\n[REPORT]")
    open(path, "w").write(s)
if __name__ == "__main__":
    a = sys.argv
    make(a[1], float(a[2]), float(a[3]) if len(a) > 3 else 0.15)
