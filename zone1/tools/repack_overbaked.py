"""Repack Level8/boss/overbaked.png (4 x 3 cells of 144 x 112, foot y 103,
facing left) into the kit layout convert_kit_enemies.py reads.

Overbaked frames: 0-3 crawl (1 is also the summon pose), 4 slam wind-up,
5 slam, 6 spit wind-up, 7 spit, 8 flinch, 9 knocked, 10 crumbling, 11 crumbled.
Kit main row 2 (attack) becomes slam wind-up, spit wind-up, slam, spit: the
rival code picks its frames from the converted "attack" strip. There is no
status art, so burn / Rosa burn / shock / freeze are made from the flinch pose.

Usage: python3 repack_overbaked.py <overbaked.png> <out_kit_dir>
"""
import os
import sys
from PIL import Image

W, H = 144, 112
sheet = Image.open(sys.argv[1]).convert("RGBA")
out = sys.argv[2]


def cell(i):
    return sheet.crop((i % 4 * W, i // 4 * H, i % 4 * W + W, i // 4 * H + H))


def grid(cells, cols, rows):
    im = Image.new("RGBA", (cols * W, rows * H), (0, 0, 0, 0))
    for k, c in enumerate(cells):
        im.alpha_composite(c, (k % cols * W, k // cols * H))
    return im


def recolour(pose, ramp, rim, phase, flash=False):
    px = pose.load()
    body = Image.new("RGBA", pose.size, (0, 0, 0, 0))
    q = body.load()
    for y in range(H):
        for x in range(W):
            r, g, b, a = px[x, y]
            if a < 40:
                continue
            if flash:
                q[x, y] = ramp[0] if phase % 2 == 0 else (ramp[1] if (x // 3 + y // 3) % 2 else ramp[2])
                continue
            lum = (r * 3 + g * 6 + b) / 2550.0
            k = min(len(ramp) - 1, int(lum * (len(ramp) + 0.6)))
            if (x + y + phase * 19) % 41 < 3 and k < len(ramp) - 1:
                k += 1
            q[x, y] = ramp[k]
    edge = Image.new("RGBA", pose.size, (0, 0, 0, 0))
    e = edge.load()
    for y in range(1, H - 1):
        for x in range(1, W - 1):
            if q[x, y][3]:
                continue
            if q[x - 1, y][3] or q[x + 1, y][3] or q[x, y - 1][3] or q[x, y + 1][3]:
                if (x * 7 + y * 3 + phase) % 4:
                    e[x, y] = rim
                    if y > 2 and (x + phase * 5) % 9 == 0:   # licks of flame / sparks above the rim
                        e[x, y - 2] = rim
    edge.alpha_composite(body)
    return edge


c = [cell(i) for i in range(12)]
FIRE = [(26, 10, 14, 255), (60, 16, 18, 255), (110, 28, 16, 255), (190, 70, 20, 255), (255, 170, 60, 255)]
ROSA = [(10, 26, 16, 255), (16, 60, 30, 255), (30, 110, 50, 255), (70, 200, 90, 255), (190, 255, 170, 255)]
SHOCK = [(255, 255, 236, 255), (20, 20, 24, 255), (240, 240, 230, 255)]
ICE = [(16, 40, 72, 255), (40, 96, 150, 255), (92, 170, 220, 255), (170, 228, 250, 255), (236, 252, 255, 255)]
main = grid(c[0:4] + [c[4], c[6], c[5], c[7]] + c[8:12], 4, 3)
react = grid([recolour(c[8], FIRE, (255, 120, 30, 255), p) for p in range(4)]
             + [recolour(c[8], ROSA, (110, 255, 90, 255), p) for p in range(4)]
             + [recolour(c[8], SHOCK, (255, 214, 64, 255), p, flash=True) for p in range(4)]
             + [recolour(c[8], ICE, (214, 246, 255, 230), p) for p in range(4)], 4, 4)
os.makedirs(f"{out}/enemies", exist_ok=True)
os.makedirs(f"{out}/reactions", exist_ok=True)
main.save(f"{out}/enemies/overbaked.png")
react.save(f"{out}/reactions/overbaked.png")
print("overbaked", main.size, react.size)
