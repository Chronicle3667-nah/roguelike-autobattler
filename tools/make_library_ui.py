"""Library as a grand library (Chronicle 2026-12-24): a carved dark wood
frame with arched shelf niches in the top border around a deep red velvet
centre (9-slice, 16 px border), a shelf back with a plank (9-slice), book
spines in eight leather colours with gold bands (9-slice), a gold-tooled
leather button (normal, hover, pressed, disabled), a quill icon and a red
ribbon bookmark for the Essence count. Drawn at 1x, saved at 2x.
python tools/make_library_ui.py -> Sprites/UI/library/"""
import os
from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "Sprites", "UI", "library")
INK = (26, 14, 12, 255)
WOOD = [(40, 22, 16), (56, 32, 22), (74, 44, 28), (96, 60, 38), (120, 78, 50)]
VELVET = [(70, 16, 22), (92, 22, 30), (110, 30, 38)]
GOLD = [(140, 100, 36), (200, 156, 64), (240, 204, 110)]
LEATHERS = [(120, 34, 34), (40, 70, 120), (44, 96, 60), (110, 70, 34), (88, 46, 104), (34, 96, 100), (140, 96, 40), (70, 70, 80)]


def save(im, name):
    im.resize((im.width * 2, im.height * 2), Image.NEAREST).save(os.path.join(OUT, name))


def frame():
    S, B = 48, 16
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    px = im.load()
    for y in range(S):
        for x in range(S):
            if x in (0, S - 1) or y in (0, S - 1):
                px[x, y] = INK
                continue
            d = min(x, y, S - 1 - x, S - 1 - y)
            if d < 10:
                c = WOOD[4] if d == 1 else (WOOD[0] if d == 9 else WOOD[2 if (x * 3 + y * 7) % 13 > 1 else 1])
                if d == 3:
                    c = GOLD[0]
                px[x, y] = c + (255,)
            elif d == 10:
                px[x, y] = (40, 6, 10, 255)
            else:
                c = VELVET[1]
                if (x + y) % 4 == 0:
                    c = VELVET[2]
                elif (x - y) % 6 == 0:
                    c = VELVET[0]
                px[x, y] = c + (255,)
    # small arched niches carved in the top border, each every 8 px
    for nx in range(4, S - 4, 8):
        for y in range(4, 9):
            for x in range(nx, nx + 5):
                top = 4 + (1 if x in (nx, nx + 4) else 0)
                if y >= top:
                    px[x, y] = WOOD[0] + (255,)
        px[nx + 2, 4] = GOLD[1] + (255,)
    save(im, "frame.png")


def shelf():
    # Dark shelf back with a thick plank along the bottom (border 10 px).
    W, H = 24, 32
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    for y in range(H):
        for x in range(W):
            if x in (0, W - 1) or y == 0:
                c = INK
            elif y >= H - 8:
                if y == H - 8 or y == H - 1:
                    c = INK
                elif y == H - 7:
                    c = WOOD[4] + (255,)
                else:
                    c = (WOOD[3] if (x * 5 + y) % 11 > 1 else WOOD[2]) + (255,)
            elif x in (1, W - 2):
                c = WOOD[2] + (255,)
            else:
                c = (28, 16, 12, 255) if (x * 3 + y) % 9 else (34, 20, 14, 255)
            px[x, y] = c
    save(im, "shelf.png")


def spines():
    W, H = 14, 40
    for i, base in enumerate(LEATHERS):
        im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        px = im.load()
        light = tuple(min(255, c + 36) for c in base)
        dark = tuple(max(0, c - 30) for c in base)
        for y in range(H):
            for x in range(W):
                if x in (0, W - 1) or y in (0, H - 1):
                    c = INK
                elif y in (4, 5, H - 6, H - 5):
                    c = GOLD[1] + (255,) if y in (4, H - 6) else GOLD[0] + (255,)
                elif x == 1:
                    c = light + (255,)
                elif x == W - 2:
                    c = dark + (255,)
                else:
                    c = base + (255,)
                px[x, y] = c
        save(im, "spine_%d.png" % i)


def button():
    W, H = 24, 16
    for state in ("normal", "hover", "pressed", "disabled"):
        im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        px = im.load()
        base = {"normal": (110, 30, 36), "hover": (140, 40, 46), "pressed": (84, 22, 28), "disabled": (70, 66, 66)}[state]
        gold = GOLD[1] if state != "disabled" else (130, 130, 130)
        for y in range(H):
            for x in range(W):
                if (x in (0, W - 1)) and (y in (0, H - 1)):
                    continue
                if x in (0, W - 1) or y in (0, H - 1):
                    c = INK
                elif min(x, y, W - 1 - x, H - 1 - y) == 2 and (x + y) % 2 == 0:
                    c = gold + (255,)
                elif y == 1 and state != "pressed":
                    c = tuple(min(255, v + 30) for v in base) + (255,)
                elif y == H - 2:
                    c = tuple(max(0, v - 30) for v in base) + (255,)
                else:
                    c = base + (255,)
                px[x, y] = c
        save(im, "button_%s.png" % state)


def quill():
    rows = [
        "..........KK",
        ".........KWK",
        "........KWWK",
        ".......KWWK.",
        "......KWWK..",
        ".....KWWK...",
        "....KWWK....",
        "...KWWK.....",
        "...KWK......",
        "..KGK.......",
        ".KGK........",
        "KK..........",
    ]
    im = Image.new("RGBA", (12, 12), (0, 0, 0, 0))
    px = im.load()
    pal = {"K": INK, "W": (244, 236, 220, 255), "G": GOLD[2] + (255,)}
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in pal:
                px[x, y] = pal[ch]
    save(im, "quill.png")


def bookmark():
    # A red ribbon hanging down with a notched tail (9-slice: 4 px sides,
    # 3 px top, 7 px bottom tail).
    W, H = 20, 22
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    red, light, dark = (168, 34, 40), (206, 70, 70), (120, 20, 28)
    for y in range(H):
        for x in range(W):
            notch = y >= H - 6 and abs(x - (W - 1) / 2.0) < (y - (H - 7))
            if notch:
                continue
            edge = x in (0, W - 1) or y == 0 or y == H - 1 or (y >= H - 6 and abs(x - (W - 1) / 2.0) < (y - (H - 7)) + 1)
            if edge:
                px[x, y] = INK
            elif x == 1:
                px[x, y] = light + (255,)
            elif x == W - 2:
                px[x, y] = dark + (255,)
            elif x in (3, W - 4) and (y // 2) % 2 == 0:
                px[x, y] = GOLD[1] + (255,)
            else:
                px[x, y] = red + (255,)
    save(im, "bookmark.png")


frame()
shelf()
spines()
button()
quill()
bookmark()
print("ok")
