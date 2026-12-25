"""Worn leather backpack kit (Chronicle 2026-12-23), drawn by hand in code.
No stitch lines (Chronicle: "you can removed the stitched line").
Pieces (1x, plus 2x copies in x2/ for the 2x UI):
- panel: leather hide with a cream stitch line, brass corner studs, scuffs.
- slot: gear pocket, sunk into the leather, cream stitching, brass rivets.
- slot_heal: healing item pocket, same with green stitching and a brass
  ring top-left, so the two kinds read apart at a glance.
- button: raised leather strap plate with a brass top edge.
python tools/make_leather.py -> Sprites/UI/leather/"""
import os, random
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "Sprites", "UI", "leather")
INK = (34, 22, 16, 255)
DARK = (66, 41, 27, 255)
BASE = (104, 64, 40, 255)
MID = (122, 77, 47, 255)
LIGHT = (146, 95, 58, 255)
SCUFF = (166, 116, 74, 255)
POCKET = (74, 46, 30, 255)
POCKET_SHADOW = (52, 32, 21, 255)
STITCH = (222, 200, 152, 255)
STITCH_GREEN = (132, 196, 104, 255)
BRASS_DARK = (138, 100, 36, 255)
BRASS = (212, 168, 69, 255)
BRASS_LIGHT = (246, 214, 112, 255)


def grain(im, rect, seed, colors=(BASE,) * 9 + (MID,) * 4 + (DARK,)):
    rnd = random.Random(seed)
    px = im.load()
    x0, y0, x1, y1 = rect
    for y in range(y0, y1):
        for x in range(x0, x1):
            px[x, y] = rnd.choice(colors)


def stud(px, x, y):
    px[x, y] = BRASS_LIGHT
    px[x + 1, y] = BRASS
    px[x, y + 1] = BRASS
    px[x + 1, y + 1] = BRASS_DARK


def stitches(px, x0, y0, x1, y1, color, step=3):
    """Dashed stitch rectangle: 2 px of thread, 1 px gap."""
    pts = [(x, y0) for x in range(x0, x1 + 1)] + [(x1, y) for y in range(y0 + 1, y1 + 1)] \
        + [(x, y1) for x in range(x1 - 1, x0 - 1, -1)] + [(x0, y) for y in range(y1 - 1, y0, -1)]
    for i, (x, y) in enumerate(pts):
        if i % step != step - 1:
            px[x, y] = color


def frame(W, H, cut=1):
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    for y in range(H):
        for x in range(W):
            if min(x, W - 1 - x) + min(y, H - 1 - y) < cut:
                continue
            px[x, y] = INK
    return im, px


def panel():
    W, H = 48, 48
    im, px = frame(W, H, 2)
    grain(im, (1, 1, W - 1, H - 1), 5)
    for y in range(H):
        for x in range(W):
            if min(x, W - 1 - x) + min(y, H - 1 - y) < 2:
                px[x, y] = (0, 0, 0, 0)
            elif min(x, y, W - 1 - x, H - 1 - y) == 0 or min(x, W - 1 - x) + min(y, H - 1 - y) == 2:
                px[x, y] = INK
            elif min(x, y, W - 1 - x, H - 1 - y) == 1:
                px[x, y] = LIGHT if (y == 1 or x == 1) else DARK
    for sx, sy in ((2, 2), (W - 4, 2), (2, H - 4), (W - 4, H - 4)):
        stud(px, sx, sy)
    # worn scuffs near the edges (kept out of the stretched middle)
    rnd = random.Random(9)
    for _ in range(14):
        x, y = rnd.choice([(rnd.randint(6, W - 7), rnd.choice((6, 7, H - 8, H - 7))), (rnd.choice((6, 7, W - 8, W - 7)), rnd.randint(6, H - 7))])
        px[x, y] = SCUFF
        if rnd.random() < 0.5:
            px[x + 1, y] = SCUFF
    return im


def slot(thread, ring=False):
    W, H = 24, 24
    im, px = frame(W, H, 1)
    for y in range(1, H - 1):
        for x in range(1, W - 1):
            px[x, y] = POCKET
    for x in range(1, W - 1):
        px[x, 1] = POCKET_SHADOW
        px[x, 2] = POCKET_SHADOW if x % 2 else POCKET
        px[x, H - 2] = LIGHT
    for y in range(1, H - 1):
        px[1, y] = POCKET_SHADOW
        px[W - 2, y] = MID
    for sx, sy in ((1, 1), (W - 3, 1), (1, H - 3), (W - 3, H - 3)):
        stud(px, sx, sy)
    if ring:
        for x, y in ((6, 5), (7, 5), (5, 6), (8, 6), (5, 7), (8, 7), (6, 8), (7, 8)):
            px[x, y] = BRASS
        px[6, 5] = BRASS_LIGHT
        px[7, 8] = BRASS_DARK
    return im


def button():
    W, H = 24, 16
    im, px = frame(W, H, 1)
    grain(im, (1, 1, W - 1, H - 1), 13, (MID,) * 8 + (LIGHT, BASE))
    for x in range(1, W - 1):
        px[x, 1] = BRASS_LIGHT
        px[x, 2] = BRASS_DARK
        px[x, H - 2] = DARK
    for y in range(3, H - 2):
        px[1, y] = LIGHT
        px[W - 2, y] = DARK
    for x, y in ((1, 1), (W - 2, 1), (1, H - 2), (W - 2, H - 2)):
        px[x, y] = INK
    return im


def discard():
    """Discard drop zone: a sunken pocket of oxblood leather, darker at the
    top like a hole, with iron-red edges and brass corner studs."""
    W, H = 24, 18
    OX = (96, 36, 32, 255)
    OX_DARK = (62, 22, 22, 255)
    OX_EDGE = (140, 58, 46, 255)
    im, px = frame(W, H, 1)
    for y in range(1, H - 1):
        for x in range(1, W - 1):
            px[x, y] = OX
    for x in range(1, W - 1):
        px[x, 1] = OX_DARK
        px[x, 2] = OX_DARK
        px[x, 3] = OX_DARK if x % 2 else OX
        px[x, H - 2] = OX_EDGE
    for y in range(1, H - 1):
        px[1, y] = OX_DARK
        px[W - 2, y] = OX_EDGE
    for sx, sy in ((1, 1), (W - 3, 1), (1, H - 3), (W - 3, H - 3)):
        stud(px, sx, sy)
    return im


for name, im in (("discard", discard()), ("panel", panel()), ("slot", slot(STITCH)), ("slot_heal", slot(STITCH_GREEN, True)), ("button", button())):
    im.save(os.path.join(OUT, name + ".png"))
    im.resize((im.width * 2, im.height * 2), Image.NEAREST).save(os.path.join(OUT, "x2", name + ".png"))
print("ok")
