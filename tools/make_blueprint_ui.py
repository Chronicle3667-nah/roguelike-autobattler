"""Builder House as a blueprint table (Chronicle 2026-12-24): a wooden
table frame around a blue blueprint sheet with a faint grid (9-slice, 16 px
border; the 16 px centre tiles), a red push pin and a hammer icon.
Drawn at 1x with ink outline, saved at 2x.
python tools/make_blueprint_ui.py -> Sprites/UI/blueprint/"""
import os
from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "Sprites", "UI", "blueprint")
INK = (35, 24, 20, 255)
WOOD = [(74, 46, 28), (98, 62, 36), (122, 80, 46), (150, 102, 60), (176, 126, 76)]
BLUE = (34, 74, 128)
GRID = (52, 96, 152)
GRID_MAJOR = (66, 114, 172)


def save(im, name):
    im.resize((im.width * 2, im.height * 2), Image.NEAREST).save(os.path.join(OUT, name))


def table():
    S, B = 48, 16
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    px = im.load()
    for y in range(S):
        for x in range(S):
            if x in (0, S - 1) or y in (0, S - 1):
                px[x, y] = INK
                continue
            d = min(x, y, S - 1 - x, S - 1 - y)
            if d < 9:
                # table top boards around the sheet
                if d == 1:
                    c = WOOD[4]
                elif d == 8:
                    c = WOOD[0]
                else:
                    horizontal = min(y, S - 1 - y) <= min(x, S - 1 - x)
                    k = x if horizontal else y
                    c = WOOD[1] if (k * 5 + d * 3) % 13 < 2 else WOOD[2 + (d % 2)]
                px[x, y] = c + (255,)
            elif d == 9:
                px[x, y] = (24, 50, 90, 255)
            else:
                # blueprint sheet with a grid; a major line every 8 px
                c = BLUE
                if (x - 10) % 4 == 0 or (y - 10) % 4 == 0:
                    c = GRID
                if (x - 10) % 8 == 0 or (y - 10) % 8 == 0:
                    c = GRID_MAJOR
                px[x, y] = c + (255,)
    save(im, "table.png")


def pin():
    im = Image.new("RGBA", (7, 8), (0, 0, 0, 0))
    px = im.load()
    rows = ["..KKK..", ".KRRRK.", "KRWRRRK", "KRRRRRK", ".KRRRK.", "..KKK..", "...K...", "...K..."]
    pal = {"K": INK, "R": (196, 52, 44, 255), "W": (250, 200, 190, 255)}
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in pal:
                px[x, y] = pal[ch]
    save(im, "pin.png")


def hammer():
    im = Image.new("RGBA", (12, 12), (0, 0, 0, 0))
    px = im.load()
    rows = [
        "............",
        "..KKKKKK....",
        ".KSSSSSSK...",
        ".KSLLLLSK...",
        "..KKKKWK....",
        ".....KWK....",
        "....KWK.....",
        "...KWK......",
        "..KWK.......",
        ".KWK........",
        ".KK.........",
        "............",
    ]
    pal = {"K": INK, "S": (150, 150, 162, 255), "L": (210, 210, 220, 255), "W": (176, 126, 76, 255)}
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in pal:
                px[x, y] = pal[ch]
    save(im, "hammer.png")


table()
pin()
hammer()
print("ok")
