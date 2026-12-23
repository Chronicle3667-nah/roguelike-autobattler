"""Hand-drawn battlefield grounds and slot tiles, one set per act element
(Chronicle 2026-12-23). Ground covers board x -330..330, y -290..390 at
half scale (330x340 px, shown at 2x). Slot tiles are 26x26 (2x = the 52 px
slot): <element>_slot.png, plus a gold-rimmed <element>_leader.png.
python tools/make_fields.py -> Sprites/UI/fields/"""
import os, random, math
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "Sprites", "UI", "fields")
W, H = 330, 340
INK = (14, 11, 20, 255)


def c(t):
    return t + (255,) if len(t) == 3 else t


def noise_ground(px, base, seed, spots):
    rnd = random.Random(seed)
    for y in range(H):
        for x in range(W):
            px[x, y] = c(base[0])
    # soft solid patches of the other shades, ragged only at the rim
    for _ in range(150):
        cx, cy, r = rnd.randrange(W), rnd.randrange(H), rnd.randint(4, 12)
        col = c(rnd.choice(base[1:]))
        for y in range(max(0, cy - r), min(H, cy + r)):
            for x in range(max(0, cx - r), min(W, cx + r)):
                d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
                if d < r - 2 or (d < r and rnd.random() < 0.4):
                    px[x, y] = col
    for _ in range(spots[0]):
        px[rnd.randrange(W), rnd.randrange(H)] = c(spots[1])


