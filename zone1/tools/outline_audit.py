"""Audit sprite outlines: Level 1's characters have a dark outline all round.
For each sheet, over the silhouette edge (opaque pixels next to transparency):
  dark   share of edge pixels that are dark (luminance < 60): the outline
  pale   share that are pale (luminance > 170): a white fringe or a missing outline
  halo   share that are pale with a dark pixel just inside: a white fringe
         left outside an existing dark line (a cut-out from a light background)
  soft   share of semi-transparent pixels in the sheet's non-empty area
Usage: python3 outline_audit.py [glob ...]   (default: every character sheet)
"""
import glob
import sys
import numpy as np
from PIL import Image

DEFAULT = ["enemies/*/*.png", "street/panda*.png", "street/thug*.png", "Mags/*.png", "Comet/*.png", "Bowman/*.png",
           "EVa/*.png", "Kyubi/*.png", "hero_reactions/**/*.png", "Level4/heroes/*.png", "Level5/heroes/*.png",
           "Level8/boss/*.png", "Menoga/**/*.png", "Breaker/**/*.png", "reactions/**/*.png", "soul_return/**/*.png",
           "bonus/**/*.png"]


def audit(path):
    a = np.asarray(Image.open(path).convert("RGBA")).astype(np.int32)
    al = a[..., 3]
    solid = al >= 128
    if solid.sum() < 50:
        return None
    pad = np.pad(solid, 1)
    up, dn, lf, rt = pad[:-2, 1:-1], pad[2:, 1:-1], pad[1:-1, :-2], pad[1:-1, 2:]
    edge = solid & ~(up & dn & lf & rt)
    lum = (a[..., 0] * 299 + a[..., 1] * 587 + a[..., 2] * 114) / 1000.0
    lp = np.pad(lum, 2, constant_values=255)
    # The pixel one step inward from each open side.
    inward = np.full(lum.shape, 255.0)
    H, W = lum.shape
    for dy, dx, open_side in ((-1, 0, ~up), (1, 0, ~dn), (0, -1, ~lf), (0, 1, ~rt)):
        inner = lp[2 - dy:2 - dy + H, 2 - dx:2 - dx + W]
        inward = np.where(open_side & edge, np.minimum(inward, inner), inward)
    n = max(1, edge.sum())
    dark = (edge & (lum < 60)).sum() / n
    pale = (edge & (lum > 170)).sum() / n
    halo = (edge & (lum > 170) & (inward < 70)).sum() / n
    soft = ((al > 0) & (al < 255)).sum() / max(1, (al > 0).sum())
    return dark, pale, halo, soft, int(edge.sum())


paths = []
for g in (sys.argv[1:] or DEFAULT):
    paths += sorted(glob.glob(g, recursive=True))
rows = []
for p in paths:
    r = audit(p)
    if r:
        rows.append((p,) + r)
rows.sort(key=lambda r: -r[2])
print("%-46s %6s %6s %6s %6s %7s" % ("sheet", "dark", "pale", "halo", "soft", "edge px"))
for p, d, pa, h, s, e in rows:
    print("%-46s %5.0f%% %5.0f%% %5.0f%% %5.1f%% %7d" % (p[:46], 100 * d, 100 * pa, 100 * h, 100 * s, e))
