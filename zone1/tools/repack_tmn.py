"""Repack the Level 7 (TMN) enemy sheets into the kit layout that
convert_kit_enemies.py reads.

TMN <id>_actions.png: 4 x 7 cells of 192 x 160 (foot at y 144, facing left):
  row 1 walk x4 | row 2 prepare, tell, strike, recovery | row 3 head hit,
  gut hit, airborne, down | row 4 sit, kneel, rise, startled | row 5 fire x4 |
  row 6 green fire x4 | row 7 flash, skeleton, flash, skeleton + lightning
Kit layout: enemies/<id>.png 4 x 3 (walk, attack, hit / tumble / down /
defeated) and reactions/<id>.png 4 x 4 (burn, Rosa burn, shock, freeze).
TMN has no freeze art, so the freeze row is made here from the startled
pose, recoloured to ice with a frosted rim that glints from frame to frame.

Usage: python3 repack_tmn.py <horde_dir> <out_kit_dir> [--cell W H] id [id ...]
  Level 7 TMN:          cells 192 x 160 (default), foot 144
  Level 6 Boneyard cast: --cell 224 160, foot 150
"""
import os
import sys
from PIL import Image

W, H = 192, 160
src, out = sys.argv[1], sys.argv[2]
ids = sys.argv[3:]
if ids and ids[0] == "--cell":
    W, H = int(ids[1]), int(ids[2])
    ids = ids[3:]
ICE = [(16, 40, 72), (40, 96, 150), (92, 170, 220), (170, 228, 250), (236, 252, 255)]


def cell(sheet, i):
    return sheet.crop((i % 4 * W, i // 4 * H, i % 4 * W + W, i // 4 * H + H))


def grid(cells, cols, rows):
    im = Image.new("RGBA", (cols * W, rows * H), (0, 0, 0, 0))
    for k, c in enumerate(cells):
        im.alpha_composite(c, (k % cols * W, k // cols * H))
    return im


def frozen(pose, phase):
    px = pose.load()
    ice = Image.new("RGBA", pose.size, (0, 0, 0, 0))
    q = ice.load()
    for y in range(H):
        for x in range(W):
            r, g, b, a = px[x, y]
            if a < 40:
                continue
            lum = (r * 3 + g * 6 + b) / 2550.0
            k = min(4, int(lum * 4.6) + 1)
            # A slow glint band sweeps down the body over the four frames.
            if (x + y + phase * 23) % 46 < 3 and k < 4:
                k += 1
            q[x, y] = ICE[k] + (255,)
    # Frosted rim: light pixels on the outside edge.
    rim = Image.new("RGBA", pose.size, (0, 0, 0, 0))
    rp = rim.load()
    for y in range(1, H - 1):
        for x in range(1, W - 1):
            if q[x, y][3]:
                continue
            if q[x - 1, y][3] or q[x + 1, y][3] or q[x, y - 1][3] or q[x, y + 1][3]:
                if (x * 7 + y * 3 + phase) % 5:
                    rp[x, y] = (214, 246, 255, 230)
    rim.alpha_composite(ice)
    return rim


for cid in ids:
    act = Image.open(f"{src}/{cid}_actions.png").convert("RGBA")
    c = [cell(act, i) for i in range(28)]
    main = grid(c[0:4] + c[4:8] + [c[8], c[10], c[11], c[11]], 4, 3)
    react = grid(c[16:20] + c[20:24] + c[24:28] + [frozen(c[15], p) for p in range(4)], 4, 4)
    os.makedirs(f"{out}/enemies", exist_ok=True)
    os.makedirs(f"{out}/reactions", exist_ok=True)
    main.save(f"{out}/enemies/{cid}.png")
    react.save(f"{out}/reactions/{cid}.png")
    print(cid, main.size, react.size)
