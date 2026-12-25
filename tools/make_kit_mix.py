"""Kit "mix" (Chronicle 2026-12-23): the old Stone & Seal pieces as the base,
with detail toned down toward the worn-note style. Drawn by hand in code.
- card: gold frame kept, but a plain 2-step bevel and small square corner
  studs instead of the curly ornaments; worn aged paper with soft stains.
- page: parchment with one thin ink rule instead of the double rule and
  corner flourishes; slightly ragged worn edge; soft stains.
python tools/make_kit_mix.py -> Sprites/UI/kit_mix/<piece>.png (+ x2/)"""
import os, random
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "Sprites", "UI", "kit_mix")
INK = (47, 30, 20, 255)
GOLD_DARK = (138, 100, 36, 255)
GOLD = (212, 168, 69, 255)
GOLD_LIGHT = (242, 201, 76, 255)
PAPER = (236, 218, 176, 255)
PAPER_LIGHT = (243, 230, 197, 255)
STAIN = (225, 203, 156, 255)
STAIN_DARK = (214, 189, 140, 255)
WORN = (206, 180, 130, 255)
RULE = (120, 92, 62, 255)
SEPIA = (168, 140, 92, 255)


def stains(im, spots, inside):
    """Soft blotches: a darker core with a lighter rim, clipped to `inside`."""
    px = im.load()
    for cx, cy, r in spots:
        for y in range(cy - r - 1, cy + r + 2):
            for x in range(cx - r - 1, cx + r + 2):
                if not inside(x, y) or px[x, y] not in (PAPER, PAPER_LIGHT):
                    continue
                d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
                if d <= r - 1:
                    px[x, y] = STAIN
                elif d <= r + 0.4:
                    px[x, y] = STAIN


def card():
    W, H = 51, 69
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    for y in range(H):
        for x in range(W):
            e = min(x, y, W - 1 - x, H - 1 - y)
            if e == 0:
                c = INK
            elif e == 1:
                c = GOLD_LIGHT if (x == 1 or y == 1) else GOLD
            elif e == 2:
                c = GOLD if (x == 2 or y == 2) else GOLD_DARK
            elif e == 3:
                c = SEPIA
            elif e == 4:
                c = WORN
            else:
                c = PAPER
            px[x, y] = c
    # round the outer corners by one pixel
    for x, y in ((0, 0), (W - 1, 0), (0, H - 1), (W - 1, H - 1)):
        px[x, y] = (0, 0, 0, 0)
    for x, y in ((1, 1), (W - 2, 1), (1, H - 2), (W - 2, H - 2)):
        px[x, y] = INK
    # small square studs in the corners (in place of the curly ornaments)
    for sx, sy in ((5, 5), (W - 8, 5), (5, H - 8), (W - 8, H - 8)):
        for y in range(sy, sy + 3):
            for x in range(sx, sx + 3):
                px[x, y] = GOLD_DARK if (x == sx + 2 or y == sy + 2) else GOLD_LIGHT
    # a few worn nicks on the inner paper edge
    random.seed(3)
    for _ in range(10):
        side = random.choice("tblr")
        if side in "tb":
            x, y = random.randint(10, W - 11), 5 if side == "t" else H - 6
        else:
            x, y = 5 if side == "l" else W - 6, random.randint(10, H - 11)
        px[x, y] = WORN
    stains(im, [(14, 52, 4), (37, 15, 3), (40, 56, 2)], lambda x, y: 5 <= x < W - 5 and 5 <= y < H - 5)
    return im


