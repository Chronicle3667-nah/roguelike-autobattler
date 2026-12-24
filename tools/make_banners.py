"""Act banners for the battle top bar (Chronicle 2026-12-23): one per act
element. A ribbon band with a swallowtail end and a round medallion holding
the element icon at each side; the band carries an element pattern (ember
cracks, waves, wind streaks, stone and moss, zigzag bolts). Hand-drawn in
code. Sliced in game: 26 px caps (x2: 52), 8 px tiled middle.
python tools/make_banners.py -> Sprites/UI/banners/"""
import os
from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "Sprites", "UI", "banners")
ICONS = os.path.join(ROOT, "Sprites", "UI", "icons16")
INK = (14, 11, 20, 255)
CAP, MID, H = 26, 8, 21

PAL = {
    "fire": dict(dark=(86, 22, 18), mid=(150, 46, 28), light=(222, 108, 48), metal=(196, 98, 40), metal_hi=(250, 184, 92), acc=(255, 150, 50), hi=(255, 228, 140)),
    "water": dict(dark=(14, 38, 88), mid=(30, 78, 148), light=(90, 158, 220), metal=(70, 130, 190), metal_hi=(190, 236, 255), acc=(110, 205, 240), hi=(225, 250, 255)),
    "wind": dict(dark=(22, 66, 58), mid=(46, 124, 98), light=(118, 196, 156), metal=(92, 170, 140), metal_hi=(214, 250, 228), acc=(166, 236, 198), hi=(236, 255, 242)),
    "earth": dict(dark=(66, 46, 26), mid=(108, 78, 44), light=(160, 122, 70), metal=(136, 104, 60), metal_hi=(214, 182, 120), acc=(112, 152, 58), hi=(190, 222, 118)),
    "village": dict(dark=(78, 48, 30), mid=(122, 80, 48), light=(176, 128, 80), metal=(176, 136, 64), metal_hi=(246, 214, 128), acc=(214, 170, 96), hi=(250, 232, 180)),
    "thunder": dict(dark=(32, 28, 68), mid=(68, 60, 118), light=(138, 128, 190), metal=(196, 160, 48), metal_hi=(255, 236, 130), acc=(248, 208, 58), hi=(255, 250, 196)),
}


def rgba(c):
    return c if len(c) == 4 else c + (255,)


def band_column(px, x, p):
    """The plain ribbon at column x (rows 4..16)."""
    px[x, 4] = INK
    px[x, 5] = rgba(p["light"])
    px[x, 6] = rgba(p["mid"])
    for y in range(7, 15):
        px[x, y] = rgba(p["dark"])
    px[x, 15] = rgba(p["mid"])
    px[x, 16] = INK


def pattern(px, x0, name, p):
    """One 8 px tile of the element's band pattern, from x0."""
    a, h, m = rgba(p["acc"]), rgba(p["hi"]), rgba(p["mid"])
    if name == "fire":     # ember crack
        for i, y in enumerate((13, 12, 11, 12, 11, 10, 11, 12)):
            px[x0 + i, y] = m
        px[x0 + 5, 10] = a
        px[x0 + 2, 8] = a
    elif name == "water":  # wave crest
        for i, y in enumerate((11, 10, 9, 9, 10, 11, 12, 12)):
            px[x0 + i, y] = m
        px[x0 + 2, 8] = h
        px[x0 + 3, 8] = a
    elif name == "wind":   # streaks
        for i in range(5):
            px[x0 + i, 9] = m
        for i in range(3, 8):
            px[x0 + i, 12] = m
        px[x0 + 4, 9] = a
    elif name == "earth":  # stone with moss
        for i in range(8):
            px[x0 + i, 10] = m
        px[x0 + 3, 7] = m
        px[x0 + 3, 8] = m
        px[x0 + 3, 9] = m
        px[x0 + 7, 11] = m
        px[x0 + 7, 12] = m
        px[x0 + 7, 13] = m
        px[x0 + 1, 7] = a
        px[x0 + 5, 14] = a
    elif name == "village":  # stitched dashes
        for i in (0, 1, 4, 5):
            px[x0 + i, 8] = a
            px[x0 + i, 13] = m
    elif name == "thunder":  # bolt zigzag
        for i, y in enumerate((8, 9, 10, 11, 10, 11, 12, 13)):
            px[x0 + i, y] = m
        px[x0 + 3, 11] = a
        px[x0 + 4, 10] = h


def cap(px, x_off, flip, name, p, icon):
    def put(x, y, c):
        px[(CAP - 1 - x) if flip else x, y] = c if not flip else c
    def at(x):
        return x_off + ((CAP - 1 - x) if flip else x)
    # swallowtail ribbon end (x 0..6)
    for x in range(0, 7):
        for y in range(5, 16):
            notch = 5 - abs(y - 10)
            if x < notch:
                continue
            edge = x == notch or y in (5, 15)
            px[at(x), y] = INK if edge else rgba(p["mid"] if y < 10 else p["dark"])
    for x in range(7, CAP):
        band_column(px, at(x), p)
    # medallion: radius 10 at (15, 10)
    cx, cy = 15, 10
    for y in range(H):
        for x in range(5, CAP):
            d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
            if d > 10.4:
                continue
            if d > 9.4:
                c = INK
            elif d > 8.2:
                c = rgba(p["metal_hi"] if (y < cy and x <= cx) else p["metal"])
            elif d > 7.4:
                c = INK
            else:
                c = rgba(p["dark"])
            px[at(x), y] = c
    # rivets on the metal ring
    for dx, dy in ((0, -9), (9, 0), (0, 9), (-9, 0)):
        px[at(cx + dx), cy + dy] = rgba(p["hi"])
    # element icon (16 px), clipped to the inner disc
    for y in range(16):
        for x in range(16):
            c = icon.getpixel((15 - x if flip else x, y))
            if c[3] < 128:
                continue
            ix, iy = cx - 8 + x, cy - 8 + y
            if ((ix - cx + 0.5) ** 2 + (iy - cy + 0.5) ** 2) ** 0.5 > 7.6:
                continue
            px[at(ix), iy] = c


for name, p in PAL.items():
    W = CAP * 2 + MID
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    icon = Image.open(os.path.join(ICONS, "house.png" if name == "village" else "el_%s.png" % name)).convert("RGBA")
    for x in range(CAP, CAP + MID):
        band_column(px, x, p)
    pattern(px, CAP, name, p)
    cap(px, 0, False, name, p, icon)
    cap(px, CAP + MID, True, name, p, icon)
    im.save(os.path.join(OUT, name + ".png"))
    im.resize((W * 2, H * 2), Image.NEAREST).save(os.path.join(OUT, "x2", name + ".png"))
print("ok")
