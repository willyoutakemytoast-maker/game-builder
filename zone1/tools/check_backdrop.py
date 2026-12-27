"""Check a new zone backdrop against the Level 1 style targets (see the
"Club Tartarus background art brief" doc: How each new backdrop is checked).

Usage: python3 check_backdrop.py backdrop.png [more.png ...]
Prints PASS / FAIL per check; exits 1 if any backdrop fails.
"""
import sys
import numpy as np
from PIL import Image, ImageFilter


def measure(path):
    im = Image.open(path)
    out = []
    out.append(("size 2560 x 496", im.size == (2560, 496), "%dx%d" % im.size))
    rgba = im.convert("RGBA")
    out.append(("no transparency", np.asarray(rgba)[..., 3].min() == 255, ""))
    a = np.asarray(rgba.convert("RGB")).astype(np.int32)
    # Even grid: in a stretched picture about half the columns repeat the one before.
    cols = np.array([np.array_equal(a[:, x], a[:, x - 1]) for x in range(1, a.shape[1])]).mean()
    rows = np.array([np.array_equal(a[y], a[y - 1]) for y in range(1, a.shape[0])]).mean()
    out.append(("even pixel grid", cols < 0.1 and rows < 0.1, "repeated cols %.0f%%, rows %.0f%%" % (100 * cols, 100 * rows)))
    top = rgba.convert("RGB").crop((0, 0, 2560, 330))
    g = np.asarray(top.convert("L")).astype(np.int16)
    d = np.abs(g[:, 1:] - g[:, :-1])
    hard = (d >= 40).sum() / max(1, ((d >= 8) & (d < 40)).sum())
    out.append(("hard edges >= 0.20", hard >= 0.20, "%.2f" % hard))
    hsv = np.asarray(top.convert("HSV")).astype(float)
    dark = (hsv[..., 2] < 40).mean()
    out.append(("outline/shadow 15-45%", 0.15 <= dark <= 0.45, "%.0f%%" % (100 * dark)))
    e = np.asarray(top.convert("L").filter(ImageFilter.FIND_EDGES)).astype(float)
    edges = (e > 40).mean()
    out.append(("detail >= 0.15", edges >= 0.15, "%.3f" % edges))
    return out


bad = False
for p in sys.argv[1:]:
    print(p)
    for name, ok, val in measure(p):
        bad |= not ok
        print("  %-22s %s  %s" % (name, "PASS" if ok else "FAIL", val))
sys.exit(1 if bad else 0)
