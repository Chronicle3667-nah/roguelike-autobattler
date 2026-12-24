"""Research Center as a scholar's study (Chronicle 2026-12-24): a dark
wood bookshelf frame (rows of book spines in the top and bottom border)
around a green leather desk top (9-slice, 16 px border), wax seal badges
(on, off), brass-edged tabs and buttons (normal, hover, pressed, disabled)
and ribbon bookmarks (empty, full, ghost, too big) for the capacity bar.
Drawn at 1x with ink outline, saved at 2x.
python tools/make_study_ui.py -> Sprites/UI/study/"""
import os
from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "Sprites", "UI", "study")
INK = (28, 18, 14, 255)
WOOD = [(46, 26, 16), (62, 36, 22), (80, 48, 28), (102, 64, 38), (126, 82, 50)]
LEATHER = [(30, 58, 40), (38, 70, 48), (44, 80, 54)]
BRASS = [(110, 80, 30), (168, 128, 52), (214, 172, 80), (246, 214, 130)]
BOOKS = [(140, 44, 40), (52, 82, 130), (70, 110, 60), (150, 110, 50), (100, 60, 110), (60, 100, 104)]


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
                c = WOOD[4] if d == 1 else (WOOD[0] if d == 9 else WOOD[2 if (x * 3 + y * 5) % 11 > 1 else 1])
                px[x, y] = c + (255,)
            elif d == 10:
                px[x, y] = (18, 34, 24, 255)
            else:
                c = LEATHER[1]
                if (x * 7 + y * 13) % 17 == 0:
                    c = LEATHER[0]
                elif (x * 5 + y * 3) % 23 == 0:
                    c = LEATHER[2]
                px[x, y] = c + (255,)
    # shelves of book spines in the top and bottom border (rows 3..8)
    for band in (range(3, 9), range(S - 9, S - 3)):
        x = 3
        i = 0
        while x < S - 3:
            w = 2 + (i * 7) % 2
            h = 4 + (i * 5) % 3
            color = BOOKS[(i * 5) % len(BOOKS)]
            ys = list(band)
            for bx in range(x, min(x + w, S - 3)):
                for by in ys[len(ys) - h:]:
                    px[bx, by] = color + (255,)
                px[bx, ys[len(ys) - h]] = tuple(min(255, c + 40) for c in color) + (255,)
            if x + w < S - 3:
                for by in ys[len(ys) - h:]:
                    px[x + w, by] = INK
            x += w + 1
            i += 1
        for bx in range(3, S - 3):
            px[bx, list(band)[-1] + 1] = WOOD[0] + (255,)
    for rx, ry in ((2, 2), (S - 3, 2), (2, S - 3), (S - 3, S - 3)):
        px[rx, ry] = BRASS[2] + (255,)
    save(im, "frame.png")


def seal():
    rows = [
        "....KKKK....",
        "..KKRRRRKK..",
        ".KRRRLLRRRK.",
        ".KRLRRRRLRK.",
        "KRRRRRRRRRRK",
        "KRLRRRRRRLRK",
        "KRRRRDDRRRRK",
        "KRLRRDDRRLRK",
        ".KRRRRRRRRK.",
        ".KRLRRRRLRK.",
        "..KKRRRRKK..",
        "....KKKK....",
    ]
    for state in ("on", "off"):
        im = Image.new("RGBA", (12, 12), (0, 0, 0, 0))
        px = im.load()
        pal = {"K": INK, "R": (176, 40, 40, 255), "L": (220, 90, 80, 255), "D": (120, 24, 24, 255)}
        if state == "off":
            pal = {"K": (90, 74, 60, 200), "R": (0, 0, 0, 0), "L": (0, 0, 0, 0), "D": (90, 74, 60, 120)}
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch in pal and pal[ch][3]:
                    px[x, y] = pal[ch]
        save(im, "seal_%s.png" % state)


