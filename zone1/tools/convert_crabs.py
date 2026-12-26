"""Convert the Crimson Coast crab sheets (Level3/enemies + Level3/reactions,
160x112 cells, foot pivot (80,98)) into the game's enemy sheet set under
zone1/enemies/<id>/. Every sheet keeps 160-px-wide cells (the reaction code
takes cell size from texture size / frame count) and puts the foot where that
sheet's offset expects it:

  walk 4x2, punch 4x1             160x128, foot y 125 (offset -61)
  hurt 4x1, reactions 4x1, shock  160x128, foot y 118 (offset -54)
  lean 2x1, launch 3x2            160x128, foot y 128 (offset -64)
  rift_reach 3x2                  160x144, foot y 144 (offset -72)
  burn, rosa_burn, freeze 4x1     160x128, foot y 125 (drawn at walk offset)

Crab frames (main sheet): 0-3 scuttle, 4-7 attack, 8 hit, 9 tumble,
10 grounded, 11 defeat. Reaction sheet rows: burn, Rosa burn, shock, freeze.
"""
import sys
from PIL import Image

src_dir, dst_dir = sys.argv[1], sys.argv[2]
IDS = ["red_snapper", "blue_shell", "sand_creeper", "coconut", "fiddler", "ghost"]
CW, CH, FOOT = 160, 112, 98


def cell(sheet, i):
    return sheet.crop((i % 4 * CW, i // 4 * CH, i % 4 * CW + CW, i // 4 * CH + CH))


def build(cells, cols, rows, cell_h, foot_y):
    out = Image.new("RGBA", (cols * CW, rows * cell_h), (0, 0, 0, 0))
    for k, c in enumerate(cells):
        x, y = k % cols * CW, k // cols * cell_h
        out.alpha_composite(c, (x, y + foot_y - FOOT))
    return out


for cid in IDS:
    main = Image.open(f"{src_dir}/enemies/{cid}.png").convert("RGBA")
    react = Image.open(f"{src_dir}/reactions/{cid}.png").convert("RGBA")
    m = lambda idx: [cell(main, i) for i in idx]
    r = lambda row: [cell(react, row * 4 + i) for i in range(4)]
    sheets = {
        "walk": build(m([0, 1, 2, 3, 0, 1, 2, 3]), 4, 2, 128, 125),
        # pose 0 ready (a scuttle frame), 1 wind-up, 2 strike, 3 follow-through
        "punch": build(m([0, 5, 6, 7]), 4, 1, 128, 125),
        # recoil, doubled over, kneel, prone (same order as the rivals' strip)
        "hurt": build(m([8, 8, 9, 10]), 4, 1, 128, 118),
        "reactions": build(m([8, 9, 9, 10]), 4, 1, 128, 118),
        "lean": build(m([8, 8]), 2, 1, 128, 128),
        "launch": build(m([8, 9, 9, 10, 9, 10]), 3, 2, 128, 128),
        "rift_reach": build(m([8, 9, 8, 9, 8, 9]), 3, 2, 144, 144),
        "shock": build(r(2), 4, 1, 128, 118),
        "burn": build(r(0), 4, 1, 128, 125),
        "rosa_burn": build(r(1), 4, 1, 128, 125),
        "freeze": build(r(3), 4, 1, 128, 125),
        # the hold pose for the fiddler's grab, the defeat pose
        "extra": build(m([6, 7, 11, 10]), 4, 1, 128, 125),
    }
    import os
    os.makedirs(f"{dst_dir}/{cid}", exist_ok=True)
    for k, im in sheets.items():
        im.save(f"{dst_dir}/{cid}/{k}.png")
    print(cid, {k: v.size for k, v in sheets.items()})
