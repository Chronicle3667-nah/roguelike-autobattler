"""Village street backdrop at 2x pixels (Chronicle 2026-12-24: hand-drawn,
chunky 2x like the summoner, three times of day, a sea dock at the east
end). Every image is drawn at art size (1 art pixel = 2 world pixels) and
saved at 2x. The far layer is drawn once per time of day; the mid layer,
props, road and dock are drawn once and tinted in game.
python tools/make_village_backdrop.py -> Sprites/Village/backdrop/

World layout (y 0 = the street's ground line):
far   1280 x 1000 world, from y -1000: sky, sun or moon, clouds, mountains,
      the lake with the lighthouse (lit at dusk). Tiles left to right.
mid   1280 x 320 world, from y -320: shore hills, trees, fence, grass.
road  64 x 64 world tile of cobbles; road_edge 64 x 12 curb stones.
lamp, crate, glow: foreground props. dock: the pier on the sea shore; signs to and from it.
"""
import math, os, random
from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "Sprites", "Village", "backdrop")
INK = (40, 26, 22)

MOODS = {
    "midday": {
        "sky": [(84, 146, 214), (124, 178, 228), (168, 206, 238), (200, 226, 244)],
        "sun": (255, 248, 214), "sun_rim": (255, 236, 170), "sun_y": 120,
        "cloud": (255, 255, 255), "cloud_shade": (214, 228, 242),
        "mount": (124, 140, 176), "mount_dark": (100, 114, 152), "snow": (244, 248, 252),
        "hill": (104, 140, 120), "lake": (70, 128, 186), "glint": (170, 206, 236),
        "lighthouse_lit": False, "stars": False,
    },
    "afternoon": {
        "sky": [(92, 120, 170), (150, 140, 170), (226, 170, 140), (250, 204, 140)],
        "sun": (255, 236, 176), "sun_rim": (255, 196, 110), "sun_y": 34,
        "cloud": (255, 228, 196), "cloud_shade": (236, 178, 162),
        "mount": (136, 116, 146), "mount_dark": (108, 92, 124), "snow": (250, 226, 206),
        "hill": (122, 128, 110), "lake": (96, 128, 166), "glint": (255, 210, 140),
        "lighthouse_lit": False, "stars": False,
    },
    "dusk": {
        "sky": [(30, 30, 72), (66, 50, 104), (150, 78, 112), (226, 122, 104)],
        "sun": (255, 150, 96), "sun_rim": (226, 90, 80), "sun_y": 6,
        "cloud": (176, 102, 136), "cloud_shade": (110, 62, 104),
        "mount": (72, 58, 100), "mount_dark": (54, 42, 82), "snow": (176, 140, 176),
        "hill": (58, 62, 84), "lake": (48, 54, 96), "glint": (240, 130, 100),
        "lighthouse_lit": True, "stars": True,
    },
}

W = 640  # art width of one repeating tile (1280 world)


def save(im, name):
    im.resize((im.width * 2, im.height * 2), Image.NEAREST).save(os.path.join(OUT, name))


