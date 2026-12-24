"""Shop as a merchant's stall (Chronicle 2026-12-24): a striped cloth
awning (tiles across), a wooden counter (9-slice, 8 px border), a sell crate
(9-slice, 8 px border) and a wooden plank button (normal, hover, pressed,
disabled; 6 px border). Drawn at 1x with ink outline, saved at 2x.
python tools/make_shop_ui.py -> Sprites/UI/shop/"""
import os
from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "Sprites", "UI", "shop")
INK = (35, 24, 20, 255)
RED = [(150, 40, 36), (196, 62, 52), (222, 96, 80)]
CREAM = [(208, 190, 150), (236, 222, 186), (250, 240, 214)]
WOOD = [(74, 46, 28), (98, 62, 36), (122, 80, 46), (150, 102, 60), (176, 126, 76)]


def save(im, name):
    im.resize((im.width * 2, im.height * 2), Image.NEAREST).save(os.path.join(OUT, name))


def awning():
    W, H = 32, 22
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    for x in range(W):
        px[x, 0] = INK
        px[x, 1] = WOOD[3] + (255,)
        px[x, 2] = WOOD[1] + (255,)
        px[x, 3] = INK
        stripe = RED if (x // 8) % 2 == 0 else CREAM
        lx = x % 8
        for y in range(4, 16):
            c = stripe[2] if y < 6 else (stripe[0] if y > 13 else stripe[1])
            if lx == 0:
                c = stripe[0]
            px[x, y] = c + (255,)
        # scallop: a half circle hanging from each stripe
        cx = (x // 8) * 8 + 3.5
        dy = (16 - 1) + int(round((max(0.0, 16 - (x - cx) ** 2)) ** 0.5 * 0.9))
        for y in range(16, min(H, dy + 1)):
            px[x, y] = (stripe[0] if y > dy - 2 else stripe[1]) + (255,)
        if dy + 1 < H:
            px[x, dy + 1] = INK
    save(im, "awning.png")


def planks(W, H, vertical, border, top_trim):
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    for y in range(H):
        for x in range(W):
            if x in (0, W - 1) or y in (0, H - 1):
                px[x, y] = INK
                continue
            d = min(x, y, W - 1 - x, H - 1 - y)
            if d < border:
                # frame boards
                c = WOOD[4] if d == 1 else WOOD[3]
                if d == border - 1:
                    c = WOOD[1]
            else:
                k = (x if vertical else y) - border
                seam = k % 6 == 5
                grain = ((y if vertical else x) * 5 + k * 3) % 13 < 2
                c = WOOD[0] if seam else (WOOD[1] if grain else WOOD[2])
            px[x, y] = c + (255,)
    if top_trim:
        for x in range(1, W - 1):
            px[x, 1] = WOOD[4] + (255,)
            px[x, 2] = WOOD[3] + (255,)
            px[x, 3] = INK
    return im


def crate():
    im = planks(32, 32, True, 4, False)
    px = im.load()
    for nx, ny in ((2, 2), (29, 2), (2, 29), (29, 29)):
        px[nx, ny] = (60, 56, 60, 255)
    save(im, "crate.png")


def counter():
    save(planks(32, 32, False, 2, True), "counter.png")


def plank_button():
    for state in ("normal", "hover", "pressed", "disabled"):
        W, H = 24, 18
        im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        px = im.load()
        sink = 1 if state == "pressed" else 0
        base = WOOD[3] if state == "hover" else WOOD[2]
        if state == "pressed":
            base = WOOD[1]
        for y in range(sink, H - 2 + sink):
            for x in range(W):
                if (x in (0, W - 1)) and (y in (sink, H - 3 + sink)):
                    continue
                if x in (0, W - 1) or y in (sink, H - 3 + sink):
                    c = INK
                elif y == sink + 1:
                    c = WOOD[4] + (255,)
                elif y == H - 4 + sink:
                    c = WOOD[0] + (255,)
                elif y == sink + (H - 2) // 2:
                    c = WOOD[1] + (255,)
                else:
                    c = (WOOD[1] if (x * 7 + y * 3) % 11 < 2 else base) + (255,)
                px[x, y] = c
        if state != "pressed":
            for x in range(1, W - 1):
                px[x, H - 2] = (0, 0, 0, 90)
        for nx in (2, W - 3):
            if px[nx, sink + 3][3]:
                px[nx, sink + 3] = (60, 56, 60, 255)
        if state == "disabled":
            for y in range(H):
                for x in range(W):
                    r, g, b, a = px[x, y]
                    l = int(0.3 * r + 0.59 * g + 0.11 * b)
                    px[x, y] = (l, l, l, a)
        save(im, "plank_%s.png" % state)


awning()
counter()
crate()
plank_button()
print("ok")
