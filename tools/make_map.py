"""Campaign map art (Chronicle 2026-12-23): a worn explorer's map on
parchment for each act, its land sketched in ink and tinted in the act's
element colour; ink landmarks for the node types; the leader pin.
Drawn at 1x; the game shows them at 2x.
python tools/make_map.py -> Sprites/UI/map/"""
import os, math, random
import numpy as np
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), "..", "Sprites", "UI", "map")
os.makedirs(OUT, exist_ok=True)
INK = (59, 40, 28, 255)
INK_SOFT = (59, 40, 28, 150)

# Sheet: covers map canvas x -155..1145, y 0..1020 (2 units per px).
W, H = 650, 510
COLS = 5


def node_px(col, row):
    return 155 + 85 * col, 475 - 55 * (row + 1)


# Spots no node or trail ever covers: between two nodes of one row.
GAP_SPOTS = [(155 + 85 * c + 42, 475 - 55 * (r + 1)) for c in range(COLS - 1) for r in range(-1, 7)]


def smooth_noise(w, h, cell, seed):
    rng = np.random.default_rng(seed)
    gw, gh = w // cell + 3, h // cell + 3
    g = rng.random((gh, gw))
    ys = np.arange(h) / cell
    xs = np.arange(w) / cell
    y0 = ys.astype(int); x0 = xs.astype(int)
    fy = (ys - y0)[:, None]; fx = (xs - x0)[None, :]
    fy = fy * fy * (3 - 2 * fy); fx = fx * fx * (3 - 2 * fx)
    a = g[y0][:, x0]; b = g[y0][:, x0 + 1]; c = g[y0 + 1][:, x0]; d = g[y0 + 1][:, x0 + 1]
    return a * (1 - fx) * (1 - fy) + b * fx * (1 - fy) + c * (1 - fx) * fy + d * fx * fy


