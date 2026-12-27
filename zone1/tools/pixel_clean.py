"""Bring a backdrop (or a scenery layer) closer to Level 1's pixel-art finish.

Level 1's art has single-size pixels, flat colour clusters instead of smooth
gradients, and hard 1-pixel dark outlines. This pass, in order:
  1. --destretch: undo a non-integer nearest-neighbour stretch (Level 7's art
     was blown up ~1.53x, so pixels came out 1 and 2 wide): drop each column /
     row that repeats the one before it, then resample the recovered picture
     back to the original size.
  2. sharpen the transitions (unsharp mask);
  3. reduce to a limited palette with no dithering (flat clusters, no ramps);
  4. outline: the darker pixel of each strong edge is darkened into a 1-pixel
     line, as in Level 1;
  5. alpha is made hard (0 or 255); outlines also run round opaque shapes.
The size is unchanged. Originals are kept by the caller.

Usage: python3 pixel_clean.py in.png out.png [--colors N] [--edge T]
       [--strength S] [--destretch] [--outline-alpha]
"""
import argparse
import numpy as np
from PIL import Image, ImageFilter

ap = argparse.ArgumentParser()
ap.add_argument("src")
ap.add_argument("dst")
ap.add_argument("--colors", type=int, default=96)
ap.add_argument("--edge", type=float, default=46.0)
ap.add_argument("--strength", type=float, default=0.5)
ap.add_argument("--sharpen", type=int, default=140)
ap.add_argument("--destretch", action="store_true")
ap.add_argument("--outline-alpha", action="store_true")
ap.add_argument("--despeckle", type=int, default=3, help="mode filter size after the palette (0 = off)")
ap.add_argument("--palette-from", default="", help="use the colours of this (already cleaned) image, so a layer matches what it's drawn over")
ap.add_argument("--save-palette", default="", help="also save the palette as a small PNG for --palette-from")
ap.add_argument("--method", default="mediancut", choices=["mediancut", "octree"], help="octree keeps small bright areas (neon) better")
ap.add_argument("--guard", type=float, default=0.0, help="keep a pixel's own colour when the palette moves it further than this (protects neon and small lights)")
ap.add_argument("--sample", action="store_true", help="with --chunky: shrink by picking real pixels, not averaging (keeps thin bright details like neon)")
ap.add_argument("--chunky", action="store_true", help="with --destretch: even 2 x 2 pixels instead of a smooth resample")
args = ap.parse_args()

im = Image.open(args.src).convert("RGBA")
W, H = im.size


def dedupe(a, axis):
    keep = [0]
    for i in range(1, a.shape[axis]):
        cur = a[i] if axis == 0 else a[:, i]
        prev = a[keep[-1]] if axis == 0 else a[:, keep[-1]]
        if not np.array_equal(cur, prev):
            keep.append(i)
    return a[keep] if axis == 0 else a[:, keep]


def stretch_width(a):
    # The narrowest source width whose centre-sampled nearest stretch explains
    # every repeated column exactly (Level 7: 1672 -> 2560).
    n = a.shape[1]
    dup = np.array([False] + [np.array_equal(a[:, x], a[:, x - 1]) for x in range(1, n)])
    idx = np.arange(1, n)
    for s in range(int(n * 0.5), n):
        pred = np.zeros(n, bool)
        pred[1:] = np.floor((idx + 0.5) * s / n) == np.floor((idx - 0.5) * s / n)
        if not (pred & ~dup).any() and not (~pred & dup).any():
            return s, pred
    return n, np.zeros(n, bool)


if args.destretch:
    # Only the exact horizontal stretch is undone (dropping columns that merely
    # happen to match would shift the picture); rows are left as they are and
    # the resample below evens them out.
    a = np.asarray(im)
    sw, pred = stretch_width(a)
    src = Image.fromarray(np.ascontiguousarray(a[:, ~pred]), "RGBA")
    print("destretch: recovered %dx%d from %dx%d" % (src.width, src.height, W, H))
    if args.chunky:
        # Every pixel 2 x 2: shrink the recovered art to half size, then double it.
        # Clean at half size (one art pixel each) and double at the very end.
        im = src.resize((W // 2, H // 2), Image.NEAREST if args.sample else Image.LANCZOS)
    else:
        im = src.resize((W, H), Image.LANCZOS)

rgb = im.convert("RGB")
alpha = np.asarray(im)[..., 3]
rgb = rgb.filter(ImageFilter.UnsharpMask(radius=1.4, percent=args.sharpen, threshold=2))

# Limited palette, no dithering: smooth ramps become flat clusters.
if args.palette_from:
    ref = Image.open(args.palette_from).convert("RGB").quantize(colors=args.colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    pal = rgb.quantize(palette=ref, dither=Image.Dither.NONE)
else:
    meth = Image.Quantize.FASTOCTREE if args.method == "octree" else Image.Quantize.MEDIANCUT
    pal = rgb.quantize(colors=args.colors, method=meth, dither=Image.Dither.NONE)
if args.save_palette:
    sw = Image.new("P", (args.colors, 1))
    sw.putpalette(pal.getpalette())
    sw.putdata(list(range(args.colors)))
    sw.convert("RGB").save(args.save_palette)
if args.despeckle > 1:
    # Lone pixels of another colour go: clusters as in hand-made pixel art.
    pal = pal.convert("RGB").filter(ImageFilter.ModeFilter(args.despeckle))
q = np.asarray(pal.convert("RGB")).astype(np.float32)
if args.guard > 0.0:
    orig = np.asarray(rgb).astype(np.float32)
    far = np.sqrt(((orig - q) ** 2).sum(-1)) > args.guard
    q[far] = orig[far]
    print("guard: kept %.2f%% of pixels' own colours" % (100.0 * far.mean()))

# Outlines: darken the darker side of each strong luminance edge.
lum = q[..., 0] * 0.299 + q[..., 1] * 0.587 + q[..., 2] * 0.114
solid = alpha >= 128
dark_side = np.zeros(lum.shape, bool)
for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
    nb = np.roll(np.roll(lum, dy, 0), dx, 1)
    dark_side |= (nb - lum) > args.edge
if args.outline_alpha:
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        nb = np.roll(np.roll(solid, dy, 0), dx, 1)
        dark_side |= solid & ~nb
dark_side &= solid
k = 1.0 - args.strength
out = q.copy()
out[dark_side] *= k
# A touch of the outline colour Level 1 uses (deep purple-black), not grey.
out[dark_side] += np.array([14, 6, 22], np.float32) * args.strength
out = np.clip(out, 0, 255).astype(np.uint8)
a_out = np.where(solid, 255, 0).astype(np.uint8)
res = Image.fromarray(np.dstack([out, a_out]), "RGBA")
if res.size != (W, H):
    res = res.resize((W, H), Image.NEAREST)
res.save(args.dst)
print("cleaned %s -> %s (%d colours, %.1f%% outlined)" % (args.src, args.dst, args.colors, 100.0 * dark_side.mean()))