def plates(px, rnd, n, crack, edge_hi, shades, glow=None):
    """Voronoi plates: cells shaded a little apart, cracks where two cells
    meet; glow lines some cracks (lava)."""
    pts = [(rnd.uniform(-20, W + 20), rnd.uniform(-20, H + 20)) for _ in range(n)]
    hot = set(rnd.sample(range(n), n // 3)) if glow else set()
    shade = [rnd.choice(shades) for _ in range(n)]
    for y in range(H):
        for x in range(W):
            ds = sorted(((x - p[0]) ** 2 + (y - p[1]) ** 2, i) for i, p in enumerate(pts[:]))[:2]
            d0, d1 = ds[0][0] ** 0.5, ds[1][0] ** 0.5
            i = ds[0][1]
            if d1 - d0 < 1.3:
                px[x, y] = c(glow if (glow and (i in hot or ds[1][1] in hot) and d1 - d0 < 0.9) else crack)
            elif d1 - d0 < 2.6 and glow and (i in hot or ds[1][1] in hot):
                px[x, y] = c((120, 40, 24))
            elif d1 - d0 < 2.4:
                px[x, y] = c(edge_hi)
            else:
                base = px[x, y]
                s = shade[i]
                px[x, y] = (max(0, min(255, base[0] + s)), max(0, min(255, base[1] + s)), max(0, min(255, base[2] + s)), 255)


def walk(px, rnd, x, y, steps, col, glow=None, dx_bias=1):
    for _ in range(steps):
        if 0 <= x < W and 0 <= y < H:
            px[x, y] = c(col)
            if glow and rnd.random() < 0.25 and 0 <= y - 1 < H:
                px[x, y - 1] = c(glow)
        x += rnd.choice((dx_bias, dx_bias, 0, -dx_bias if rnd.random() < 0.1 else dx_bias))
        y += rnd.choice((-1, 0, 0, 1))


def blob(px, rnd, cx, cy, rx, ry, fill, rim):
    for y in range(cy - ry - 1, cy + ry + 2):
        for x in range(cx - rx - 1, cx + rx + 2):
            if not (0 <= x < W and 0 <= y < H):
                continue
            d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 + rnd.uniform(-0.08, 0.08)
            if d < 0.8:
                px[x, y] = c(fill)
            elif d < 1.0:
                px[x, y] = c(rim)


def fire():
    im = Image.new("RGBA", (W, H)); px = im.load(); rnd = random.Random(11)
    noise_ground(px, [(38, 30, 34), (48, 38, 40), (30, 24, 28), (56, 42, 40)], 1, (500, (90, 50, 36)))
    plates(px, rnd, 70, (18, 14, 18), (60, 48, 50), (-6, 0, 4, 8), glow=(232, 96, 32))
    for _ in range(40):
        x, y = rnd.randrange(W), rnd.randrange(H)
        px[x, y] = c((255, 196, 90))
    return im


def water():
    im = Image.new("RGBA", (W, H)); px = im.load(); rnd = random.Random(12)
    noise_ground(px, [(176, 160, 120), (164, 148, 110), (188, 174, 134), (150, 136, 100)], 2, (400, (204, 192, 150)))
    for _ in range(18):
        blob(px, rnd, rnd.randrange(W), rnd.randrange(H), rnd.randint(6, 20), rnd.randint(4, 12), (56, 118, 160), (110, 170, 196))
    for y in range(H):
        for x in range(0, 14 + int(4 * math.sin(y / 9))):
            px[x, y] = c((44, 96, 140))
        for x in range(W - 14 - int(4 * math.sin(y / 7)), W):
            px[x, y] = c((44, 96, 140))
    for _ in range(80):
        px[rnd.randrange(W), rnd.randrange(H)] = c((232, 244, 248))
    return im


def wind():
    im = Image.new("RGBA", (W, H)); px = im.load(); rnd = random.Random(13)
    noise_ground(px, [(78, 128, 70), (90, 142, 78), (68, 114, 62), (102, 152, 86)], 3, (300, (130, 176, 104)))
    for _ in range(420):  # bent grass tufts
        x, y = rnd.randrange(W - 3), rnd.randrange(2, H)
        px[x, y] = c((60, 100, 54)); px[x + 1, y - 1] = c((120, 170, 98)); px[x + 2, y - 2] = c((150, 196, 120))
    for y in range(H):  # cloud drop at the sides
        for x in list(range(0, 10 + int(3 * math.sin(y / 6)))) + list(range(W - 10 - int(3 * math.cos(y / 5)), W)):
            px[x, y] = c((214, 230, 236) if (x + y) % 5 else (236, 246, 250))
    return im


def earth():
    im = Image.new("RGBA", (W, H)); px = im.load(); rnd = random.Random(14)
    noise_ground(px, [(120, 104, 82), (110, 94, 74), (130, 114, 90), (100, 86, 68)], 4, (300, (88, 74, 58)))
    plates(px, rnd, 120, (78, 64, 50), (142, 126, 100), (-8, -3, 0, 5))
    for _ in range(60):
        blob(px, rnd, rnd.randrange(W), rnd.randrange(H), rnd.randint(2, 6), rnd.randint(2, 4), (92, 128, 56), (70, 104, 44))
    return im


def thunder():
    im = Image.new("RGBA", (W, H)); px = im.load(); rnd = random.Random(15)
    noise_ground(px, [(52, 52, 66), (44, 44, 58), (60, 60, 76), (38, 38, 50)], 5, (300, (80, 80, 100)))
    for _ in range(26):
        blob(px, rnd, rnd.randrange(W), rnd.randrange(H), rnd.randint(4, 12), rnd.randint(2, 6), (40, 44, 70), (70, 76, 112))
    plates(px, rnd, 60, (28, 28, 38), (70, 70, 88), (-5, 0, 3, 7))
    for _ in range(70):
        x, y = rnd.randrange(W), rnd.randrange(H - 3)
        px[x, y] = c((150, 160, 200)); px[x, y + 1] = c((110, 120, 160))
    return im


SLOT = {  # fill, light rim, dark rim, accent
    "fire": ((34, 26, 32), (110, 70, 60), (14, 10, 14), (255, 140, 50)),
    "water": ((120, 130, 136), (186, 196, 200), (70, 78, 86), (140, 210, 236)),
    "wind": ((150, 150, 140), (204, 204, 190), (96, 98, 90), (168, 232, 190)),
    "earth": ((148, 130, 104), (190, 172, 140), (92, 78, 60), (112, 152, 58)),
    "thunder": ((84, 88, 106), (170, 176, 196), (40, 42, 56), (248, 208, 58)),
}


def slot(name, leader):
    fill, hi, lo, acc = SLOT[name]
    S = 26
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0)); px = im.load(); rnd = random.Random(len(name))
    round_ = name in ("water", "wind")
    for y in range(S):
        for x in range(S):
            if round_:
                d = math.hypot(x - 12.5, y - 12.5)
                inside, edge = d < 12.4, d >= 11.2
                upper = (x + y) < 25
            else:
                cut = 3 if name in ("fire", "thunder") else 1
                inside = min(x, S - 1 - x) + min(y, S - 1 - y) >= cut
                edge = min(x, y, S - 1 - x, S - 1 - y) == 0 or min(x, S - 1 - x) + min(y, S - 1 - y) == cut
                upper = y < 2 or x < 2
            if not inside:
                continue
            if edge:
                px[x, y] = INK
            elif upper and (min(x, y) < 3 or round_ and math.hypot(x - 12.5, y - 12.5) > 9.8):
                px[x, y] = c(hi)
            elif (not upper) and (round_ and math.hypot(x - 12.5, y - 12.5) > 9.8 or not round_ and max(x, y) > S - 4):
                px[x, y] = c(lo)
            else:
                px[x, y] = c(fill) if rnd.random() > 0.08 else c(lo)
    # element mark in the middle-ish
    if name == "fire":
        for i, (x, y) in enumerate(((7, 16), (9, 15), (10, 13), (12, 12), (14, 12), (15, 10), (17, 9))):
            px[x, y] = c(acc)
    elif name == "thunder":
        for x, y in ((6, 6), (19, 6), (6, 19), (19, 19)):
            px[x, y] = c(acc)
        for i in range(8, 18):
            px[i, 12] = c((60, 64, 86))
    elif name == "earth":
        for x, y in ((5, 18), (6, 18), (6, 19), (19, 5), (20, 6)):
            px[x, y] = c(acc)
    else:
        for a in range(0, 360, 30):
            x = round(12.5 + 7 * math.cos(math.radians(a))); y = round(12.5 + 7 * math.sin(math.radians(a)))
            if a % 60 == 0:
                px[x, y] = c(acc)
    if leader:
        gold, gold_hi = (196, 150, 48, 255), (255, 228, 130, 255)
        for y in range(S):
            for x in range(S):
                if px[x, y] == INK:
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        nx, ny = x + dx, y + dy
                        if 0 <= nx < S and 0 <= ny < S and px[nx, ny][3] and px[nx, ny] != INK:
                            px[nx, ny] = gold_hi if (nx + ny) < S else gold
    return im


for name, fn in (("fire", fire), ("water", water), ("wind", wind), ("earth", earth), ("thunder", thunder)):
    fn().save(os.path.join(OUT, name + "_ground.png"))
    slot(name, False).save(os.path.join(OUT, name + "_slot.png"))
    slot(name, True).save(os.path.join(OUT, name + "_leader.png"))
print("ok")