def parchment(tint, wash, seed):
    n1 = smooth_noise(W, H, 40, seed)
    n2 = smooth_noise(W, H, 9, seed + 1)
    n3 = smooth_noise(W, H, 90, seed + 2)
    base = np.array([232, 214, 172], float)
    img = np.zeros((H, W, 3))
    # Pixel look: shading and the wash in a few steps, ordered dither.
    bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0 - 0.5
    dith = np.tile(bayer, (H // 4 + 1, W // 4 + 1))[:H, :W]
    shade = np.round(((n1 - 0.5) * 22 + (n2 - 0.5) * 8) / 6.0 + dith) * 6.0
    img[:] = base
    img += shade[..., None]
    # Element wash over the "land", in soft patches.
    land = np.clip(np.round(np.clip((n3 - 0.38) * 3.0, 0, 1) * 4 + dith) / 4, 0, 1) * wash
    t = np.array(tint, float)
    img = img * (1 - land[..., None]) + (img * 0.55 + t * 0.45) * land[..., None]
    # Folds.
    for fx in (W // 3, 2 * W // 3):
        img[:, fx] *= 0.9
        img[:, fx + 1] *= 1.04
    img[H // 2] *= 0.9
    img[H // 2 + 1] *= 1.04
    # Coffee-ring stains.
    rng = random.Random(seed)
    yy, xx = np.mgrid[0:H, 0:W]
    for _ in range(0):
        cx, cy, r = rng.randint(20, W - 20), rng.randint(20, H - 20), rng.randint(14, 30)
        d = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
        ring = np.exp(-((d - r) ** 2) / 3.0) * 0.12 + (d < r) * 0.04
        img *= (1 - ring)[..., None]
    # Torn, burnt edges.
    edge = np.minimum(np.minimum(xx, W - 1 - xx), np.minimum(yy, H - 1 - yy)).astype(float)
    tear = smooth_noise(W, H, 6, seed + 3) * 7 + 2
    burn = np.clip(1 - (edge - tear) / 14.0, 0, 1)
    img = img * (1 - burn[..., None] * 0.55) + np.array([120, 70, 30]) * burn[..., None] * 0.25
    alpha = (edge > tear).astype(float)
    rim = (edge > tear) & (edge <= tear + 1.2)
    img[rim] = (92, 56, 30)
    out = np.dstack([np.clip(img, 0, 255), alpha * 255]).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def wobble_line(d, pts, color, width=1):
    d.line(pts, fill=color, width=width)


def sketch_mountain(d, x, y, s, fill):
    pts = [(x - s, y), (x - s // 3, y - s), (x, y - s * 2 // 3), (x + s // 3, y - s - 2), (x + s, y)]
    d.polygon(pts, fill=fill)
    d.line(pts, fill=INK)
    for i in range(1, s // 2, 2):  # hatching on the shaded side
        d.line([(x + s // 3 + i // 2, y - s + i + 1), (x + s // 3 + i, y - 1)], fill=INK_SOFT)


def cloud(d, x, y, s, fill, ink=INK):
    blobs = [(x - s, y, s * 0.7), (x, y - s * 0.4, s), (x + s, y, s * 0.75), (x + s * 0.4, y + s * 0.2, s * 0.7)]
    for bx, by, r in blobs:
        d.ellipse([bx - r - 1, by - r - 1, bx + r + 1, by + r + 1], fill=ink)
    for bx, by, r in blobs:
        d.ellipse([bx - r, by - r, bx + r, by + r], fill=fill)


def wave(d, x, y, color=INK):
    d.line([(x - 4, y), (x - 3, y - 1), (x - 2, y - 1), (x - 1, y), (x, y + 1), (x + 1, y + 1), (x + 2, y), (x + 3, y - 1), (x + 4, y - 1)], fill=color)


def spiral(d, x, y, r, color=INK):
    pts = []
    for i in range(60):
        a = i * 0.32
        rr = r * (1 - i / 60)
        pts.append((x + math.cos(a) * rr, y + math.sin(a) * rr))
    d.line(pts, fill=color)


def crystal(d, x, y, h, fill, light):
    for dx, hh, lean in ((-4, h * 0.6, -2), (0, h, 0), (4, h * 0.7, 2)):
        bx = x + dx
        pts = [(bx - 2, y), (bx - 2 + lean, y - hh + 2), (bx + lean, y - hh), (bx + 2 + lean, y - hh + 2), (bx + 2, y)]
        d.polygon(pts, fill=fill)
        d.line([(bx + lean, y - hh + 1), (bx, y - 1)], fill=light)
        d.line(pts + [pts[0]], fill=INK)


def bolt(d, x, y, s, color):
    pts = [(x, y), (x - s // 3, y + s // 2), (x + 1, y + s // 2), (x - s // 4, y + s)]
    d.line(pts, fill=INK, width=3)
    d.line(pts, fill=color, width=1)


def pillar(d, x, y, h, fill):
    d.rectangle([x - 3, y - h, x + 3, y], fill=fill, outline=INK)
    d.line([(x - 1, y - h + 2), (x - 1, y - 2)], fill=INK_SOFT)
    d.polygon([(x - 4, y - h), (x + 4, y - h), (x + 2, y - h - 3), (x - 1, y - h - 1)], fill=fill, outline=INK)


def compass(d, x, y, accent):
    d.ellipse([x - 16, y - 16, x + 16, y + 16], outline=INK)
    d.ellipse([x - 13, y - 13, x + 13, y + 13], outline=INK_SOFT)
    for a, l, c in ((0, 20, accent), (math.pi / 2, 14, INK), (math.pi, 14, INK), (3 * math.pi / 2, 14, INK)):
        tip = (x + math.sin(a) * l, y - math.cos(a) * l)
        left = (x + math.sin(a - 1.4) * 4, y - math.cos(a - 1.4) * 4)
        right = (x + math.sin(a + 1.4) * 4, y - math.cos(a + 1.4) * 4)
        d.polygon([tip, left, (x, y)], fill=c)
        d.polygon([tip, right, (x, y)], fill=(232, 214, 172, 255))
        d.line([tip, left, (x, y), right, tip], fill=INK)
    # "N" mark
    d.line([(x - 2, y - 27), (x - 2, y - 23), (x + 2, y - 27), (x + 2, y - 23)], fill=INK)


def river(d, x0, amp, width, fill, core, seed):
    rng = random.Random(seed)
    ph = rng.random() * 6
    left, right = [], []
    for y in range(-4, H + 5, 3):
        x = x0 + math.sin(y / 37 + ph) * amp + math.sin(y / 13 + ph * 2) * 3
        w = width + math.sin(y / 23 + ph) * 2
        left.append((x - w / 2, y)); right.append((x + w / 2, y))
    d.polygon(left + right[::-1], fill=fill)
    d.line([(x + 0.5 * (rx - x), y) for (x, y), (rx, _) in zip(left, right)], fill=core)
    d.line(left, fill=INK); d.line(right, fill=INK)


def side_spots(rng, count, top=24, bottom=H - 24):
    spots = []
    for i in range(count):
        side = i % 2
        x = rng.randint(22, 112) if side == 0 else rng.randint(538, 628)
        y = top + (bottom - top) * (i // 2 + rng.random() * 0.6) / max(1, count // 2)
        spots.append((x, int(y)))
    return spots


def make_sheet(name, seed):
    rng = random.Random(seed)
    tint, wash, accent = {
        "fire": ((214, 96, 52), 0.42, (214, 70, 40, 255)),
        "water": ((70, 140, 200), 0.75, (50, 110, 170, 255)),
        "wind": ((140, 200, 170), 0.45, (70, 150, 120, 255)),
        "earth": ((150, 130, 90), 0.42, (120, 80, 150, 255)),
        "thunder": ((176, 166, 120), 0.5, (200, 160, 30, 255)),
    }[name]
    im = parchment(tint, wash, seed)
    d = ImageDraw.Draw(im)
    # Thin double map frame inside the torn edge.
    d.rectangle([12, 12, W - 13, H - 13], outline=INK_SOFT)
    d.rectangle([15, 15, W - 16, H - 16], outline=(59, 40, 28, 80))
    side = side_spots(rng, 14)
    gaps = rng.sample(GAP_SPOTS, 14)
    # Faint ink contour lines across the land, like a surveyed map.
    n = smooth_noise(W, H, 70, seed + 5)
    cont = np.zeros((H, W), bool)
    for lvl in (0.3, 0.45, 0.6, 0.75):
        a = n > lvl
        cont |= a & ~np.roll(a, 1, 0) | a & ~np.roll(a, 1, 1)
    cpx = im.load()
    for y, x in zip(*np.nonzero(cont)):
        if 18 < x < W - 18 and 18 < y < H - 18:
            r, g, b, a = cpx[x, y]
            cpx[x, y] = (int(r * 0.82), int(g * 0.8), int(b * 0.78), a)
    # Small doodles between nodes of a row: tufts and dots.
    for x, y in rng.sample(GAP_SPOTS, 12):
        x += rng.randint(-3, 3)
        d.line([(x - 2, y + 1), (x - 1, y - 1), (x, y + 1), (x + 1, y - 2), (x + 2, y + 1)], fill=INK_SOFT)
    if name == "fire":
        river(d, 62, 14, 11, (232, 104, 40, 255), (255, 200, 90, 255), seed)
        river(d, 590, 12, 9, (232, 104, 40, 255), (255, 200, 90, 255), seed + 9)
        for x, y in side:
            x = 22 + (x % 24) if x < 300 else 108 if x % 3 == 0 and False else 612 + (x % 18)
            sketch_mountain(d, x, y, 10 + rng.randint(0, 4), (150, 92, 70, 255))
        for x, y in side_spots(rng, 10, 40, H - 60):
            x = 96 + (x % 16) if x < 300 else 540 + (x % 14)
            sketch_mountain(d, x, y, 7, (170, 110, 80, 255))
        for x, y in gaps[:10]:
            d.line([(x - 5, y + 2), (x - 1, y - 1), (x + 2, y + 1), (x + 5, y - 2)], fill=INK_SOFT)
            d.point((x + 1, y + 3), fill=(214, 70, 40, 255))
        for x, y in gaps[10:]:
            d.ellipse([x - 3, y - 2, x + 3, y + 2], fill=(214, 70, 40, 255), outline=INK)
    elif name == "water":
        for x, y in side:
            wave(d, x, y, (40, 90, 140, 255)); wave(d, x + 6, y + 4, INK_SOFT)
        for x, y in gaps:
            wave(d, x, y, (40, 90, 140, 255))
        spiral(d, 70, 150, 16, (40, 90, 140, 255))
        spiral(d, 584, 330, 13, (40, 90, 140, 255))
        # Reefs and a little island.
        for x, y in ((48, 300), (600, 120), (40, 430), (606, 450)):
            for i in range(5):
                bx, by = x + rng.randint(-8, 8), y + rng.randint(-5, 5)
                d.ellipse([bx - 3, by - 2, bx + 3, by + 2], fill=(230, 130, 140, 255), outline=INK)
        d.ellipse([560, 210, 616, 244], fill=(214, 196, 140, 255), outline=INK)
        d.line([(588, 226), (588, 212)], fill=INK)
        d.polygon([(588, 212), (578, 216), (598, 216)], fill=(80, 140, 80, 255), outline=INK)
        # Sea serpent humps.
        for i in range(3):
            d.arc([30 + i * 12, 220, 42 + i * 12, 232], 180, 360, fill=INK)
    elif name == "wind":
        for (x, y), s in zip(side[:10], [8, 6, 7, 9, 6, 8, 7, 6, 9, 7]):
            cloud(d, x, y, s, (248, 246, 236, 255))
        for x, y in gaps[:8]:
            spiral(d, x, y, 5, (60, 130, 110, 255))
        for x, y in side[10:]:
            d.line([(x - 18, y), (x - 6, y - 2), (x + 6, y + 1), (x + 14, y - 1)], fill=INK_SOFT)
        # Floating tower island.
        d.polygon([(590, 300), (630, 300), (618, 316), (604, 326), (596, 314)], fill=(150, 120, 90, 255), outline=INK)
        d.rectangle([603, 272, 615, 300], fill=(220, 214, 196, 255), outline=INK)
        d.polygon([(601, 272), (617, 272), (609, 262)], fill=(70, 150, 120, 255), outline=INK)
    elif name == "earth":
        for (x, y), h in zip(side[:8], [12, 10, 14, 9, 11, 13, 10, 12]):
            crystal(d, x, y, h, (150, 110, 200, 255), (220, 200, 250, 255))
        for x, y in side[8:]:
            sketch_mountain(d, x, y, 8, (140, 120, 90, 255))
        for x, y in gaps[:8]:
            d.ellipse([x - 3, y - 2, x + 3, y + 2], fill=(150, 130, 100, 255), outline=INK)
            d.line([(x - 1, y - 1), (x + 1, y - 1)], fill=(200, 180, 140, 255))
        for x, y in gaps[8:]:
            crystal(d, x, y + 3, 6, (110, 190, 190, 255), (210, 250, 250, 255))
        # Cave mouths.
        for x, y in ((60, 250), (590, 400)):
            d.chord([x - 14, y - 12, x + 14, y + 12], 180, 360, fill=(40, 30, 30, 255), outline=INK)
            d.line([(x - 16, y), (x + 16, y)], fill=INK)
    elif name == "thunder":
        for (x, y), s in zip(side[:8], [8, 7, 9, 6, 8, 7, 9, 7]):
            cloud(d, x, y, s, (120, 116, 140, 255))
            bolt(d, x + 2, y + s // 2 + 1, 12, (250, 220, 60, 255))
        for (x, y), h in zip(side[8:], [14, 10, 12, 9, 13, 11]):
            pillar(d, x, y + 6, h, (190, 184, 170, 255))
        for x, y in gaps[:6]:
            d.ellipse([x - 5, y - 3, x + 5, y + 3], outline=(170, 140, 40, 255))
            d.point((x, y), fill=(200, 160, 30, 255))
        for x, y in gaps[6:10]:
            bolt(d, x, y - 4, 8, (250, 220, 60, 255))
    compass(d, 112, 466, accent)
    big = im.resize((W * 2, H * 2), Image.NEAREST)
    big.save(os.path.join(OUT, "sheet_%s.png" % name))


# ---------------------------------------------------------------- landmarks
def canvas(w, h):
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def outline(im):
    src = im.copy(); px, sp = im.load(), src.load()
    for y in range(im.height):
        for x in range(im.width):
            if sp[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < im.width and 0 <= ny < im.height and sp[nx, ny][3] > 100 and sp[nx, ny] != INK:
                    px[x, y] = INK
                    break
    return im


def mound(d, w, y, rx=11):
    cx = w // 2
    d.ellipse([cx - rx, y - 3, cx + rx, y + 3], fill=(150, 120, 84, 255))
    d.line([(cx - rx + 3, y - 2), (cx + rx - 4, y - 2)], fill=(186, 156, 112, 255))


def save(im, name):
    outline(im).resize((im.width * 2, im.height * 2), Image.NEAREST).save(os.path.join(OUT, name + ".png"))


def lm_battle():
    im, d = canvas(32, 32)
    mound(d, 32, 27)
    steel, hi = (196, 202, 214, 255), (240, 244, 250, 255)
    for (x0, y0, x1, y1) in ((9, 26, 22, 6), (23, 26, 10, 6)):
        d.line([(x0, y0), (x1, y1)], fill=steel, width=2)
        d.line([(x0, y0 - 1), (x1, y1)], fill=hi)
    for x, y in ((18, 12), (14, 12)):
        pass
    d.line([(19, 10), (24, 13)], fill=(120, 80, 40, 255), width=2)
    d.line([(8, 13), (13, 10)], fill=(120, 80, 40, 255), width=2)
    d.rectangle([21, 4, 22, 6], fill=(214, 70, 60, 255))
    d.polygon([(23, 4), (29, 6), (23, 8)], fill=(214, 69, 69, 255))
    save(im, "node_battle")


def lm_elite():
    im, d = canvas(32, 32)
    mound(d, 32, 28)
    d.rectangle([15, 13, 16, 27], fill=(120, 80, 40, 255))
    bone, dark = (238, 232, 214, 255), (40, 24, 40, 255)
    d.arc([4, 2, 14, 14], 120, 270, fill=bone, width=2)
    d.arc([18, 2, 28, 14], 270, 60, fill=bone, width=2)
    d.ellipse([10, 5, 21, 15], fill=bone)
    d.rectangle([12, 14, 19, 17], fill=bone)
    d.rectangle([12, 9, 14, 11], fill=dark); d.rectangle([17, 9, 19, 11], fill=dark)
    d.line([(13, 16), (18, 16)], fill=dark)
    d.polygon([(17, 19), (25, 20), (22, 22), (25, 24), (17, 23)], fill=(139, 79, 209, 255))
    save(im, "node_elite")


def lm_boss():
    im, d = canvas(48, 48)
    mound(d, 48, 43, 20)
    stone, hi, dark = (110, 100, 116, 255), (150, 140, 156, 255), (30, 20, 28, 255)
    for x in (6, 32):
        d.rectangle([x, 14, x + 9, 42], fill=stone)
        d.line([(x + 1, 15), (x + 1, 41)], fill=hi)
        for cx in range(x, x + 10, 4):
            d.rectangle([cx, 11, cx + 1, 14], fill=stone)
        d.rectangle([x + 4, 20, x + 5, 23], fill=dark)
        d.line([(x + 4, 4), (x + 4, 11)], fill=(90, 60, 40, 255))
        d.polygon([(x + 5, 4), (x + 11, 6), (x + 5, 8)], fill=(139, 30, 45, 255))
    d.rectangle([15, 20, 32, 42], fill=stone)
    d.line([(16, 21), (31, 21)], fill=hi)
    d.chord([18, 26, 29, 46], 180, 360, fill=dark)
    d.rectangle([18, 36, 29, 42], fill=dark)
    for x in range(19, 29, 3):
        d.line([(x, 30), (x, 42)], fill=(80, 70, 80, 255))
    bone = (238, 232, 214, 255)
    d.ellipse([20, 13, 27, 21], fill=bone)
    d.rectangle([21, 20, 26, 23], fill=bone)
    d.point([(22, 17), (25, 17)], fill=dark)
    d.point([(22, 16), (25, 16)], fill=(220, 40, 40, 255))
    save(im, "node_boss")


def lm_event():
    im, d = canvas(32, 32)
    mound(d, 32, 28)
    wood, hi = (140, 96, 54, 255), (186, 140, 90, 255)
    d.rectangle([15, 10, 16, 27], fill=wood)
    d.rectangle([7, 5, 24, 15], fill=hi)
    d.rectangle([7, 14, 24, 15], fill=wood)
    blue = (59, 130, 214, 255)
    d.line([(13, 8), (14, 7), (17, 7), (18, 8), (18, 9), (16, 10), (16, 11)], fill=blue)
    d.point((16, 13), fill=blue)
    for x, y in ((5, 4), (27, 9), (26, 3)):
        d.point((x, y), fill=(140, 200, 255, 255))
    save(im, "node_event")


def lm_shop():
    im, d = canvas(32, 32)
    mound(d, 32, 28, 13)
    wood = (140, 96, 54, 255)
    d.rectangle([6, 12, 7, 27], fill=wood); d.rectangle([24, 12, 25, 27], fill=wood)
    d.rectangle([5, 19, 26, 26], fill=(160, 112, 64, 255))
    d.line([(5, 19), (26, 19)], fill=(200, 150, 96, 255))
    gold, red = (224, 165, 38, 255), (200, 70, 50, 255)
    d.polygon([(3, 12), (16, 4), (28, 12)], fill=gold)
    for i, x in enumerate(range(3, 28, 5)):
        d.polygon([(x, 12), (x + 5, 12), (x + 2, 15)], fill=red if i % 2 else gold)
    d.line([(8, 11), (16, 6)], fill=red); d.line([(16, 6), (24, 11)], fill=red)
    d.ellipse([12, 15, 19, 21], fill=(214, 190, 140, 255))
    d.ellipse([14, 13, 17, 16], fill=(214, 190, 140, 255))
    d.point((15, 18), fill=gold); d.point((16, 18), fill=gold)
    d.ellipse([20, 16, 23, 19], fill=gold)
    save(im, "node_shop")


def lm_treasure():
    im, d = canvas(32, 32)
    mound(d, 32, 28, 12)
    wood, dark, gold = (150, 90, 44, 255), (110, 60, 30, 255), (240, 190, 60, 255)
    d.rectangle([7, 16, 24, 26], fill=wood)
    d.polygon([(7, 16), (9, 9), (22, 9), (24, 16)], fill=dark)
    d.rectangle([9, 11, 22, 15], fill=(255, 220, 110, 255))
    for x in (8, 15, 23):
        d.line([(x, 16), (x, 26)], fill=gold)
    d.line([(7, 16), (24, 16)], fill=gold)
    d.rectangle([14, 17, 17, 20], fill=gold)
    d.point((15, 19), fill=dark)
    for x, y in ((11, 6), (20, 5), (16, 3)):
        d.point((x, y), fill=(255, 240, 150, 255))
    save(im, "node_treasure")


def lm_rest():
    im, d = canvas(32, 32)
    mound(d, 32, 28, 13)
    green, dark = (61, 170, 92, 255), (36, 110, 60, 255)
    d.polygon([(3, 24), (10, 10), (17, 24)], fill=green)
    d.polygon([(10, 24), (10, 10), (17, 24)], fill=dark)
    d.polygon([(8, 24), (10, 18), (12, 24)], fill=(30, 40, 30, 255))
    log = (120, 80, 40, 255)
    d.line([(17, 26), (28, 23)], fill=log, width=2)
    d.line([(17, 23), (28, 26)], fill=log, width=2)
    d.polygon([(19, 23), (22, 13), (23, 17), (25, 14), (26, 23)], fill=(240, 120, 40, 255))
    d.polygon([(21, 23), (23, 17), (24, 23)], fill=(255, 220, 90, 255))
    save(im, "node_rest")


def lm_mythic():
    im, d = canvas(32, 32)
    mound(d, 32, 28, 11)
    stone, hi = (150, 140, 160, 255), (196, 188, 206, 255)
    d.polygon([(11, 27), (13, 12), (16, 9), (19, 12), (21, 27)], fill=stone)
    d.line([(14, 13), (13, 26)], fill=hi)
    d.line([(15, 16), (17, 18), (15, 20), (17, 22)], fill=(194, 79, 160, 255))
    star = []
    for i in range(10):
        r = 5 if i % 2 == 0 else 2
        a = -math.pi / 2 + i * math.pi / 5
        star.append((16 + math.cos(a) * r, 5 + math.sin(a) * r))
    d.polygon(star, fill=(255, 150, 220, 255))
    d.point((16, 5), fill=(255, 240, 250, 255))
    save(im, "node_mythic")


def lm_start():
    im, d = canvas(24, 24)
    d.ellipse([1, 5, 22, 18], fill=(176, 150, 210, 120))
    d.ellipse([1, 5, 22, 18], outline=(110, 70, 160, 255))
    d.ellipse([5, 8, 18, 15], outline=(110, 70, 160, 255))
    for x, y in ((11, 5), (11, 17), (1, 11), (21, 11)):
        d.rectangle([x, y, x + 1, y + 1], fill=(240, 220, 255, 255))
    outline(im)
    im.resize((48, 48), Image.NEAREST).save(os.path.join(OUT, "node_start.png"))


def ink_tick():
    im, d = canvas(16, 16)
    red = (150, 40, 28, 255)
    d.line([(2, 8), (6, 12), (14, 2)], fill=red, width=2)
    d.line([(3, 8), (6, 11)], fill=(200, 70, 50, 255))
    im.resize((32, 32), Image.NEAREST).save(os.path.join(OUT, "tick.png"))


PIN = {
    "fire": ((214, 86, 40), (255, 170, 90), (120, 34, 20)),
    "water": ((60, 130, 200), (170, 220, 255), (20, 56, 110)),
    "wind": ((80, 170, 130), (190, 245, 215), (26, 86, 66)),
    "earth": ((150, 110, 60), (220, 186, 120), (80, 54, 28)),
    "thunder": ((220, 180, 40), (255, 240, 140), (120, 90, 10)),
}


def pin(name):
    base, hi, lo = (c + (255,) for c in PIN[name])
    im, d = canvas(26, 36)
    d.polygon([(4, 18), (13, 35), (22, 18)], fill=lo)
    d.polygon([(6, 18), (13, 33), (16, 22)], fill=base)
    d.ellipse([1, 1, 25, 25], fill=base)
    d.arc([3, 3, 23, 23], 150, 290, fill=hi, width=2)
    d.arc([2, 2, 24, 24], 330, 90, fill=lo, width=2)
    # Face window (the leader's face is drawn into it in game).
    d.ellipse([5, 5, 21, 21], fill=(245, 232, 200, 255))
    d.ellipse([5, 5, 21, 21], outline=lo)
    outline(im)
    im.resize((52, 72), Image.NEAREST).save(os.path.join(OUT, "pin_%s.png" % name))


def note():
    """Node info panel: a torn parchment note pinned on the map (9-slice,
    margins 16 at 2x)."""
    S = 40
    rng = random.Random(7)
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    px = im.load()
    tear = [rng.choice((0, 1, 1, 2)) for _ in range(S)]
    for y in range(S):
        for x in range(S):
            e = min(x - tear[y] * (x < 8), S - 1 - x - tear[y] * (x >= S - 8), y - tear[x] * (y < 8), S - 1 - y - tear[x] * (y >= S - 8))
            if e < 0:
                continue
            base = (236, 220, 180) if (x * 7 + y * 13) % 11 else (228, 210, 168)
            if e == 0:
                c = (110, 70, 38)
            elif e < 3:
                k = 0.78 + e * 0.06
                c = tuple(int(v * k) for v in base)
            else:
                c = base
            px[x, y] = c + (255,)
    im.resize((S * 2, S * 2), Image.NEAREST).save(os.path.join(OUT, "note.png"))
    # Ink divider with a small diamond.
    im, d = canvas(64, 5)
    d.line([(2, 2), (27, 2)], fill=INK_SOFT); d.line([(37, 2), (61, 2)], fill=INK_SOFT)
    d.polygon([(32, 0), (35, 2), (32, 4), (29, 2)], fill=(150, 40, 28, 255))
    im.resize((128, 10), Image.NEAREST).save(os.path.join(OUT, "rule.png"))


def simple_pin():
    """The player's marker (Chronicle 2026-12-23: simpler, one colour for
    every leader): a plain red map pin with a light dot."""
    base, hi, lo = (200, 52, 40, 255), (240, 120, 96, 255), (120, 24, 20, 255)
    im, d = canvas(18, 26)
    d.polygon([(3, 12), (9, 25), (15, 12)], fill=lo)
    d.polygon([(4, 12), (9, 23), (11, 15)], fill=base)
    d.ellipse([1, 1, 17, 17], fill=base)
    d.arc([2, 2, 16, 16], 160, 280, fill=hi, width=1)
    d.arc([1, 1, 17, 17], 340, 100, fill=lo, width=2)
    d.ellipse([6, 6, 11, 11], fill=(250, 236, 214, 255))
    outline(im)
    im.resize((36, 52), Image.NEAREST).save(os.path.join(OUT, "pin.png"))


def journal():
    """Event / run end journal: worn leather cover, left and right pages
    (gutter shading on the inner side), an ink picture frame and the run end
    banners. All 9-slice friendly; saved at 2x."""
    rng = random.Random(11)
    # Leather cover, 32x32, margin 10.
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0)); px = im.load()
    for y in range(32):
        for x in range(32):
            e = min(x, y, 31 - x, 31 - y)
            if (x < 2 or x > 29) and (y < 2 or y > 29) and e == 0:
                continue
            c = (92, 52, 30) if (x * 5 + y * 3 + rng.randint(0, 3)) % 7 else (80, 44, 26)
            if e == 0:
                c = (40, 22, 14)
            elif e == 1:
                c = (128, 78, 44)
            elif e == 4:
                c = (64, 34, 20) if (x + y) % 3 else (150, 110, 60)
            px[x, y] = c + (255,)
    im.resize((64, 64), Image.NEAREST).save(os.path.join(OUT, "journal_cover.png"))
    # Pages 40x40, margin 12.
    for side in ("left", "right"):
        im = Image.new("RGBA", (40, 40), (0, 0, 0, 0)); px = im.load()
        for y in range(40):
            for x in range(40):
                inner = 39 - x if side == "left" else x
                outer = x if side == "left" else 39 - x
                e = min(outer, y, 39 - y)
                if e < 0:
                    continue
                base = (238, 222, 182) if (x * 7 + y * 13) % 11 else (230, 212, 170)
                k = 1.0
                if inner < 6:
                    k = 0.74 + inner * 0.04
                if e < 2:
                    k *= 0.86
                c = tuple(int(v * k) for v in base)
                if e == 0:
                    c = (150, 120, 80)
                px[x, y] = c + (255,)
        im.resize((80, 80), Image.NEAREST).save(os.path.join(OUT, "page_%s.png" % side))
    # Ink picture frame, 24x24, margin 8.
    im, d = canvas(24, 24)
    d.rectangle([1, 1, 22, 22], fill=(226, 208, 164, 255))
    d.rectangle([1, 1, 22, 22], outline=INK)
    d.rectangle([3, 3, 20, 20], outline=INK_SOFT)
    for x, y in ((1, 1), (22, 1), (1, 22), (22, 22)):
        d.rectangle([x - 1, y - 1, x + 1, y + 1], fill=(150, 40, 28, 255))
    im.resize((48, 48), Image.NEAREST).save(os.path.join(OUT, "art_frame.png"))
    # Run end banners, 64x22, caps 14.
    for name, base, hi, lo in (("victory", (214, 168, 64), (250, 220, 120), (120, 84, 24)),
                               ("defeat", (150, 36, 36), (200, 80, 70), (70, 14, 16))):
        im, d = canvas(64, 22)
        d.polygon([(0, 6), (12, 6), (12, 20), (0, 20), (5, 13)], fill=lo + (255,))
        d.polygon([(63, 6), (51, 6), (51, 20), (63, 20), (58, 13)], fill=lo + (255,))
        d.rectangle([6, 2, 57, 17], fill=base + (255,))
        d.line([(6, 3), (57, 3)], fill=hi + (255,))
        d.line([(6, 16), (57, 16)], fill=lo + (255,))
        if name == "defeat":  # torn notches
            for x in (18, 33, 46):
                d.polygon([(x, 17), (x + 2, 13), (x + 4, 17)], fill=(0, 0, 0, 0))
        outline(im)
        im.resize((128, 44), Image.NEAREST).save(os.path.join(OUT, "banner_%s.png" % name))


if __name__ == "__main__":
    journal()
    simple_pin()
    note()
    for i, n in enumerate(["fire", "water", "wind", "earth", "thunder"]):
        make_sheet(n, 100 + i * 17)

    lm_battle(); lm_elite(); lm_boss(); lm_event(); lm_shop(); lm_treasure(); lm_rest(); lm_mythic(); lm_start(); ink_tick()
    print("done")
