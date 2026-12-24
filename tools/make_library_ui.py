"""Library as a grand library (Chronicle 2026-12-24): a carved dark wood
frame with arched shelf niches in the top border around a deep red velvet
centre (9-slice, 16 px border), a shelf back with a plank (9-slice), a
gold-tooled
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
button()
quill()
bookmark()
print("ok")


# --- Perk icons and themed book spines (Chronicle 2026-12-24) ---------------
# Each perk gets its own 16x16 icon and a spine in the same colours, with a
# small motif from the icon tooled in the cover's corners.

ICONS = {
    "extra_life": ([
        "................",
        "..KKK....KKK....",
        ".KRRRK..KRRRK...",
        "KRLLRRKKRRRRRK..",
        "KRLRRRRRRRRRRK..",
        "KRRRRRRRRRRRRK..",
        "KRRRRRRRRRRRDK..",
        ".KRRRRRRRRRDK...",
        "..KRRRRRRRDK....",
        "...KRRRRRDK.....",
        "....KRRRDK......",
        ".....KRDK.......",
        "......KK........",
        "................",
        "................",
        "................",
    ], {"R": (214, 52, 60), "L": (255, 150, 150), "D": (150, 28, 40)}),
    "forge_capacity": ([
        "................",
        "...KKKKKKK......",
        "..KSSSSSSSK.....",
        "..KSLLLLLSK.....",
        "...KKKWKKK......",
        "......WK........",
        "......WK........",
        ".KKKKKWKKKKKK...",
        "KIIIIIIIIIIIIK..",
        "KILLLLLLLLLLIK..",
        ".KIIIIIIIIIIK...",
        "...KIIIIIIK.....",
        "...KIIIIIIK.....",
        "..KIIIIIIIIK....",
        "..KKKKKKKKKK....",
        "................",
    ], {"S": (160, 160, 172), "L": (220, 220, 230), "W": (150, 100, 56), "I": (84, 86, 96)}),
    "mutation_reroll": ([
        "................",
        "....KKKKKKKK....",
        "...KPPPPPPPPK...",
        "..KPLPPPPPPGPK..",
        "..KPPWPPPPPPPK..",
        "..KPPPPPPPPPPK..",
        "..KPPPPWWPPPPK..",
        "..KPPPPWWPPPPK..",
        "..KPPPPPPPPPPK..",
        "..KPPPPPPPPWPK..",
        "..KGPPPPPPPPPK..",
        "...KPPPPPPPPK...",
        "....KKKKKKKK....",
        "..GG......GG....",
        "...GGGGGGGG.....",
        "................",
    ], {"P": (120, 64, 160), "L": (176, 120, 220), "W": (244, 236, 255), "G": (110, 220, 120)}),
    "research_capacity": ([
        "................",
        "....KKKK........",
        "...KGGGGK.......",
        "..KGLLGGGK......",
        "..KGLGGGGK......",
        "..KGGGGGGK......",
        "..KGGGGGGK......",
        "...KGGGGK.......",
        "....KKKKBK......",
        "........KBK.....",
        ".........KBK....",
        "..........KBK...",
        "...........KBK..",
        "............KK..",
        "................",
        "................",
    ], {"G": (120, 200, 210), "L": (220, 250, 255), "B": (176, 126, 60)}),
    "free_refresh": ([
        "................",
        ".....KKKKK......",
        "...KKBBBBBKK.K..",
        "..KBBKKKKKBBKBK.",
        ".KBBK.....KBBBK.",
        ".KBK.....KBBBBK.",
        "KBBK.....KKKKK..",
        "KBK.............",
        ".............KBK",
        "..KKKKK.....KBBK",
        ".KBBBBK.....KBK.",
        ".KBBBK.....KBBK.",
        ".KBKBBKKKKKBBK..",
        "..K.KKBBBBBKK...",
        "......KKKKK.....",
        "................",
    ], {"B": (90, 170, 240)}),
    "fair_price": ([
        "................",
        "......KKK.......",
        ".....KTTTK......",
        "......KTK.......",
        ".....KKKKK......",
        "....KTTTTTK.....",
        "...KTTLTTTTK....",
        "..KTTLTTTTTTK...",
        "..KTTTTTTKKKKK..",
        "..KTTTTTKYYYYYK.",
        "..KTTTTTKYLYYYK.",
        "...KTTTTKYYYYYK.",
        "....KKKKKKKKKKK.",
        "................",
        "................",
        "................",
    ], {"T": (176, 126, 70), "L": (226, 180, 120), "Y": (246, 206, 80)}),
    "essence_bonus": ([
        "................",
        ".......KK.......",
        "......KLVK......",
        ".....KLVVVK.....",
        "....KLLVVVVK....",
        "...KLLVVVVVDK...",
        "...KLVVVVVVDK...",
        "...KLVVVVVDDK...",
        "...KVVVVVVDDK...",
        "....KVVVVDDK....",
        ".....KVVDDK.....",
        "......KVDK......",
        ".......KK.......",
        "..W..........W..",
        ".WWW........WWW.",
        "..W..........W..",
    ], {"V": (170, 100, 220), "L": (230, 190, 255), "D": (110, 56, 150), "W": (255, 250, 220)}),
    "icon_legend": ([
        "................",
        ".KKKKKK.KKKKKK..",
        "KPPPPPPKPPPPPPK.",
        "KPIIIPPKPPKKKPK.",
        "KPPPPPPKPKPPPKK.",
        "KPIIIIPKPPPPKPK.",
        "KPPPPPPKPPPKPPK.",
        "KPIIIPPKPPPKPPK.",
        "KPPPPPPKPPPPPPK.",
        "KPIIIIPKPPPKPPK.",
        "KPPPPPPKPPPPPPK.",
        "KKKKKKKKKKKKKKK.",
        "................",
        "................",
        "................",
        "................",
    ], {"P": (244, 232, 200), "I": (120, 100, 80)}),
}

# Spine palette per perk: leather, light edge, dark edge, band, motif colour.
SPINES = {
    "extra_life": ((150, 30, 40), (190, 60, 66), (104, 18, 28), GOLD[1], (210, 70, 80)),
    "forge_capacity": ((64, 66, 76), (98, 100, 112), (40, 40, 48), (230, 120, 40), (120, 122, 134)),
    "mutation_reroll": ((92, 48, 128), (124, 80, 160), (60, 30, 90), (110, 220, 120), (140, 90, 180)),
    "research_capacity": ((40, 94, 104), (66, 130, 140), (24, 64, 72), GOLD[1], (90, 160, 170)),
    "free_refresh": ((40, 76, 140), (70, 110, 180), (24, 48, 100), (200, 220, 250), (80, 130, 210)),
    "fair_price": ((122, 82, 40), (160, 116, 64), (84, 54, 26), (246, 206, 80), (170, 126, 64)),
    "essence_bonus": ((70, 40, 110), (104, 70, 150), (44, 24, 76), (230, 190, 255), (130, 80, 190)),
    "icon_legend": ((92, 64, 44), (124, 92, 66), (62, 42, 28), GOLD[1], (130, 100, 74)),
}

# 3x3 motif stamped down the spine centre.
MOTIFS = {
    "extra_life": ["X.X", "XXX", ".X."],
    "forge_capacity": [".X.", "X.X", ".X."],
    "mutation_reroll": ["X..", ".X.", "..X"],
    "research_capacity": [".X.", "XXX", ".X."],
    "free_refresh": ["XX.", "X..", "..."],
    "fair_price": [".X.", "X.X", ".X."],
    "essence_bonus": [".X.", "XXX", ".X."],
    "icon_legend": ["XXX", "...", "XX."],
}


def perk_icons():
    for name, (rows, pal) in ICONS.items():
        im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
        px = im.load()
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch == "K":
                    px[x, y] = INK
                elif ch in pal:
                    px[x, y] = pal[ch] + (255,)
        save(im, "icon_%s.png" % name)


def covers():
    # Books standing face out on the shelf (Chronicle 2026-12-24): the front
    # cover in the icon's colours, the binding down the left edge, cream page
    # edges on the right and bottom, gold-tooled corners, a framed title
    # panel and the icon's motif tooled in the corners. Drawn at the book's
    # full size (60x80 at 1x = 120x160 on screen) so nothing stretches.
    W, H = 60, 80
    PAGE, PAGE_DARK = (236, 224, 196), (196, 180, 150)
    for name, (base, light, dark, band, motif_color) in SPINES.items():
        im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        px = im.load()
        motif = MOTIFS[name]
        cw, ch = W - 3, H - 3          # cover size; pages peek out 2 px
        # page block behind the cover (right and bottom)
        for y in range(3, H):
            for x in range(3, W):
                edge = x == W - 1 or y == H - 1
                px[x, y] = INK if edge else ((PAGE_DARK if (x + y) % 2 else PAGE) + (255,))
        for y in range(ch):
            for x in range(cw):
                if x in (0, cw - 1) or y in (0, ch - 1):
                    c = INK
                elif x <= 6:
                    # binding: rounded spine with raised bands
                    c = (dark if x in (1, 6) else light if x == 3 else base)
                    if y % 12 in (5, 6):
                        c = band if y % 12 == 5 else tuple(max(0, v - 50) for v in band)
                    c = c + (255,)
                elif x == 7:
                    c = INK
                elif y == 1 or x == 8:
                    c = light + (255,)
                elif y == ch - 2 or x == cw - 2:
                    c = dark + (255,)
                else:
                    c = base + (255,)
                px[x, y] = c
        # gold tooled border
        for y in range(4, ch - 4):
            for x in range(11, cw - 3):
                if (x in (11, cw - 4) or y in (4, ch - 5)) and (x + y) % 2 == 0:
                    px[x, y] = band + (255,)
        # gold corner pieces
        for cx, cy, dx, dy in ((cw - 2, 1, -1, 1), (cw - 2, ch - 2, -1, -1)):
            for i in range(5):
                px[cx + dx * i, cy] = band + (255,)
                px[cx, cy + dy * i] = band + (255,)
            px[cx + dx, cy + dy] = band + (255,)
        # motif tooled in the four inner corners
        for mx0, my0 in ((14, 7), (cw - 9, 7), (14, ch - 10), (cw - 9, ch - 10)):
            for my in range(3):
                for mx in range(3):
                    if motif[my][mx] == "X":
                        px[mx0 + mx, my0 + my] = motif_color + (255,)
        save(im, "cover_%s.png" % name)


perk_icons()
covers()
