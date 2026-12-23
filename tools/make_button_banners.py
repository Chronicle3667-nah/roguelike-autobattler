"""Cloth banner buttons in the act's element colours (Chronicle 2026-12-23):
Battle (big, 22 px) and Upgrade (small, 14 px). A cloth band with
swallowtail ends folded behind, a stitched hem and the element pattern on
the big one; states normal, hover, pressed (sunk 1 px, no shadow) and
disabled (grey). Sliced in game: 8 px caps (x2: 16).
python tools/make_button_banners.py -> Sprites/UI/banners/button/"""
import os
from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "Sprites", "UI", "banners", "button")
INK = (14, 11, 20, 255)
SHADOW = (0, 0, 0, 90)
CAP, MID = 8, 8

PAL = {
    "fire": dict(dark=(86, 22, 18), mid=(150, 46, 28), light=(222, 108, 48), metal=(196, 98, 40), metal_hi=(250, 184, 92), acc=(255, 150, 50), hi=(255, 228, 140)),
    "water": dict(dark=(14, 38, 88), mid=(30, 78, 148), light=(90, 158, 220), metal=(70, 130, 190), metal_hi=(190, 236, 255), acc=(110, 205, 240), hi=(225, 250, 255)),
    "wind": dict(dark=(22, 66, 58), mid=(46, 124, 98), light=(118, 196, 156), metal=(92, 170, 140), metal_hi=(214, 250, 228), acc=(166, 236, 198), hi=(236, 255, 242)),
    "earth": dict(dark=(66, 46, 26), mid=(108, 78, 44), light=(160, 122, 70), metal=(136, 104, 60), metal_hi=(214, 182, 120), acc=(112, 152, 58), hi=(190, 222, 118)),
    "thunder": dict(dark=(32, 28, 68), mid=(68, 60, 118), light=(138, 128, 190), metal=(196, 160, 48), metal_hi=(255, 236, 130), acc=(248, 208, 58), hi=(255, 250, 196)),
}


def rgba(c):
    return tuple(c[:3]) + (255,)


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def pattern(px, x0, name, p, dy):
    a, h, m = rgba(p["acc"]), rgba(p["hi"]), rgba(p["mid"])
    def put(x, y, c):
        px[x0 + x, y + dy] = c
    if name == "fire":
        for i, y in enumerate((13, 12, 11, 12, 11, 10, 11, 12)):
            put(i, y, m)
        put(5, 10, a); put(2, 8, a)
    elif name == "water":
        for i, y in enumerate((11, 10, 9, 9, 10, 11, 12, 12)):
            put(i, y, m)
        put(2, 8, h); put(3, 8, a)
    elif name == "wind":
        for i in range(5):
            put(i, 9, m)
        for i in range(3, 8):
            put(i, 12, m)
        put(4, 9, a)
    elif name == "earth":
        for i in range(8):
            put(i, 10, m)
        for y in (7, 8, 9):
            put(3, y, m)
        for y in (11, 12, 13):
            put(7, y, m)
        put(1, 7, a); put(5, 14, a)
    elif name == "thunder":
        for i, y in enumerate((8, 9, 10, 11, 10, 11, 12, 13)):
            put(i, y, m)
        put(3, 11, a); put(4, 10, h)


def draw(name, p, big, state):
    H = 22 if big else 14
    W = CAP * 2 + MID
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    sink = 1 if state == "pressed" else 0
    top, bot = 1 + sink, (19 if big else 11) + sink
    cy = (top + bot) / 2.0
    dark = p["dark"]
    if state == "hover":
        dark = mix(p["dark"], p["mid"], 0.45)
    if state == "pressed":
        dark = mix(p["dark"], (0, 0, 0), 0.2)
    half = (bot - top) / 2.0
    for x in range(W):
        for y in range(top, bot + 1):
            # Swallowtail ends folded behind the band (x 0..5 / mirrored).
            ex = x if x < CAP else (W - 1 - x if x >= W - CAP else 99)
            tail = ex <= 5
            if tail:
                notch = round(4 - abs(y - cy) / half * 4)
                if ex < notch:
                    continue
                edge = ex == notch or y in (top, bot)
                px[x, y] = INK if edge else rgba(mix(p["dark"], (0, 0, 0), 0.35) if y > cy else p["dark"])
                continue
            if ex == 6:
                px[x, y] = INK
                continue
            r = y - top
            last = bot - top
            if r == 0 or r == last:
                c = INK
            elif r == 1:
                c = rgba(p["hi"] if state == "hover" else p["light"])
            elif r == 2:
                c = rgba(p["mid"])
            elif r == last - 1:
                c = rgba(mix(dark, (0, 0, 0), 0.3))
            elif r == last - 2:
                c = rgba(p["mid"])
            else:
                c = rgba(dark)
            px[x, y] = c
        # Stitched hem on the big band.
    if big:
        for x in range(7, W - 7):
            if (x // 2) % 2 == 0:
                px[x, top + 3] = rgba(p["metal_hi"])
                px[x, bot - 3] = rgba(p["metal"])
        pattern(px, CAP, name, p, sink + 0)
    if state != "pressed":
        for x in range(1, W):
            for y in (bot + 1, bot + 2) if big else (bot + 1,):
                if y < H and px[x, y][3] == 0 and px[x - 1, y - 1][3] == 255:
                    px[x, y] = SHADOW
    if state == "disabled":
        for y in range(H):
            for x in range(W):
                r, g, b, a = px[x, y]
                l = int(0.3 * r + 0.59 * g + 0.11 * b)
                l = int(l * 0.8 + 30)
                px[x, y] = (l, l, int(l * 1.04), a)
    return im


for name, p in PAL.items():
    for big in (True, False):
        for state in ("normal", "hover", "pressed", "disabled"):
            im = draw(name, p, big, state)
            path = os.path.join(OUT, "%s_%s_%s.png" % (name, "big" if big else "small", state))
            im.resize((im.width * 2, im.height * 2), Image.NEAREST).save(path)
# Preview sheet.
rows = []
for name in PAL:
    for big in (True, False):
        row = [Image.open(os.path.join(OUT, "%s_%s_%s.png" % (name, "big" if big else "small", s))) for s in ("normal", "hover", "pressed", "disabled")]
        rows.append(row)
sheet = Image.new("RGBA", (4 * 60, len(rows) * 48), (60, 50, 40, 255))
for j, row in enumerate(rows):
    for i, im in enumerate(row):
        sheet.paste(im, (i * 60 + 4, j * 48 + 2), im)
sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(os.path.join(os.environ.get("PREVIEW", OUT), "_preview.png"))
print("ok")