def far(name, m):
    H = 500
    im = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    px = im.load()
    rnd = random.Random(7)
    horizon = 335          # world y -330
    lake_bottom = H
    # sky bands with a 4x4 ordered dither between neighbours
    bayer = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
    sky = m["sky"]
    top_sky = 180          # the sky is flat above this (world y -640)
    for y in range(horizon):
        t = max(0.0, (y - top_sky) / (horizon - top_sky))
        f = t * (len(sky) - 1)
        a = int(f)
        b = min(len(sky) - 1, a + 1)
        frac = f - a
        for x in range(W):
            px[x, y] = sky[b if frac * 16 > bayer[y % 4][x % 4] + 0.5 else a] + (255,)
    if m["stars"]:
        for _ in range(70):
            x, y = rnd.randrange(W), rnd.randrange(190, 290)
            px[x, y] = (255, 240, 220, 255) if rnd.random() < 0.7 else (200, 200, 255, 255)
    # mountains: periodic ridge so the tile repeats
    def ridge(x, amp, base, phase):
        return base - amp * (0.55 * math.sin(2 * math.pi * (x / W) * 3 + phase)
                             + 0.3 * math.sin(2 * math.pi * (x / W) * 7 + phase * 2)
                             + 0.15 * math.sin(2 * math.pi * (x / W) * 13))
    # sun (or setting sun) over the lowest valley of the ridge, so the
    # mountains never hide it; sun_y = how high above the valley it sits
    d = ImageDraw.Draw(im)
    sx = max(range(300, 600), key=lambda x: ridge(x, 70, 260, 0.4))
    sy = int(ridge(sx, 70, 260, 0.4)) - m["sun_y"]
    d.ellipse((sx - 22, sy - 22, sx + 22, sy + 22), fill=m["sun_rim"])
    d.ellipse((sx - 18, sy - 18, sx + 18, sy + 18), fill=m["sun"])
    # clouds: flat-bottomed puffs, shade row underneath; wrap around
    def puff(cx, cy, w):
        for i in range(5):
            r = 9 + (i % 2) * 6
            x0 = cx + i * w // 5
            for yy in range(-r, 1):
                for xx in range(-r, r + 1):
                    if xx * xx + yy * yy * 1.6 <= r * r:
                        px[(x0 + xx) % W, cy + yy] = m["cloud"] + (255,)
        for xx in range(cx - 6, cx + w + 6):
            for yy in range(1, 4):
                px[xx % W, cy + yy] = m["cloud_shade"] + (255,)
    for (cx, cy, w) in ((40, 222, 110), (290, 212, 80), (520, 236, 100)):
        puff(cx, cy, w)
    for x in range(W):
        top = int(ridge(x, 70, 260, 0.4))
        for y in range(top, horizon):
            # slopes facing right are in shade
            shade = m["mount_dark"] if ridge(x + 2, 70, 260, 0.4) > ridge(x - 2, 70, 260, 0.4) + 0.5 else m["mount"]
            if y - top < 14 and top < 230:
                shade = m["snow"]
            px[x, y] = shade + (255,)
        px[x, top] = m["mount_dark"] + (255,)
    # near hills on the far shore
    for x in range(W):
        top = int(ridge(x, 16, 322, 2.1))
        for y in range(top, horizon):
            px[x, y] = m["hill"] + (255,)
    # lake
    for y in range(horizon, lake_bottom):
        for x in range(W):
            px[x, y] = m["lake"] + (255,)
    for x in range(W):
        px[x, horizon] = tuple(max(0, c - 30) for c in m["hill"]) + (255,)
    for _ in range(260):
        y = rnd.randrange(horizon + 2, lake_bottom - 1)
        x = rnd.randrange(W)
        near_sun = abs(((x - sx + W // 2) % W) - W // 2) < 40
        c = m["glint"] if near_sun or rnd.random() < 0.25 else tuple(min(255, v + 26) for v in m["lake"])
        for i in range(rnd.randint(2, 6)):
            px[(x + i) % W, y] = c + (255,)
    # reflection column of the sun on the water
    for y in range(horizon + 2, horizon + 70, 3):
        half = 14 - (y - horizon) // 8
        for x in range(sx - half, sx + half):
            if rnd.random() < 0.6:
                px[x % W, y] = m["glint"] + (255,)
    # lighthouse on a rock on the far shore
    lx, base = 150, horizon + 4
    d.polygon([(lx - 14, base + 2), (lx - 6, base - 6), (lx + 18, base - 6), (lx + 26, base + 2)], fill=(90, 84, 92), outline=INK)
    d.rectangle((lx, base - 58, lx + 12, base - 6), fill=(236, 228, 214), outline=INK)
    for yy in (base - 44, base - 26):
        d.rectangle((lx + 1, yy, lx + 11, yy + 5), fill=(186, 60, 52))
    d.rectangle((lx - 2, base - 66, lx + 14, base - 58), fill=(60, 52, 56), outline=INK)
    lamp = (255, 230, 140) if m["lighthouse_lit"] else (190, 200, 210)
    d.rectangle((lx + 2, base - 64, lx + 10, base - 60), fill=lamp)
    d.polygon([(lx - 2, base - 66), (lx + 6, base - 74), (lx + 14, base - 66)], fill=(186, 60, 52), outline=INK)
    if m["lighthouse_lit"]:
        for i in range(1, 60):
            for spread in range(-i // 6, i // 6 + 1):
                x, y = lx + 6 + i, base - 62 + spread
                if 0 <= y < H and rnd.random() < 0.35:
                    c = px[x % W, y]
                    px[x % W, y] = tuple(min(255, (c[k] + (255, 230, 150)[k]) // 2) for k in range(3)) + (255,)
    # fishing hut on stilts across the lake
    hx = 420
    d.rectangle((hx, horizon + 6, hx + 30, horizon + 22), fill=(120, 84, 56), outline=INK)
    d.polygon([(hx - 4, horizon + 6), (hx + 15, horizon - 6), (hx + 34, horizon + 6)], fill=(90, 60, 44), outline=INK)
    for sx2 in (hx + 2, hx + 26):
        d.line((sx2, horizon + 22, sx2, horizon + 30), fill=INK)
    d.rectangle((hx + 12, horizon + 12, hx + 18, horizon + 22), fill=(40, 26, 22))
    if m["lighthouse_lit"]:
        d.rectangle((hx + 22, horizon + 10, hx + 26, horizon + 14), fill=(255, 210, 120))
    save(im, "far_%s.png" % name)


def mid():
    H = 160               # world -320..0
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    d = ImageDraw.Draw(im)
    rnd = random.Random(3)
    grass = [(76, 120, 64), (92, 138, 72), (112, 156, 84)]
    # rolling shore meadow behind the fence (periodic)
    for x in range(W):
        top = int(118 - 8 * math.sin(2 * math.pi * x / W * 4) - 4 * math.sin(2 * math.pi * x / W * 9))
        for y in range(top, H):
            px[x, y] = grass[0 if (x + y * 3) % 11 == 0 else 1] + (255,)
        px[x, top] = grass[2] + (255,)
        px[x, top - 1] = INK + (255,)
    # trees: three layered canopies, trunks, ink outline
    for i, tx in enumerate((40, 128, 214, 300, 380, 470, 556)):
        scale = 1.0 if i % 2 else 0.82
        ty = 112
        d.rectangle((tx - 3, ty - int(28 * scale), tx + 3, ty + 4), fill=(96, 64, 42), outline=INK)
        for j, (rr, col) in enumerate(((26, (56, 98, 58)), (21, (72, 118, 66)), (14, (94, 140, 78)))):
            r = int(rr * scale)
            cy = ty - int((30 + j * 15) * scale)
            d.ellipse((tx - r, cy - int(r * 0.8), tx + r, cy + int(r * 0.8)), fill=col, outline=INK)
        # highlight speckles
        for _ in range(10):
            hx = tx + rnd.randint(-int(10 * scale), int(14 * scale))
            hy = ty - int(70 * scale) + rnd.randint(0, int(30 * scale))
            if px[hx % W, hy][3]:
                px[hx % W, hy] = (126, 170, 96, 255)
    # fence: posts every 20 art px, two rails (world -78..-38)
    fy = H - 39
    for x in range(0, W, 20):
        d.rectangle((x, fy, x + 3, fy + 20), fill=(150, 104, 62), outline=INK)
        px[x + 1, fy + 1] = (190, 140, 90, 255)
    for ry in (fy + 4, fy + 12):
        d.rectangle((0, ry, W - 1, ry + 2), fill=(172, 122, 74))
        d.line((0, ry - 1, W - 1, ry - 1), fill=INK)
        d.line((0, ry + 3, W - 1, ry + 3), fill=INK)
    # grass verge in front with tufts and flowers
    gy = H - 20
    d.rectangle((0, gy, W - 1, H - 1), fill=grass[0])
    for x in range(W):
        if rnd.random() < 0.45:
            px[x, gy] = grass[2] + (255,)
            px[x, gy - 1] = grass[1] + (255,)
        if rnd.random() < 0.03:
            px[x, gy + rnd.randint(3, 12)] = rnd.choice([(240, 210, 90), (230, 120, 130), (240, 240, 240)]) + (255,)
    save(im, "mid.png")


def road():
    T = 32
    im = Image.new("RGBA", (T, T), (0, 0, 0, 255))
    px = im.load()
    rnd = random.Random(5)
    mortar = (92, 76, 62)
    for y in range(T):
        for x in range(T):
            px[x, y] = mortar + (255,)
    for row in range(4):
        y0 = row * 8
        off = 4 if row % 2 else 0
        for col in range(4):
            x0 = col * 8 + off
            base = rnd.choice([(150, 128, 104), (140, 118, 96), (160, 138, 112), (132, 114, 96)])
            for y in range(y0 + 1, y0 + 7):
                for x in range(x0 + 1, x0 + 7):
                    if (x - x0 in (1, 6)) and (y - y0 in (1, 6)):
                        continue
                    c = base
                    if y == y0 + 1 or x - x0 == 1:
                        c = tuple(min(255, v + 22) for v in base)
                    elif y == y0 + 6 or x - x0 == 6:
                        c = tuple(max(0, v - 24) for v in base)
                    px[x % T, y] = c + (255,)
    save(im, "road.png")
    # curb: a row of long stones along the street's edge
    edge = Image.new("RGBA", (T, 6), INK + (255,))
    ep = edge.load()
    for x in range(T):
        for y in range(1, 5):
            if x % 16 in (0, 15):
                continue
            ep[x, y] = ((176, 160, 140) if y == 1 else (146, 130, 112) if y < 4 else (110, 96, 82)) + (255,)
    save(edge, "road_edge.png")


def props():
    # street lamp (art 16 x 128), lit pane drawn bright; glow is separate
    lamp = Image.new("RGBA", (16, 128), (0, 0, 0, 0))
    d = ImageDraw.Draw(lamp)
    d.rectangle((6, 24, 9, 127), fill=(52, 46, 48), outline=INK)
    d.rectangle((4, 120, 11, 127), fill=(66, 58, 60), outline=INK)
    d.rectangle((2, 8, 13, 24), fill=(255, 214, 130), outline=INK)
    d.line((7, 8, 7, 24), fill=INK)
    d.polygon([(1, 8), (8, 1), (14, 8)], fill=(52, 46, 48), outline=INK)
    d.rectangle((1, 24, 14, 26), fill=(52, 46, 48), outline=INK)
    save(lamp, "lamp.png")
    # warm round glow, soft edged in 4 steps (drawn additively in game)
    glow = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    gp = glow.load()
    for y in range(48):
        for x in range(48):
            dd = ((x - 23.5) ** 2 + (y - 23.5) ** 2) ** 0.5
            step = int(dd // 6)
            if step < 4:
                gp[x, y] = (255, 196, 110, [70, 40, 20, 8][step])
    save(glow, "glow.png")
    # crate (art 28 x 24)
    crate = Image.new("RGBA", (28, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(crate)
    d.rectangle((0, 0, 27, 23), fill=(164, 116, 66), outline=INK)
    d.rectangle((2, 2, 25, 21), outline=(126, 86, 48))
    d.line((2, 2, 25, 21), fill=(126, 86, 48), width=2)
    d.line((2, 1, 25, 1), fill=(196, 146, 92))
    save(crate, "crate.png")
    # barrel (art 18 x 24)
    barrel = Image.new("RGBA", (18, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(barrel)
    d.ellipse((0, 0, 17, 23), fill=(150, 100, 58), outline=INK)
    d.rectangle((1, 2, 16, 21), fill=(150, 100, 58))
    d.line((0, 3, 0, 20), fill=INK); d.line((17, 3, 17, 20), fill=INK)
    d.line((0, 0, 17, 0), fill=INK); d.line((0, 23, 17, 23), fill=INK)
    for y in (5, 18):
        d.line((1, y, 16, y), fill=(80, 76, 80))
    d.line((4, 2, 4, 21), fill=(176, 124, 76))
    save(barrel, "barrel.png")


def dock():
    # The pier on the sea shore (art 320 x 100 = world 640 x 200, its
    # top-left at world (pier_x, -120)): a stone landing, a plank deck on
    # posts over the water, a bench, a lantern post, a bollard with rope and
    # a little rowing boat tied alongside.
    Wd, Hd = 320, 100
    im = Image.new("RGBA", (Wd, Hd), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    px = im.load()
    deck = 60   # deck top = world y 0
    # stone landing where the road ends
    d.rectangle((0, deck, 22, Hd - 1), fill=(130, 118, 104), outline=INK)
    for y in range(deck + 6, Hd, 7):
        d.line((1, y, 21, y), fill=(98, 88, 78))
    # posts down into the water
    for x in range(30, Wd, 36):
        d.rectangle((x, deck + 4, x + 5, Hd - 1), fill=(96, 66, 44), outline=INK)
        d.line((x + 1, deck + 5, x + 1, Hd - 2), fill=(126, 90, 60))
    # plank deck
    d.rectangle((20, deck, Wd - 1, deck + 6), fill=(168, 122, 78), outline=INK)
    for x in range(26, Wd, 10):
        d.line((x, deck + 1, x, deck + 5), fill=(126, 88, 54))
    d.line((21, deck + 1, Wd - 2, deck + 1), fill=(204, 160, 110))
    # bench facing the sea (world x dock_start + 420 = art 210)
    bx = 200
    d.rectangle((bx, deck - 8, bx + 30, deck - 6), fill=(150, 104, 62), outline=INK)
    d.rectangle((bx + 2, deck - 6, bx + 4, deck - 1), fill=(96, 66, 44))
    d.rectangle((bx + 26, deck - 6, bx + 28, deck - 1), fill=(96, 66, 44))
    d.rectangle((bx + 1, deck - 18, bx + 3, deck - 8), fill=(96, 66, 44), outline=INK)
    d.rectangle((bx + 27, deck - 18, bx + 29, deck - 8), fill=(96, 66, 44), outline=INK)
    d.rectangle((bx, deck - 17, bx + 30, deck - 14), fill=(150, 104, 62), outline=INK)
    # bollard with rope
    d.rectangle((120, deck - 6, 125, deck - 1), fill=(70, 66, 70), outline=INK)
    d.rectangle((119, deck - 8, 126, deck - 6), fill=(90, 86, 90), outline=INK)
    for i in range(14):
        px[126 + i, deck - 4 + i // 3] = (200, 176, 120, 255)
    # rowing boat tied below the deck
    d.polygon([(136, deck + 12), (176, deck + 12), (170, deck + 20), (142, deck + 20)], fill=(150, 76, 56), outline=INK)
    d.line((137, deck + 13, 175, deck + 13), fill=(196, 120, 90))
    d.line((150, deck + 12, 150, deck + 19), fill=(110, 56, 42))
    # lantern post at the end of the pier (lit pane; glow in game)
    lx = Wd - 16
    d.rectangle((lx, deck - 44, lx + 3, deck), fill=(52, 46, 48), outline=INK)
    d.rectangle((lx - 3, deck - 54, lx + 6, deck - 44), fill=(255, 214, 130), outline=INK)
    d.polygon([(lx - 4, deck - 54), (lx + 1, deck - 59), (lx + 7, deck - 54)], fill=(52, 46, 48), outline=INK)
    save(im, "dock.png")


def signs():
    # Signposts: an arrow board on a post with waves painted on it (the way
    # to the sea shore) and, flipped, the way back to the village.
    S = Image.new("RGBA", (32, 44), (0, 0, 0, 0))
    d = ImageDraw.Draw(S)
    d.rectangle((14, 12, 17, 43), fill=(110, 76, 46), outline=INK)
    d.polygon([(2, 6), (24, 6), (30, 13), (24, 20), (2, 20)], fill=(176, 126, 76), outline=INK)
    d.line((3, 7, 23, 7), fill=(206, 160, 108))
    for i, x in enumerate(range(5, 22, 4)):
        y = 13 + (1 if i % 2 else -1)
        d.point((x, y), fill=(60, 110, 170)); d.point((x + 1, 13), fill=(60, 110, 170)); d.point((x + 2, 13 - (1 if i % 2 else -1)), fill=(60, 110, 170))
    d.rectangle((10, 40, 21, 43), fill=(90, 84, 80), outline=INK)
    save(S, "shore_sign.png")
    back = Image.new("RGBA", (32, 44), (0, 0, 0, 0))
    d = ImageDraw.Draw(back)
    d.rectangle((14, 12, 17, 43), fill=(110, 76, 46), outline=INK)
    d.polygon([(30, 6), (8, 6), (2, 13), (8, 20), (30, 20)], fill=(176, 126, 76), outline=INK)
    d.line((9, 7, 29, 7), fill=(206, 160, 108))
    # a little house painted on it
    d.polygon([(13, 12), (17, 9), (21, 12)], fill=(170, 60, 50))
    d.rectangle((14, 12, 20, 17), fill=(236, 220, 190))
    d.point((17, 16), fill=INK)
    d.rectangle((10, 40, 21, 43), fill=(90, 84, 80), outline=INK)
    save(back, "village_sign.png")


os.makedirs(OUT, exist_ok=True)
signs()
for name, mood in MOODS.items():
    far(name, mood)
mid()
road()
props()
dock()
print("ok")
