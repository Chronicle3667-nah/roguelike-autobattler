"""Village top bar pieces (Chronicle 2026-12-24): a wooden sign hanging on
two chains, a small parchment strip (minimap, prompt tag), a key cap and a
house icon for the village ribbon (tools/make_banners.py 'village').
Drawn at 1x with an ink outline, saved at 2x.
python tools/make_village_hud.py -> Sprites/UI/village/, Sprites/UI/icons16/house.png"""
import os
import random
from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "Sprites", "UI", "village")
INK = (35, 24, 20, 255)
rng = random.Random(7)


def save(im, name, scale=2, folder=OUT):
    im.resize((im.width * scale, im.height * scale), Image.NEAREST).save(os.path.join(folder, name))


def sign():
    """Wood plank 40x26: chains in rows 0..5, board rows 6..25."""
    W, H = 40, 26
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    top = 6
    wood = [(92, 58, 34), (118, 76, 44), (140, 94, 56), (160, 112, 66)]
    for y in range(top, H):
        for x in range(W):
            edge = x in (0, W - 1) or y in (top, H - 1)
            if edge:
                px[x, y] = INK
                continue
            r = y - top
            if r == 1:
                c = wood[3]
            elif r == H - top - 2:
                c = wood[0]
            else:
                # plank seam in the middle, grain streaks
                if r == (H - top) // 2:
                    c = wood[0]
                else:
                    g = (x * 7 + r * 13) % 11
                    c = wood[2] if g < 7 else wood[1]
            px[x, y] = c + (255,)
    # inner bevel
    for x in range(1, W - 1):
        px[x, H - 2] = wood[0] + (255,)
    for y in range(top + 1, H - 1):
        px[1, y] = wood[3] + (255,)
        px[W - 2, y] = wood[0] + (255,)
    # nails
    for nx, ny in ((3, top + 3), (W - 4, top + 3), (3, H - 4), (W - 4, H - 4)):
        px[nx, ny] = (60, 56, 60, 255)
        px[nx, ny - 1] = (180, 176, 170, 255)
    # chains: links at x=5 and x=W-6 rows 0..5
    for cx in (5, W - 6):
        for y in range(0, top):
            if y % 3 == 0:
                px[cx - 1, y] = INK; px[cx + 1, y] = INK
                px[cx, y] = (150, 146, 140, 255)
            elif y % 3 == 1:
                px[cx - 1, y] = INK; px[cx + 1, y] = INK
            else:
                px[cx, y] = (196, 192, 184, 255)
                px[cx - 1, y] = INK; px[cx + 1, y] = INK
        px[cx, top] = (196, 192, 184, 255)
    save(im, "sign.png")


def parchment(name, W=28, H=24):
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    paper = [(222, 202, 160), (236, 220, 182), (246, 234, 204)]
    for y in range(H):
        for x in range(W):
            # torn edge: skip a pixel here and there on the border
            border = x in (0, W - 1) or y in (0, H - 1)
            corner = (x in (0, W - 1)) and (y in (0, H - 1))
            if corner:
                continue
            if border:
                px[x, y] = INK
                continue
            near = min(x, y, W - 1 - x, H - 1 - y)
            if near == 1:
                c = paper[0]
            else:
                n = (x * 31 + y * 17 + rng.randrange(3)) % 9
                c = paper[2] if n < 6 else paper[1]
            px[x, y] = c + (255,)
    # small tears on the edges
    for x, y in ((6, 0), (15, H - 1), (0, 9), (W - 1, 14)):
        px[x, y] = (0, 0, 0, 0)
        if y == 0:
            px[x, 1] = INK
        elif y == H - 1:
            px[x, H - 2] = INK
        elif x == 0:
            px[1, y] = INK
        else:
            px[W - 2, y] = INK
    save(im, name)


def keycap():
    W, H = 14, 15
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    for y in range(H):
        for x in range(W):
            if (x in (0, W - 1)) and (y in (0, H - 1)):
                continue
            if x in (0, W - 1) or y in (0, H - 1):
                px[x, y] = INK
            elif y >= H - 4:
                px[x, y] = (120, 112, 104, 255)
            elif y == 1 or x == 1:
                px[x, y] = (250, 246, 236, 255)
            elif x == W - 2:
                px[x, y] = (176, 168, 156, 255)
            else:
                px[x, y] = (228, 222, 208, 255)
    for x in range(1, W - 1):
        px[x, H - 4] = INK if x in (1, W - 2) else (150, 142, 132, 255)
    save(im, "keycap.png")


def house():
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = im.load()
    roof, wall, door, win = (178, 64, 44), (236, 214, 166), (110, 70, 40), (255, 214, 96)
    for y in range(2, 8):
        half = y - 1
        for x in range(8 - half, 8 + half):
            px[x, y] = INK if x in (8 - half, 8 + half - 1) or y == 7 else roof + (255,)
    for y in range(8, 15):
        for x in range(3, 13):
            px[x, y] = INK if x in (3, 12) or y == 14 else wall + (255,)
    for y in range(10, 14):
        px[7, y] = door + (255,); px[8, y] = door + (255,)
    px[5, 10] = win + (255,); px[10, 10] = win + (255,)
    for x in range(1, 15):
        px[x, 7] = INK
    im.save(os.path.join(ROOT, "Sprites", "UI", "icons16", "house.png"))


sign()
parchment("parchment.png")
keycap()
house()
print("ok")
