"""Blacksmith as a forge (Chronicle 2026-12-24): a dark brick wall window
with a soot-stained iron frame and an orange glow at the bottom (9-slice,
16 px border), a wooden weapon rack strip (9-slice, 6 px border), square
rack slots and iron plate buttons (normal, hover, pressed, disabled).
Drawn at 1x with ink outline, saved at 2x.
python tools/make_forge_ui.py -> Sprites/UI/forge/"""
import os
from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "Sprites", "UI", "forge")
INK = (22, 16, 16, 255)
IRON = [(40, 40, 46), (62, 62, 70), (88, 88, 98), (120, 120, 132)]
BRICK = [(34, 22, 22), (52, 32, 30), (66, 40, 36)]
MORTAR = (22, 16, 16)
WOOD = [(74, 46, 28), (98, 62, 36), (122, 80, 46), (150, 102, 60), (176, 126, 76)]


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
            if d < 7:
                # iron band with rivets, soot towards the inside
                c = IRON[3] if d == 1 else (IRON[0] if d == 6 else IRON[2 if d < 4 else 1])
                if (x + y * 3) % 9 == 0 and d > 2:
                    c = IRON[0]
                px[x, y] = c + (255,)
            else:
                # brick wall: 8x4 bricks, offset rows
                row = y // 4
                lx = (x + (4 if row % 2 else 0)) % 8
                if y % 4 == 3 or lx == 7:
                    c = MORTAR
                else:
                    c = BRICK[(x * 3 + row * 5) % 3 if (x + row) % 4 else 0]
                px[x, y] = c + (255,)
    for rx, ry in ((3, 3), (S - 4, 3), (3, S - 4), (S - 4, S - 4), (S // 2, 3), (S // 2, S - 4), (3, S // 2), (S - 4, S // 2)):
        px[rx, ry] = IRON[3] + (255,)
        px[rx + 1, ry + 1] = INK
    # warm glow rising from the bottom (on the bricks only)
    for y in range(7, S - 7):
        for x in range(7, S - 7):
            # only in the bottom border slice, so it tiles along the edge
            t = max(0.0, (y - (S - B - 1)) / 9.0)
            if t > 0:
                r, g, b, a = px[x, y]
                px[x, y] = (min(255, int(r + 120 * t)), min(255, int(g + 46 * t)), int(b + 6 * t), a)
    save(im, "frame.png")


def rack():
    W, H = 24, 24
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    for y in range(H):
        for x in range(W):
            if x in (0, W - 1) or y in (0, H - 1):
                px[x, y] = INK
                continue
            d = min(x, y, W - 1 - x, H - 1 - y)
            if d < 3:
                c = WOOD[4] if d == 1 else WOOD[3]
            else:
                c = WOOD[0] if y % 6 == 2 else (WOOD[1] if (x * 5 + y) % 13 < 2 else WOOD[2])
            px[x, y] = c + (255,)
    for nx, ny in ((2, 2), (W - 3, 2), (2, H - 3), (W - 3, H - 3)):
        px[nx, ny] = IRON[3] + (255,)
    save(im, "rack.png")


def slot():
    for state in ("normal", "hover", "pressed"):
        S = 20
        im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        px = im.load()
        rim = {"normal": IRON[2], "hover": (210, 150, 70), "pressed": (255, 196, 90)}[state]
        for y in range(S):
            for x in range(S):
                if x in (0, S - 1) or y in (0, S - 1):
                    px[x, y] = INK
                elif min(x, y, S - 1 - x, S - 1 - y) == 1:
                    px[x, y] = rim + (255,)
                elif min(x, y, S - 1 - x, S - 1 - y) == 2:
                    px[x, y] = IRON[0] + (255,)
                else:
                    px[x, y] = (30, 24, 26, 255) if state != "pressed" else (58, 36, 24, 255)
        save(im, "slot_%s.png" % state)


def plate():
    for state in ("normal", "hover", "pressed", "disabled"):
        W, H = 24, 16
        im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        px = im.load()
        base = {"normal": IRON[2], "hover": IRON[3], "pressed": IRON[1], "disabled": IRON[1]}[state]
        for y in range(H):
            for x in range(W):
                if (x in (0, W - 1)) and (y in (0, H - 1)):
                    continue
                if x in (0, W - 1) or y in (0, H - 1):
                    c = INK
                elif y == 1 and state != "pressed":
                    c = IRON[3] + (255,) if state != "hover" else (170, 170, 184, 255)
                elif y == H - 2:
                    c = IRON[0] + (255,)
                else:
                    c = (IRON[1] if (x * 7 + y * 3) % 11 < 2 else base) + (255,)
                px[x, y] = c
        if state == "pressed":
            # heated: orange edge
            for x in range(1, W - 1):
                px[x, H - 2] = (230, 120, 40, 255)
                px[x, 1] = (120, 60, 30, 255)
        for rx in (2, W - 3):
            px[rx, 3] = IRON[3] + (255,) if state != "disabled" else IRON[2] + (255,)
            px[rx, H - 4] = IRON[3] + (255,) if state != "disabled" else IRON[2] + (255,)
        save(im, "plate_%s.png" % state)


frame()
rack()
slot()
plate()
print("ok")
