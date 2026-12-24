"""Summoning Gate window (Chronicle 2026-12-24): a dark stone portal frame
with glowing rune marks (9-slice, 16 px border at 1x), and skull pips for
Ascension (lit / unlit). Drawn at 1x with ink outline, saved at 2x.
python tools/make_gate_ui.py -> Sprites/UI/gate/"""
import os
import random
from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "Sprites", "UI", "gate")
INK = (12, 10, 18, 255)
STONE = [(52, 54, 72), (70, 72, 94), (88, 92, 116), (112, 116, 140)]
INSIDE = (14, 12, 24, 255)
RUNE = (120, 220, 255)
RUNE_HI = (220, 250, 255)
rng = random.Random(3)


def save(im, name):
    im.resize((im.width * 2, im.height * 2), Image.NEAREST).save(os.path.join(OUT, name))


def frame():
    S, B = 48, 16
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    px = im.load()
    for y in range(S):
        for x in range(S):
            inner = B <= x < S - B and B <= y < S - B
            if inner:
                px[x, y] = INSIDE
                continue
            d = min(x, y, S - 1 - x, S - 1 - y)
            if d == 0 or d == B - 1:
                px[x, y] = INK
                continue
            # stone blocks 8 px with mortar lines
            bx = (x + (4 if (y // 8) % 2 else 0)) % 8
            by = y % 8
            if bx == 0 or by == 0:
                px[x, y] = STONE[0] + (255,)
            else:
                shade = 2 if by < 3 else 1
                if by == 1 or bx == 1:
                    shade = 3
                if rng.random() < 0.06:
                    shade = max(1, shade - 1)
                px[x, y] = STONE[shade] + (255,)
    # rune marks: centred on each side's middle section (tiles), and in corners
    runes = [
        [(0, 0), (0, 1), (0, 2), (1, 1), (2, 0), (2, 2)],
        [(1, 0), (0, 1), (2, 1), (1, 2), (1, 1)],
        [(0, 0), (1, 1), (2, 2), (0, 2), (2, 0)],
    ]
    def rune(cx, cy, r):
        for dx, dy in runes[r % 3]:
            px[cx + dx, cy + dy] = RUNE + (255,)
        px[cx + 1, cy + 1] = RUNE_HI + (255,)
    for cx, cy in ((5, 5), (S - 8, 5), (5, S - 8), (S - 8, S - 8)):
        rune(cx, cy, 1)
    save(im, "frame.png")


def skull(lit):
    im = Image.new("RGBA", (12, 12), (0, 0, 0, 0))
    px = im.load()
    bone = (236, 228, 208) if lit else (92, 92, 110)
    shade = (196, 178, 150) if lit else (70, 70, 86)
    eye = (220, 60, 50) if lit else (30, 28, 40)
    rows = ["..XXXXXX....", ".XooooooX...", "XooooooooX..", "XoEEooEEoX..", "XoEEooEEoX..",
            "XooooNoooX..", ".XooooooX...", "..XsXsXsX...", "..XXXXXX...."]
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            c = {"X": INK, "o": bone + (255,), "E": eye + (255,), "N": INK, "s": shade + (255,)}.get(ch)
            if c:
                px[x + 1, y + 1] = c
    save(im, "skull_on.png" if lit else "skull_off.png")


frame()
skull(True)
skull(False)
print("ok")
