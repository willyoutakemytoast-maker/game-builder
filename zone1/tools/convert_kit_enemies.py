"""Convert a level kit's enemy sheets into this game's enemy sheet set under
zone1/enemies/<id>/ (see enemy_archetypes.gd for the layouts).

Kit sheets: <kit>/enemies/<id>.png (4x3 cells: walk row, attack row, then
hit / tumble / down / defeated) and <kit>/reactions/<id>.png (4x4: burn, Rosa
burn, shock, freeze), cells W x H with the foot at (W/2, FOOT).

Usage: python3 convert_kit_enemies.py <kit_dir> <out_enemies_dir> W H FOOT id [id ...]
  Level 3 crabs:  160 112 98   (cells out 160 x 128, layout RIVAL_LAYOUT)
  Level 4 citrus: 192 160 144  (cells out 192 x 160, layout CITRUS_LAYOUT)

Output cells keep the kit width; heights and foot lines follow each sheet's
offset in the game (Sprite2D centred, offset = foot above the cell centre):
  walk 4x2, punch 4x1, burn/rosa_burn/freeze/extra 4x1: walk offset
  hurt 4x1, reactions 4x1, shock 4x1: offset (0,-54)
  lean 2x1, launch 3x2: offset (0,-64)
  rift_reach 3x2: offset (0,-72)
"""
import os
import sys
from PIL import Image

kit, out_dir = sys.argv[1], sys.argv[2]
CW, CH, FOOT = int(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5])
IDS = sys.argv[6:]
# Output cell height: the classic 128 for small kits, the kit's own for big ones.
OH = max(128, CH)
WALK_FOOT = OH // 2 + (61 if OH == 128 else 64)
GROUND_FOOT = OH // 2 + 54
LEAN_FOOT = OH // 2 + 64
RIFT_H = OH + 16
RIFT_FOOT = RIFT_H // 2 + 72


def cell(sheet, i):
    return sheet.crop((i % 4 * CW, i // 4 * CH, i % 4 * CW + CW, i // 4 * CH + CH))


def build(cells, cols, rows, cell_h, foot_y):
    out = Image.new("RGBA", (cols * CW, rows * cell_h), (0, 0, 0, 0))
    for k, c in enumerate(cells):
        x, y = k % cols * CW, k // cols * cell_h
        out.alpha_composite(c, (x, y + foot_y - FOOT))
    return out


for cid in IDS:
    main = Image.open(f"{kit}/enemies/{cid}.png").convert("RGBA")
    react = Image.open(f"{kit}/reactions/{cid}.png").convert("RGBA")
    m = lambda idx: [cell(main, i) for i in idx]
    r = lambda row: [cell(react, row * 4 + i) for i in range(4)]
    sheets = {
        "walk": build(m([0, 1, 2, 3, 0, 1, 2, 3]), 4, 2, OH, WALK_FOOT),
        # pose 0 ready (a walk frame), 1 wind-up, 2 strike, 3 follow-through
        "punch": build(m([0, 5, 6, 7]), 4, 1, OH, WALK_FOOT),
        # recoil, doubled over, kneel, prone (the rivals' order)
        "hurt": build(m([8, 8, 9, 10]), 4, 1, OH, GROUND_FOOT),
        "reactions": build(m([8, 9, 9, 10]), 4, 1, OH, GROUND_FOOT),
        "lean": build(m([8, 8]), 2, 1, OH, LEAN_FOOT),
        "launch": build(m([8, 9, 9, 10, 9, 10]), 3, 2, OH, LEAN_FOOT),
        "rift_reach": build(m([8, 9, 8, 9, 8, 9]), 3, 2, RIFT_H, RIFT_FOOT),
        "shock": build(r(2), 4, 1, OH, GROUND_FOOT),
        "burn": build(r(0), 4, 1, OH, WALK_FOOT),
        "rosa_burn": build(r(1), 4, 1, OH, WALK_FOOT),
        "freeze": build(r(3), 4, 1, OH, WALK_FOOT),
        # attack hold poses (grabs) and the defeat pose
        "extra": build(m([6, 7, 11, 10]), 4, 1, OH, WALK_FOOT),
        # the full attack row, for kinds that animate through it
        "attack": build(m([4, 5, 6, 7]), 4, 1, OH, WALK_FOOT),
    }
    os.makedirs(f"{out_dir}/{cid}", exist_ok=True)
    for k, im in sheets.items():
        im.save(f"{out_dir}/{cid}/{k}.png")
    print(cid, "->", {k: v.size for k, v in sheets.items()}["walk"])