def brass(name, W, H, fill):
    for state in ("normal", "hover", "pressed", "disabled"):
        im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        px = im.load()
        base = {"normal": fill[1], "hover": fill[2], "pressed": fill[0], "disabled": (70, 70, 70)}[state]
        rim = BRASS[3] if state == "hover" else (BRASS[2] if state != "disabled" else (120, 120, 120))
        for y in range(H):
            for x in range(W):
                if (x in (0, W - 1)) and (y in (0, H - 1)):
                    continue
                if x in (0, W - 1) or y in (0, H - 1):
                    px[x, y] = INK
                elif min(x, y, W - 1 - x, H - 1 - y) == 1:
                    px[x, y] = (rim if state != "pressed" else BRASS[1]) + (255,)
                elif y == H - 3 and state != "pressed":
                    px[x, y] = tuple(max(0, c - 18) for c in base) + (255,)
                else:
                    px[x, y] = base + (255,)
        for rx, ry in ((2, 2), (W - 3, 2), (2, H - 3), (W - 3, H - 3)):
            px[rx, ry] = BRASS[3] + (255,) if state != "disabled" else (150, 150, 150, 255)
        save(im, "%s_%s.png" % (name, state))


def bookmark():
    """Capacity bookmarks (Chronicle 2026-12-24): a ribbon with a notched
    tail hanging from a brass clip. Empty is a faint outline."""
    rows = [
        ".BBBBBB.",
        "BbbbbbbB",
        ".KRRRRK.",
        ".KRLRRK.",
        ".KRLRRK.",
        ".KRLRRK.",
        ".KRLRRK.",
        ".KRLRRK.",
        ".KRLRRK.",
        ".KRLRRK.",
        ".KRLRRK.",
        ".KRLRRK.",
        ".KRRRRK.",
        ".KRKKRK.",
        ".KK..KK.",
        "........",
    ]
    ribbons = {
        "full": [(150, 36, 40), (204, 74, 70)],
        "ghost": [(64, 130, 70), (120, 190, 120)],
        "over": [(210, 60, 40), (255, 130, 100)],
    }
    for state in ("empty", "full", "ghost", "over"):
        im = Image.new("RGBA", (8, 16), (0, 0, 0, 0))
        px = im.load()
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                c = None
                if ch == "B":
                    c = BRASS[1] + (255,) if state != "empty" else (120, 100, 70, 140)
                elif ch == "b":
                    c = BRASS[3] + (255,) if state != "empty" else (120, 100, 70, 140)
                elif ch == "K":
                    c = INK if state != "empty" else (120, 100, 70, 160)
                elif ch in "RL" and state != "empty":
                    c = (ribbons[state][1] if ch == "L" else ribbons[state][0]) + (255,)
                if c:
                    px[x, y] = c
        save(im, "bookmark_%s.png" % state)


def inset():
    """Box for the codex side (Chronicle 2026-12-24): darker tooled
    leather with a brass rim and corner studs, 9-slice with a 6 px border."""
    S = 24
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    px = im.load()
    for y in range(S):
        for x in range(S):
            if (x in (0, S - 1)) and (y in (0, S - 1)):
                continue
            d = min(x, y, S - 1 - x, S - 1 - y)
            if d == 0:
                c = INK
            elif d == 1:
                c = BRASS[2] + (255,)
            elif d == 2:
                c = BRASS[0] + (255,)
            elif d == 3:
                c = (14, 28, 20, 255)
            elif d == 4:
                # tooled line
                c = (60, 96, 66, 255) if (x + y) % 2 == 0 else (24, 46, 32, 255)
            else:
                c = (24, 46, 32, 255) if (x * 7 + y * 13) % 17 else (20, 40, 28, 255)
            px[x, y] = c
    for sx, sy in ((2, 2), (S - 3, 2), (2, S - 3), (S - 3, S - 3)):
        px[sx, sy] = BRASS[3] + (255,)
    save(im, "inset.png")


frame()
inset()
seal()
brass("tab", 20, 14, [(60, 40, 26), (86, 58, 34), (108, 74, 44)])
brass("button", 24, 16, [(120, 86, 34), (176, 136, 58), (204, 164, 78)])
bookmark()
print("ok")
