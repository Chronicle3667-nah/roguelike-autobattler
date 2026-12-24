"""Village map as an unrolled parchment scroll and wooden touch controls
(Chronicle 2026-12-24): scroll.png (9-slice: wooden rollers in the left and
right borders, paper in the middle), seal.png (red wax seal with an X, the
map's Close), round wooden touch buttons with carved arrows and wooden sign
buttons for Run and Interact. Drawn at 1x with ink outlines, saved at 2x.
python tools/make_village_map_ui.py -> Sprites/UI/village_map/"""
import os
from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "Sprites", "UI", "village_map")
INK = (35, 24, 20, 255)
PAPER = [(222, 202, 160), (236, 220, 182), (246, 234, 204)]
WOOD = [(58, 36, 22), (92, 58, 34), (128, 84, 50), (160, 110, 66), (190, 140, 90)]


def save(im, name):
    im.resize((im.width * 2, im.height * 2), Image.NEAREST).save(os.path.join(OUT, name))


def scroll():
    # 48 x 40; rollers 9 px wide each side, sticking out 3 px above and
    # below the paper (border: 12 left/right, 6 top/bottom).
    W, H, R = 48, 40, 9
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    # paper
    for y in range(3, H - 3):
        for x in range(R - 2, W - R + 2):
            edge = y in (3, H - 4)
            if edge:
                c = INK
            else:
                c = PAPER[2 if (x * 7 + y * 3) % 11 > 2 else 1]
                if y in (4, H - 5):
                    c = PAPER[0]
                # shading where the paper curls into the roller
                if x in (R - 1, W - R) :
                    c = PAPER[0]
                c = c + (255,)
            px[x, y] = c
    # rollers
    for x0 in (0, W - R):
        for y in range(H):
            for x in range(x0, x0 + R):
                dx = x - x0
                knob = y < 3 or y > H - 4
                if knob:
                    # round knobs at both ends (narrower)
                    if dx in (0, R - 1) or (y in (0, H - 1) and dx in (1, R - 2)):
                        continue
                    if y in (0, H - 1) or dx in (1, R - 2):
                        px[x, y] = INK
                    else:
                        px[x, y] = (WOOD[3] if dx < R // 2 else WOOD[2]) + (255,)
                    continue
                if dx in (0, R - 1):
                    px[x, y] = INK
                elif y in (3, H - 4):
                    px[x, y] = INK
                else:
                    shade = [WOOD[1], WOOD[3], WOOD[4], WOOD[3], WOOD[2], WOOD[2], WOOD[1]][dx - 1]
                    if (y * 5 + dx) % 13 == 0:
                        shade = WOOD[1]
                    px[x, y] = shade + (255,)
    save(im, "scroll.png")


def seal():
    S = 16
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    px = im.load()
    red, light, dark = (176, 36, 40), (214, 80, 76), (120, 20, 26)
    c = (S - 1) / 2.0
    for y in range(S):
        for x in range(S):
            # wobbly wax blob
            d = ((x - c) ** 2 + (y - c) ** 2) ** 0.5
            wob = 7.2 + (0.6 if (x * 3 + y * 5) % 7 == 0 else 0)
            if d > wob:
                continue
            if d > wob - 1.1:
                px[x, y] = INK
            elif d > 5.0:
                px[x, y] = (dark if x + y > S else light) + (255,)
            else:
                px[x, y] = red + (255,)
    # pressed X
    for i in range(-3, 4):
        for (x, y) in ((int(c) + i, int(c) + i), (int(c) + i, int(c) - i)):
            px[x, y] = dark + (255,)
            if 0 <= y + 1 < S:
                px[x, y + 1] = light + (255,) if px[x, y + 1] == red + (255,) else px[x, y + 1]
    save(im, "seal.png")


def round_buttons():
    # 40 px at 1x = the 80 px touch button at 2x, no slicing.
    S = 40
    c = (S - 1) / 2.0
    for state in ("normal", "pressed"):
        im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        px = im.load()
        drop = 0 if state == "normal" else 1
        for y in range(S):
            for x in range(S):
                d = ((x - c) ** 2 + (y - c) ** 2) ** 0.5
                if d > 19.5:
                    continue
                if d > 18.5:
                    px[x, y] = INK
                elif d > 16.0:
                    # rim
                    px[x, y] = (WOOD[1] if y > c + drop else WOOD[3]) + (255,)
                else:
                    grain = WOOD[3] if (y * 3 + x // 4) % 7 else WOOD[2]
                    if state == "pressed":
                        grain = tuple(max(0, v - 24) for v in grain)
                    px[x, y] = grain + (255,)
        save(im, "round_%s.png" % state)


def arrows():
    # Carved arrow: dark groove with a light lower lip.
    rows = [
        "......D.....",
        ".....DD.....",
        "....DDD.....",
        "...DDDDDDDDD",
        "..DDDDDDDDDD",
        ".DDDDDDDDDDD",
        "..DDDDDDDDDD",
        "...DDDDDDDDD",
        "....DDD.....",
        ".....DD.....",
        "......D.....",
    ]
    im = Image.new("RGBA", (12, 12), (0, 0, 0, 0))
    px = im.load()
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch == "D":
                px[x, y] = WOOD[0] + (255,)
                if y + 1 < 12 and (y + 1 >= len(rows) or rows[y + 1][x] != "D"):
                    px[x, y + 1] = WOOD[4] + (255,)
    # Saved at 3x: the carving fills more of the 80 px button.
    for name, arrow in (("arrow_left.png", im), ("arrow_right.png", im.transpose(Image.FLIP_LEFT_RIGHT))):
        arrow.resize((36, 36), Image.NEAREST).save(os.path.join(OUT, name))


def signs():
    # Wooden sign board (9-slice, 6 px border): planks with nail heads.
    W, H = 24, 20
    for state in ("normal", "pressed"):
        im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        px = im.load()
        base = [WOOD[3], WOOD[2]] if "green" not in state else [(120, 150, 70), (96, 124, 54)]
        if state.endswith("pressed"):
            base = [tuple(max(0, v - 26) for v in b) for b in base]
        for y in range(H):
            for x in range(W):
                if (x in (0, W - 1)) and (y in (0, H - 1)):
                    continue
                if x in (0, W - 1) or y in (0, H - 1) or y == H // 2:
                    c = INK if y != H // 2 else tuple(max(0, v - 40) for v in base[1]) + (255,)
                elif y == 1:
                    c = tuple(min(255, v + 30) for v in base[0]) + (255,)
                elif y == H - 2:
                    c = tuple(max(0, v - 30) for v in base[1]) + (255,)
                else:
                    c = (base[0] if (x * 5 + y) % 9 else base[1]) + (255,)
                px[x, y] = c
        for (x, y) in ((2, 2), (W - 3, 2), (2, H - 3), (W - 3, H - 3)):
            px[x, y] = (200, 200, 190, 255)
        save(im, "sign_%s.png" % state)


scroll()
seal()
round_buttons()
arrows()
signs()
print("ok")


# --- Run and Interact as round buttons with icons (Chronicle 2026-12-24) ---
BOOT = [
    "....DDDD....",
    "....DDDD....",
    "....DDDD....",
    "....DDDD....",
    "....DDDD....",
    "....DDDDD...",
    "...DDDDDDD..",
    "...DDDDDDDD.",
    "..DDDDDDDDDD",
    "..DDDDDDDDDD",
    "............",
    "D.D.........",
]
HAND = [
    "....D.D.....",
    "...DDDDD.D..",
    "...DDDDDDD..",
    "...DDDDDDD..",
    "D..DDDDDDD..",
    "DD.DDDDDDD..",
    ".DDDDDDDDD..",
    "..DDDDDDDD..",
    "..DDDDDDD...",
    "...DDDDDD...",
    "....DDDD....",
    "....DDDD....",
]


def icon(rows, color, lip, name):
    im = Image.new("RGBA", (12, 12), (0, 0, 0, 0))
    px = im.load()
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch == "D":
                px[x, y] = color + (255,)
                if lip and y + 1 < 12 and rows[y + 1][x] != "D" if y + 1 < len(rows) else False:
                    px[x, y + 1] = lip + (255,)
    im.resize((36, 36), Image.NEAREST).save(os.path.join(OUT, name))


def brass_buttons():
    # Variant B: brass-rimmed medallion with a dark enamel centre.
    S = 40
    c = (S - 1) / 2.0
    for state in ("normal", "pressed"):
        im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        px = im.load()
        for y in range(S):
            for x in range(S):
                d = ((x - c) ** 2 + (y - c) ** 2) ** 0.5
                if d > 19.5:
                    continue
                if d > 18.5 or 14.5 < d <= 15.3:
                    px[x, y] = INK
                elif d > 15.3:
                    gold = [(140, 100, 36), (200, 156, 64), (240, 204, 110)]
                    px[x, y] = gold[2 if y < c - 6 else (1 if y < c + 6 else 0)] + (255,)
                else:
                    base = (44, 60, 82) if state == "normal" else (30, 42, 60)
                    if y < c - 8 and state == "normal":
                        base = (60, 80, 106)
                    px[x, y] = base + (255,)
        save(im, "brass_%s.png" % state)


icon(BOOT, WOOD[0], WOOD[4], "icon_run.png")
icon(HAND, WOOD[0], WOOD[4], "icon_interact.png")
icon(BOOT, (250, 232, 180), None, "icon_run_light.png")
icon(HAND, (250, 232, 180), None, "icon_interact_light.png")
brass_buttons()