def page(rule=True):
    W, H = 117, 81
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    random.seed(11)
    # ragged worn edge: each side wobbles in by 0-1 px
    lw = [random.choice((0, 0, 1)) for _ in range(H)]
    rw = [random.choice((0, 0, 1)) for _ in range(H)]
    tw = [random.choice((0, 0, 1)) for _ in range(W)]
    bw = [random.choice((0, 0, 1)) for _ in range(W)]
    for y in range(H):
        for x in range(W):
            if x < lw[y] or x > W - 1 - rw[y] or y < tw[x] or y > H - 1 - bw[x]:
                continue
            px[x, y] = PAPER
    for y in range(H):
        for x in range(W):
            if px[x, y][3] == 0:
                continue
            nb = [px[x + dx, y + dy] if 0 <= x + dx < W and 0 <= y + dy < H else (0, 0, 0, 0) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))]
            if any(c[3] == 0 for c in nb):
                px[x, y] = INK
    # worn rim just inside the edge, light line under the top
    for y in range(H):
        for x in range(W):
            if px[x, y] != PAPER:
                continue
            nb = [px[x + dx, y + dy] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))]
            if INK in nb:
                px[x, y] = PAPER_LIGHT if px[x, y - 1] == INK and y < 4 else WORN
    # one thin ink rule (was two), plain corners with a single dot
    m = 7
    for x in (range(m, W - m) if rule else ()):
        px[x, m] = RULE
        px[x, H - 1 - m] = RULE
    for y in (range(m, H - m) if rule else ()):
        px[m, y] = RULE
        px[W - 1 - m, y] = RULE
    # toned-down corner flourish: a small sepia diagonal tick inside each corner
    for sx, sy, dx, dy in ((m + 2, m + 2, 1, 1), (W - 1 - m - 2, m + 2, -1, 1), (m + 2, H - 1 - m - 2, 1, -1), (W - 1 - m - 2, H - 1 - m - 2, -1, -1)):
        if not rule:
            continue
        for i in range(4):
            px[sx + dx * i, sy + dy * i] = SEPIA
        px[sx + dx * 2, sy] = SEPIA
        px[sx, sy + dy * 2] = SEPIA
    stains(im, [(18, 64, 6), (97, 14, 4), (104, 66, 3), (60, 20, 2)], lambda x, y: m < x < W - 1 - m and m < y < H - 1 - m)
    return im


def tab():
    """Small pill for the card's form stars (1x pixels, like the synergy
    badges): ink outline with cut corners, a 1 px gold rim lit top-left,
    worn parchment inside."""
    W, H = 16, 20
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    for y in range(H):
        for x in range(W):
            e = min(x, y, W - 1 - x, H - 1 - y)
            corner = min(x, W - 1 - x) + min(y, H - 1 - y)
            if corner < 2:
                continue
            if e == 0 or corner == 2:
                c = INK
            elif e == 1 or corner == 3:
                c = GOLD_LIGHT if (x <= 1 or y <= 1) and x < W - 2 and y < H - 2 else GOLD_DARK
            elif e == 2:
                c = WORN
            else:
                c = PAPER
            px[x, y] = c
    return im


def button():
    """Plain button plate: ink outline with cut corners, gold bevel (lit top,
    dark bottom), thin sepia line, parchment face. No ornaments."""
    W, H = 24, 18
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    for y in range(H):
        for x in range(W):
            e = min(x, y, W - 1 - x, H - 1 - y)
            corner = min(x, W - 1 - x) + min(y, H - 1 - y)
            if corner < 1:
                continue
            if e == 0 or corner == 1:
                c = INK
            elif e == 1:
                c = GOLD_DARK if (y >= H - 2 or x >= W - 2) else GOLD_LIGHT
            elif e == 2:
                c = GOLD_DARK if y >= H - 3 else GOLD
            elif e == 3:
                c = SEPIA
            elif y == 4:
                c = PAPER_LIGHT
            elif y >= H - 6:
                c = STAIN
            else:
                c = PAPER
            px[x, y] = c
    return im


def trough():
    """Bar groove: ink outline, dark sepia inside with a shadow row on top,
    so light numbers on the bar stay readable."""
    W, H = 12, 8
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    for y in range(H):
        for x in range(W):
            corner = min(x, W - 1 - x) + min(y, H - 1 - y)
            if corner < 1:
                continue
            e = min(x, y, W - 1 - x, H - 1 - y)
            if e == 0 or corner == 1:
                c = INK
            elif y == 1:
                c = (62, 44, 30, 255)
            else:
                c = (92, 68, 46, 255)
            px[x, y] = c
    return im


os.makedirs(os.path.join(OUT, "x2"), exist_ok=True)
for name, im in (("button", button()), ("trough", trough())):
    im.save(os.path.join(OUT, name + ".png"))
    im.resize((im.width * 2, im.height * 2), Image.NEAREST).save(os.path.join(OUT, "x2", name + ".png"))
tab().save(os.path.join(OUT, "tab.png"))
for name, im in (("card", card()), ("page", page()), ("page_plain", page(False))):
    im.save(os.path.join(OUT, name + ".png"))
    im.resize((im.width * 2, im.height * 2), Image.NEAREST).save(os.path.join(OUT, "x2", name + ".png"))
print("ok")
