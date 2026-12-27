"""Give a character sheet Level 1's clean black outline.

Three repairs, all on the silhouette edge:
  1. hard alpha: semi-transparent pixels become fully opaque or fully clear
     (soft edges glow pale on a dark floor);
  2. fringe: a pale or grey edge pixel that is lighter than the pixel just
     inside it (a cut-out leftover from a light background) becomes outline
     black; repeated --passes times for fringes two pixels thick;
  3. missing outline: where a pale body part touches the outside with no dark
     line (white clothes, hair), one black pixel is added just outside it.
Bright saturated pixels (green whips, fire, magic glows) are left alone, and
nothing is drawn across a cell's border.

Usage: python3 fix_outline.py in.png out.png [--cols C --rows R] [--passes N]
       [--no-add] [--dry]   (prints how many pixels each repair changed)
"""
import argparse
import numpy as np
from PIL import Image

ap = argparse.ArgumentParser()
ap.add_argument("src")
ap.add_argument("dst")
ap.add_argument("--cols", type=int, default=0)
ap.add_argument("--rows", type=int, default=0)
ap.add_argument("--passes", type=int, default=2)
ap.add_argument("--no-add", action="store_true")
ap.add_argument("--dry", action="store_true")
ap.add_argument("--keep-alpha", action="store_true", help="leave transparency as it is (art whose exact bounds gameplay measures)")
ap.add_argument("--full", action="store_true", help="outline the whole silhouette, not only pale parts (art drawn with no outline)")
args = ap.parse_args()

INK = np.array([10, 8, 12, 255], np.int32)
a = np.asarray(Image.open(args.src).convert("RGBA")).astype(np.int32).copy()
H, W = a.shape[:2]
soft = ((a[..., 3] > 0) & (a[..., 3] < 255)).sum()
orig_alpha = a[..., 3].copy()
a[..., 3] = np.where(a[..., 3] >= 128, 255, 0)
hidden = a[..., 3] == 0
keep_rgb = a[..., :3].copy()

# Cell borders: never grow an outline across one.
border = np.zeros((H, W), bool)
if args.cols and args.rows:
    cw, ch = W // args.cols, H // args.rows
    for i in range(1, args.cols):
        border[:, i * cw - 1:i * cw + 1] = True
    for j in range(1, args.rows):
        border[j * ch - 1:j * ch + 1, :] = True
border[0, :] = border[-1, :] = True
border[:, 0] = border[:, -1] = True


def lum_sat(img):
    rgb = img[..., :3].astype(np.float32)
    mx, mn = rgb.max(-1), rgb.min(-1)
    lum = rgb[..., 0] * 0.299 + rgb[..., 1] * 0.587 + rgb[..., 2] * 0.114
    sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1), 0)
    return lum, sat, mx


fringe_total = 0
for _ in range(args.passes):
    solid = a[..., 3] == 255
    lum, sat, mx = lum_sat(a)
    glow = (sat > 0.45) & (mx > 150)
    pad = np.pad(solid, 1)
    opens = [(~pad[:-2, 1:-1], 1, 0), (~pad[2:, 1:-1], -1, 0), (~pad[1:-1, :-2], 0, 1), (~pad[1:-1, 2:], 0, -1)]
    edge = solid & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])
    lp = np.pad(lum, 1, constant_values=0)
    inner = np.full(lum.shape, 999.0, np.float32)
    for open_side, dy, dx in opens:
        # the pixel one step inward, opposite the open side
        nb = lp[1 + dy:1 + dy + H, 1 + dx:1 + dx + W]
        inner = np.where(open_side & edge, np.minimum(inner, nb), inner)
    inner = np.where(inner > 998.0, lum, inner)
    fringe = edge & ~glow & (sat < 0.35) & (lum > 90) & (lum - inner > 45)
    n = int(fringe.sum())
    if n == 0:
        break
    fringe_total += n
    a[fringe] = INK

added = 0
if not args.no_add:
    solid = a[..., 3] == 255
    lum, sat, mx = lum_sat(a)
    glow = (sat > 0.45) & (mx > 150)
    pale = solid & ((lum > 60) if args.full else (lum > 150)) & ~glow
    pad = np.pad(pale, 1)
    near_pale = pad[:-2, 1:-1] | pad[2:, 1:-1] | pad[1:-1, :-2] | pad[1:-1, 2:]
    grow = ~solid & near_pale & ~border
    added = int(grow.sum())
    a[grow] = INK

if args.keep_alpha:
    a[..., 3] = np.where(a[..., 3] == 255, np.maximum(orig_alpha, np.where(orig_alpha >= 128, 255, 0)), orig_alpha)
    a[..., :3] = np.where(hidden[..., None], keep_rgb, a[..., :3])
else:
    a[hidden] = 0
print("%s: soft alpha %d, fringe %d, outline added %d" % (args.src, soft, fringe_total, added))
if not args.dry:
    Image.fromarray(a.astype(np.uint8), "RGBA").save(args.dst)
