"""Campaign map art (Chronicle 2026-12-23): a worn explorer's map on
parchment for each act, its land sketched in ink and tinted in the act's
element colour; ink landmarks for the node types; the leader pin.
Drawn at 1x; the game shows them at 2x.
Landmarks and the sheets' little drawings are pen and ink with a light
colour wash, to sit in the ink map (Chronicle 2026-12-24, style B).
python tools/make_map.py -> Sprites/UI/map/ (MAP_OUT=dir to preview)"""
import os, math, random
import numpy as np
from PIL import Image, ImageDraw

OUT = os.environ.get("MAP_OUT") or os.path.join(os.path.dirname(__file__), "..", "Sprites", "UI", "map")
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


# ------------------------------------------------- detailed map drawings
# (Chronicle 2026-12-24: more detail; the wind map reads as the sky.)
GRASS, ROCK, ROCK_D, WOODC, CREAM = (110, 170, 90, 255), (160, 130, 96, 255), (120, 94, 70, 255), (170, 120, 72, 255), (240, 228, 200, 255)


def tree(d, x, y, s=4, leaf=(90, 150, 80, 255)):
    d.line([(x, y), (x, y - s)], fill=INK)
    d.ellipse([x - s + 1, y - s * 2 - 1, x + s - 1, y - s + 1], fill=leaf, outline=INK)


def sky_island(d, rng, x, y, w, top=None):
    """A floating island: grassy top, jagged rock underside, roots, pebbles."""
    h = w // 2 + 4
    under = [(x - w // 2, y)]
    for i in range(1, 6):
        under.append((x - w // 2 + w * i // 6 + rng.randint(-1, 1), y + int(h * math.sin(i / 6 * math.pi)) + rng.randint(-2, 2)))
    under.append((x + w // 2, y))
    tip = (x + rng.randint(-3, 3), y + h + 3)
    pts = under[:3] + [tip] + under[4:]
    d.polygon(pts, fill=ROCK, outline=INK)
    for i in range(3):  # strata and cracks
        cy = y + 3 + i * 3
        d.line([(x - w // 2 + 4 + i * 2, cy), (x + w // 2 - 5 - i * 2, cy + rng.randint(-1, 1))], fill=INK_SOFT)
    d.line([(x + 2, y + 2), (x + 4, y + 6), (x + 3, y + 9)], fill=INK)
    d.polygon([(x - w // 2 - 1, y), (x - w // 2 + 2, y - 3), (x + w // 2 - 2, y - 3), (x + w // 2 + 1, y)], fill=GRASS, outline=INK)
    for gx in range(x - w // 2 + 2, x + w // 2 - 1, 3):  # grass fringe
        d.point((gx, y + 1), fill=(70, 130, 60, 255))
    for rx in (x - w // 4, x + w // 5):  # hanging roots
        d.line([(rx, y + 2), (rx - 1, y + 6 + rng.randint(0, 4))], fill=INK_SOFT)
    for k in range(2):  # pebbles floating below
        px, py = x + rng.randint(-w // 3, w // 3), y + h + 6 + k * 5
        d.polygon([(px - 2, py), (px, py - 2), (px + 2, py), (px, py + 2)], fill=ROCK, outline=INK)
    if top == "tree":
        tree(d, x - w // 5, y - 3, 4); tree(d, x + w // 6, y - 3, 3)
    elif top == "house":
        d.rectangle([x - 4, y - 9, x + 4, y - 3], fill=CREAM, outline=INK)
        d.polygon([(x - 6, y - 9), (x, y - 14), (x + 6, y - 9)], fill=(190, 80, 60, 255), outline=INK)
        d.rectangle([x - 1, y - 6, x + 1, y - 3], fill=INK)
        tree(d, x + 8, y - 3, 3)


def airship(d, x, y, s, flip=False):
    """A balloon airship: striped envelope, ropes, wooden gondola, propeller."""
    f = -1 if flip else 1
    ew, eh = s * 2, s
    d.ellipse([x - ew, y - eh, x + ew, y + eh // 2], fill=(214, 96, 80, 255), outline=INK)
    for k in (-ew // 2, 0, ew // 2):  # seams
        d.arc([x + k - ew // 3, y - eh, x + k + ew // 3, y + eh // 2], 270 - 50, 270 + 50, fill=INK_SOFT)
    d.line([(x - ew + 2, y - 1), (x + ew - 2, y - 1)], fill=(240, 220, 190, 255))
    d.line([(x - ew + 2, y - 1), (x + ew - 2, y - 1)], fill=INK_SOFT)
    tx = x - f * ew  # tail fin
    d.polygon([(tx, y - 2), (tx - f * 4, y - eh + 1), (tx - f * 4, y + 3)], fill=(230, 200, 120, 255), outline=INK)
    gy = y + eh // 2 + 5
    for rx in (x - ew // 2, x + ew // 2):
        d.line([(rx, y + eh // 2 - 1), (rx + (x - rx) // 3, gy)], fill=INK_SOFT)
    d.polygon([(x - ew // 2 - 2, gy), (x + ew // 2 + 2, gy), (x + ew // 2 - 1, gy + 5), (x - ew // 2 + 1, gy + 5)], fill=WOODC, outline=INK)
    for wx in range(x - ew // 2 + 2, x + ew // 2, 4):
        d.point((wx, gy + 2), fill=INK)
    px = x - f * (ew // 2 + 4)  # propeller
    d.line([(px + f * 2, gy + 2), (px, gy + 2)], fill=INK)
    d.line([(px, gy - 1), (px, gy + 5)], fill=INK)
    d.line([(x + f * ew // 3, y - eh), (x + f * ew // 3, y - eh - 4)], fill=INK)
    d.polygon([(x + f * ew // 3, y - eh - 4), (x + f * (ew // 3 + 4), y - eh - 3), (x + f * ew // 3, y - eh - 2)], fill=(70, 150, 120, 255), outline=INK)


def sky_tower(d, x, y):
    """A tall wind tower on its own island: stone courses, arched windows,
    a balcony, a conical roof with a weather vane and windmill sails."""
    sky_island(d, random.Random(7), x, y, 44)
    bx0, bx1, top = x - 7, x + 7, y - 52
    d.polygon([(bx0 - 1, y - 2), (bx0 + 1, top), (bx1 - 1, top), (bx1 + 1, y - 2)], fill=(222, 214, 196, 255), outline=INK)
    for cy in range(y - 6, top, -5):  # stone courses with offset joints
        d.line([(bx0 + 1, cy), (bx1 - 1, cy)], fill=INK_SOFT)
        off = 0 if (cy // 5) % 2 else 3
        for jx in range(bx0 + 2 + off, bx1 - 1, 6):
            d.point((jx, cy + 2), fill=INK_SOFT)
    d.rectangle([x - 2, y - 9, x + 2, y - 2], fill=INK)  # door
    d.point((x, y - 10), fill=INK)
    for wy in (y - 22, y - 38):  # arched windows
        d.rectangle([x - 1, wy, x + 1, wy + 4], fill=(60, 50, 70, 255))
        d.point((x, wy - 1), fill=(60, 50, 70, 255))
    d.rectangle([bx0 - 3, y - 30, bx1 + 3, y - 28], fill=WOODC, outline=INK)  # balcony
    for rx in range(bx0 - 2, bx1 + 3, 2):
        d.line([(rx, y - 33), (rx, y - 30)], fill=INK)
    d.line([(bx0 - 3, y - 33), (bx1 + 3, y - 33)], fill=INK)
    d.rectangle([bx0 - 1, top - 2, bx1 + 1, top], fill=(222, 214, 196, 255), outline=INK)  # cornice
    for cx in range(bx0, bx1 + 1, 3):
        d.rectangle([cx, top - 4, cx + 1, top - 2], fill=(222, 214, 196, 255), outline=INK)
    d.polygon([(bx0 - 2, top - 4), (x, top - 20), (bx1 + 2, top - 4)], fill=(70, 150, 120, 255), outline=INK)  # roof
    for k in range(1, 4):
        d.line([(x - k * 2, top - 4 - k), (x + k * 2, top - 4 - k)], fill=INK_SOFT)
    d.line([(x, top - 20), (x, top - 26)], fill=INK)  # vane
    d.polygon([(x, top - 26), (x + 6, top - 24), (x, top - 23)], fill=(214, 96, 80, 255), outline=INK)
    hx, hy = bx1 + 1, y - 44  # windmill sails on the side
    for a in (0.6, 0.6 + math.pi / 2, 0.6 + math.pi, 0.6 + 3 * math.pi / 2):
        ex, ey = hx + math.cos(a) * 11, hy + math.sin(a) * 11
        d.line([(hx, hy), (ex, ey)], fill=INK)
        sx, sy = hx + math.cos(a + 0.35) * 10, hy + math.sin(a + 0.35) * 10
        d.polygon([(hx + math.cos(a) * 3, hy + math.sin(a) * 3), (ex, ey), (sx, sy)], fill=CREAM, outline=INK)
    d.ellipse([hx - 1, hy - 1, hx + 1, hy + 1], fill=INK)


def wind_swirl(d, x, y, r, color):
    spiral(d, x, y, r, color)
    d.line([(x + r, y), (x + r + 10, y - 1), (x + r + 16, y + 1)], fill=INK_SOFT)


def birds(d, x, y):
    for bx, by in ((x, y), (x + 6, y - 3), (x + 11, y + 1)):
        d.line([(bx - 2, by - 1), (bx, by), (bx + 2, by - 1)], fill=INK)


def facet_crystal(d, x, y, h, fill, light):
    crystal(d, x, y, h, fill, light)
    d.line([(x - 1, y - h + 3), (x + 1, y - h // 2)], fill=INK_SOFT)
    d.point([(x + 3, y - h - 2), (x - 6, y - h // 2 - 2)], fill=INK)
    d.line([(x - 6, y + 1), (x + 6, y + 1)], fill=INK)


def boulder(d, x, y, s, rng):
    pts = [(x - s, y), (x - s + 1, y - s // 2), (x - s // 3, y - s + 1), (x + s // 2, y - s + 2), (x + s, y - s // 3), (x + s, y)]
    d.polygon(pts, fill=ROCK, outline=INK)
    d.line([(x - 1, y - s + 2), (x + 1, y - s // 2), (x, y - 1)], fill=INK)
    d.line([(x + s // 2, y - s // 3), (x + s - 1, y - 1)], fill=INK_SOFT)
    for k in range(2):
        d.point((x - s // 2 + k * 2, y - 2), fill=INK_SOFT)


def snow_mountain(d, x, y, s, fill):
    sketch_mountain(d, x, y, s, fill)
    px, py = x + s // 3, y - s - 2
    d.polygon([(px - 3, py + 4), (px, py), (px + 3, py + 4), (px + 1, py + 3), (px - 1, py + 5)], fill=(250, 248, 240, 255), outline=INK)


def cave(d, x, y):
    d.chord([x - 14, y - 12, x + 14, y + 12], 180, 360, fill=ROCK, outline=INK)
    d.chord([x - 9, y - 8, x + 9, y + 8], 180, 360, fill=(40, 30, 30, 255))
    d.line([(x - 8, y), (x - 8, y - 6)], fill=WOODC, width=2); d.line([(x + 8, y), (x + 8, y - 6)], fill=WOODC, width=2)
    d.line([(x - 9, y - 6), (x + 9, y - 6)], fill=WOODC, width=2)
    d.line([(x - 9, y - 7), (x + 9, y - 7)], fill=INK)
    d.line([(x - 16, y), (x + 16, y)], fill=INK)
    for k in range(-12, 13, 4):  # mine rails
        d.line([(x + k, y + 2), (x + k + 2, y + 2)], fill=INK_SOFT)
    d.line([(x - 13, y + 1), (x + 13, y + 1)], fill=INK_SOFT)


def volcano(d, x, y, s):
    pts = [(x - s, y), (x - s // 4, y - s), (x + s // 4, y - s), (x + s, y)]
    d.polygon(pts, fill=(150, 92, 70, 255), outline=INK)
    d.polygon([(x - s // 4, y - s), (x - 1, y - s + 3), (x + s // 4, y - s)], fill=(250, 140, 50, 255))
    d.line([(x, y - s + 2), (x - 2, y - s // 2), (x + 1, y - s // 3), (x - 1, y)], fill=(250, 140, 50, 255), width=2)
    for i in range(2, s // 2, 2):
        d.line([(x + s // 4 + i // 2, y - s + i), (x + s // 4 + i, y - 1)], fill=INK_SOFT)
    for k, r in ((0, 3), (1, 4), (2, 3)):  # smoke
        cx, cy = x - 2 + k * 3, y - s - 4 - k * 5
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(200, 190, 180, 255), outline=INK)


def lava_pool(d, x, y):
    d.ellipse([x - 6, y - 3, x + 6, y + 3], fill=(240, 120, 40, 255), outline=INK)
    d.ellipse([x - 3, y - 1, x + 1, y + 1], fill=(255, 210, 100, 255))
    d.point([(x + 3, y - 1), (x - 5, y - 5), (x + 2, y - 6)], fill=INK)


def charred_tree(d, x, y):
    d.line([(x, y), (x, y - 9)], fill=INK, width=2)
    d.line([(x, y - 6), (x - 3, y - 9)], fill=INK); d.line([(x, y - 7), (x + 3, y - 11)], fill=INK)


def palm_island(d, x, y):
    d.ellipse([x - 26, y - 12, x + 26, y + 12], fill=(214, 196, 140, 255), outline=INK)
    d.arc([x - 30, y - 14, x + 30, y + 15], 20, 160, fill=INK_SOFT)
    d.line([(x - 4, y + 2), (x - 2, y - 8), (x + 1, y - 16)], fill=INK, width=2)
    for a in (-2.6, -1.9, -1.2, -0.5):
        d.line([(x + 1, y - 16), (x + 1 + math.cos(a) * 9, y - 16 + math.sin(a) * 5 + 4)], fill=(70, 140, 80, 255), width=2)
    d.rectangle([x + 8, y - 6, x + 16, y + 1], fill=CREAM, outline=INK)
    d.polygon([(x + 6, y - 6), (x + 12, y - 11), (x + 18, y - 6)], fill=(200, 170, 90, 255), outline=INK)


def sailboat(d, x, y, flip=False):
    f = -1 if flip else 1
    d.polygon([(x - 8, y), (x + 8, y), (x + 5, y + 4), (x - 5, y + 4)], fill=WOODC, outline=INK)
    d.line([(x, y), (x, y - 14)], fill=INK)
    d.polygon([(x + f, y - 13), (x + f * 8, y - 2), (x + f, y - 2)], fill=CREAM, outline=INK)
    d.polygon([(x - f, y - 10), (x - f * 5, y - 2), (x - f, y - 2)], fill=CREAM, outline=INK)
    wave(d, x - 10, y + 6, INK_SOFT); wave(d, x + 9, y + 6, INK_SOFT)


def serpent(d, x, y):
    for i in range(3):
        d.arc([x + i * 11, y, x + i * 11 + 10, y + 12], 180, 360, fill=INK, width=2)
        d.arc([x + i * 11 + 1, y + 1, x + i * 11 + 9, y + 11], 180, 360, fill=(70, 140, 120, 255))
    d.ellipse([x + 33, y - 4, x + 40, y + 2], fill=(70, 140, 120, 255), outline=INK)
    d.point((x + 38, y - 2), fill=INK)
    for i in range(4):
        wave(d, x - 4 + i * 12, y + 7, INK_SOFT)


def reef(d, rng, x, y):
    for i in range(5):
        bx, by = x + rng.randint(-8, 8), y + rng.randint(-5, 5)
        d.ellipse([bx - 3, by - 2, bx + 3, by + 2], fill=(230, 130, 140, 255), outline=INK)
        d.line([(bx, by - 2), (bx - 1, by - 5)], fill=INK); d.line([(bx, by - 3), (bx + 2, by - 5)], fill=INK)


def storm_cloud(d, x, y, s):
    cloud(d, x, y, s, (120, 116, 140, 255))
    for k in range(-s, s + 1, 3):  # rain
        d.line([(x + k, y + s // 2 + 3), (x + k - 2, y + s // 2 + 7)], fill=INK_SOFT)
    bolt(d, x + 2, y + s // 2 + 1, 12, (250, 220, 60, 255))


def ruin_pillar(d, x, y, h, fill, broken):
    d.rectangle([x - 5, y - 2, x + 5, y], fill=fill, outline=INK)  # base
    d.rectangle([x - 3, y - h, x + 3, y - 2], fill=fill, outline=INK)
    for fx in (x - 1, x + 1):  # fluting
        d.line([(fx, y - h + 2), (fx, y - 4)], fill=INK_SOFT)
    if broken:
        d.polygon([(x - 3, y - h), (x - 1, y - h - 3), (x + 1, y - h - 1), (x + 3, y - h - 4), (x + 3, y - h)], fill=fill, outline=INK)
        d.polygon([(x + 6, y), (x + 9, y - 3), (x + 12, y - 1), (x + 11, y)], fill=fill, outline=INK)  # fallen piece
    else:
        d.rectangle([x - 5, y - h - 3, x + 5, y - h], fill=fill, outline=INK)
        d.line([(x - 4, y - h - 2), (x + 4, y - h - 2)], fill=INK_SOFT)


def rod_tower(d, x, y):
    d.polygon([(x - 6, y), (x - 3, y - 30), (x + 3, y - 30), (x + 6, y)], fill=(190, 184, 170, 255), outline=INK)
    for cy in range(y - 6, y - 30, -6):
        d.line([(x - 4, cy), (x + 4, cy)], fill=INK_SOFT)
    d.rectangle([x - 1, y - 20, x + 1, y - 16], fill=(60, 50, 70, 255))
    d.line([(x, y - 30), (x, y - 40)], fill=INK)
    d.ellipse([x - 2, y - 43, x + 2, y - 39], fill=(250, 220, 60, 255), outline=INK)
    bolt(d, x - 6, y - 52, 9, (250, 220, 60, 255))



def breaker(d, x, y, s):
    """A curling storm wave with a foam crest."""
    sea, foam = (70, 120, 170, 255), (240, 246, 250, 255)
    pts = [(x - s * 2, y), (x - s, y - s // 2), (x, y - s), (x + s // 2, y - s - 1), (x + s, y - s // 2 - 1),
           (x + s // 2, y - s // 2), (x + s // 3, y - s // 4), (x + s, y)]
    d.polygon(pts, fill=sea, outline=INK)
    d.arc([x - 2, y - s - 1, x + s + 1, y - s // 2 + 2], 180, 360, fill=foam, width=2)
    d.arc([x - 2, y - s - 1, x + s + 1, y - s // 2 + 2], 180, 360, fill=INK)
    for k in range(3):  # spray
        d.point((x + s + 2 + k * 2, y - s - 1 + k), fill=INK)
    d.line([(x - s, y - 2), (x - 2, y - s + 3)], fill=INK_SOFT)
    d.line([(x - s * 2 - 3, y), (x + s + 4, y)], fill=INK)


def maelstrom(d, x, y, r):
    for k in range(3):
        rr = r - k * r // 3
        d.arc([x - rr, y - rr * 0.6, x + rr, y + rr * 0.6], 20 + k * 40, 320 + k * 40, fill=(40, 90, 140, 255) if k % 2 else INK)
    d.ellipse([x - 2, y - 1, x + 2, y + 1], fill=INK)
    d.line([(x + r - 4, y - 3), (x + r, y - 6)], fill=INK)  # a plank caught in it
    d.line([(x - r + 2, y + 3), (x - r + 6, y + 5)], fill=WOODC, width=2)


def tossed_ship(d, x, y, flip=False):
    """A ship heeling over on a big wave, sails torn."""
    f = -1 if flip else 1
    breaker(d, x + f * 6, y + 6, 8)
    hull = [(x - 9, y - 3), (x + 9, y + 1), (x + 6, y + 5), (x - 6, y + 2)]
    d.polygon(hull, fill=WOODC, outline=INK)
    d.line([(x - 1, y - 1), (x + 3, y - 16)], fill=INK)
    d.polygon([(x + 2, y - 15), (x + f * 9, y - 7), (x + 3, y - 5), (x + f * 6, y - 9)], fill=CREAM, outline=INK)
    d.line([(x + 3, y - 16), (x + 6, y - 17)], fill=INK)
    for k in range(3):  # rain over it
        d.line([(x - 8 + k * 7, y - 22), (x - 10 + k * 7, y - 18)], fill=INK_SOFT)


def shipwreck(d, x, y):
    d.polygon([(x - 12, y), (x - 9, y - 6), (x + 6, y - 4), (x + 10, y)], fill=ROCK_D, outline=INK)
    for k in range(-8, 8, 4):  # broken ribs
        d.line([(x + k, y - 4), (x + k + 1, y - 9)], fill=INK)
    d.line([(x + 2, y - 5), (x + 9, y - 16)], fill=INK, width=2)  # snapped mast
    d.polygon([(x + 9, y - 16), (x + 13, y - 12), (x + 10, y - 11)], fill=CREAM, outline=INK)
    wave(d, x - 14, y + 2, INK_SOFT); wave(d, x + 12, y + 2, INK_SOFT)


def sea_rocks(d, rng, x, y):
    for k in range(3):
        bx, s = x + k * 7 - 7 + rng.randint(-1, 1), 5 + rng.randint(0, 4)
        d.polygon([(bx - 4, y), (bx - 1, y - s), (bx + 1, y - s + 2), (bx + 4, y)], fill=(130, 126, 136, 255), outline=INK)
    d.line([(x - 12, y), (x + 12, y)], fill=INK)
    for k in range(4):  # spray
        d.point((x - 10 + k * 6, y - 3 - k % 2 * 2), fill=INK_SOFT)


def lighthouse(d, x, y):
    sea_rocks(d, random.Random(3), x, y + 2)
    d.polygon([(x - 5, y - 1), (x - 3, y - 26), (x + 3, y - 26), (x + 5, y - 1)], fill=CREAM, outline=INK)
    for cy in (y - 7, y - 15):
        d.polygon([(x - 4, cy), (x + 4, cy), (x + 4, cy - 3), (x - 4, cy - 3)], fill=(200, 70, 60, 255))
    d.rectangle([x - 4, y - 31, x + 4, y - 26], fill=(255, 220, 120, 255), outline=INK)
    d.polygon([(x - 5, y - 31), (x, y - 36), (x + 5, y - 31)], fill=(200, 70, 60, 255), outline=INK)
    for a in (-0.25, 0.25):  # the beam into the storm
        d.line([(x + 4, y - 29), (x + 30, y - 29 + a * 40)], fill=INK_SOFT)
        d.line([(x - 4, y - 29), (x - 30, y - 29 + a * 40)], fill=INK_SOFT)


def tentacles(d, x, y):
    for k, h in ((0, 12), (8, 16), (16, 10)):
        bx = x + k
        pts = [(bx, y), (bx - 2, y - h // 2), (bx + 1, y - h + 2), (bx + 3, y - h)]
        d.line(pts, fill=INK, width=4)
        d.line(pts, fill=(150, 90, 150, 255), width=2)
        for t in range(1, 3):
            d.point((bx - 1, y - t * h // 3), fill=INK)
        wave(d, bx, y + 1, INK_SOFT)


def torn_temple_tower(d, x, y, h):
    """A thunder temple tower torn down: jagged top, cracks, a bolt emblem,
    rubble at its foot."""
    stone = (196, 190, 176, 255)
    w = 9
    top = [(x - w, y - h + 6), (x - w + 3, y - h + 1), (x - 2, y - h + 5), (x + 1, y - h - 2), (x + 4, y - h + 4), (x + w, y - h + 9)]
    d.polygon([(x - w - 1, y)] + top + [(x + w + 1, y)], fill=stone, outline=INK)
    for cy in range(y - 6, y - h + 8, -6):
        d.line([(x - w, cy), (x + w, cy)], fill=INK_SOFT)
        off = 0 if (cy // 6) % 2 else 3
        for jx in range(x - w + 2 + off, x + w, 6):
            d.point((jx, cy + 3), fill=INK_SOFT)
    d.ellipse([x - 5, y - h // 2 - 5, x + 5, y - h // 2 + 5], fill=(110, 100, 150, 255), outline=INK)
    bolt(d, x + 1, y - h // 2 - 4, 8, (250, 220, 60, 255))
    d.rectangle([x - 3, y - 10, x + 3, y], fill=INK)  # doorway
    d.point((x, y - 11), fill=INK)
    d.line([(x + 4, y - h + 6), (x + 2, y - h + 14), (x + 5, y - h + 20)], fill=INK)  # crack
    for bx, by, s in ((x - w - 6, y, 3), (x + w + 5, y, 4), (x + w + 10, y, 2), (x - w - 11, y, 2)):
        d.polygon([(bx - s, by), (bx - s + 1, by - s), (bx + s, by - s + 1), (bx + s, by)], fill=stone, outline=INK)
    d.line([(x - w - 14, y), (x + w + 14, y)], fill=INK)


def temple_facade(d, x, y):
    """The front of a ruined thunder temple: two standing columns, one fallen,
    a broken pediment with the bolt sign."""
    stone = (196, 190, 176, 255)
    d.rectangle([x - 22, y - 3, x + 22, y], fill=stone, outline=INK)  # step
    for cx in (x - 16, x - 4):
        ruin_pillar(d, cx, y - 3, 20, stone, False)
    ruin_pillar(d, x + 10, y - 3, 9, stone, True)
    ped = [(x - 22, y - 26), (x - 10, y - 34), (x - 2, y - 30), (x + 1, y - 27), (x - 1, y - 26)]
    d.polygon(ped, fill=stone, outline=INK)
    bolt(d, x - 11, y - 32, 6, (250, 220, 60, 255))
    d.polygon([(x + 12, y), (x + 15, y - 5), (x + 28, y - 3), (x + 26, y)], fill=stone, outline=INK)  # fallen drum
    d.line([(x + 18, y - 4), (x + 18, y - 1)], fill=INK_SOFT); d.line([(x + 22, y - 4), (x + 22, y - 1)], fill=INK_SOFT)


WASH = 125  # wash opacity (of 255) for coloured fills


def ink_wash(layer):
    """Ink lines and dark fills stay solid; coloured fills become a light,
    see-through wash with sparse pen hatching on their darker tones."""
    px = layer.load()
    for y in range(layer.height):
        for x in range(layer.width):
            r, g, b, a = px[x, y]
            if not a or (r, g, b) == INK[:3]:
                continue
            lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255
            if lum < 0.3:
                continue
            if lum < 0.62 and (x + y) % 4 == 0:
                px[x, y] = INK_SOFT
            else:
                px[x, y] = (r, g, b, WASH)
    return layer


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
    # The element's drawings go on their own layer, then become ink and wash.
    sheet, deco = im, Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(deco)
    if name == "fire":
        river(d, 62, 14, 11, (232, 104, 40, 255), (255, 200, 90, 255), seed)
        river(d, 590, 12, 9, (232, 104, 40, 255), (255, 200, 90, 255), seed + 9)
        volcano(d, 104, 120, 22); volcano(d, 560, 330, 18)
        for x, y in side[:8]:
            x = 22 + (x % 24) if x < 300 else 612 + (x % 18)
            sketch_mountain(d, x, y, 10 + rng.randint(0, 4), (150, 92, 70, 255))
        for x, y in side_spots(rng, 8, 180, H - 80):
            x = 96 + (x % 16) if x < 300 else 540 + (x % 14)
            charred_tree(d, x, y)
        for x, y in gaps[:8]:
            d.line([(x - 5, y + 2), (x - 1, y - 1), (x + 2, y + 1), (x + 5, y - 2)], fill=INK_SOFT)
            d.point((x + 1, y + 3), fill=(214, 70, 40, 255))
        for x, y in gaps[8:]:
            lava_pool(d, x, y)
    elif name == "water":
        # A stormy sea (Chronicle 2026-12-24).
        for x, y in side[:8]:
            breaker(d, x, y, 5 + rng.randint(0, 3))
        for x, y in side[8:]:
            wave(d, x, y, (40, 90, 140, 255)); wave(d, x + 6, y + 4, INK_SOFT); wave(d, x - 5, y + 7, INK_SOFT)
        for x, y in gaps:
            wave(d, x, y, (40, 90, 140, 255))
        for (x, y), s in zip(((60, 40), (590, 70), (40, 360), (610, 260)), (8, 9, 7, 8)):
            storm_cloud(d, x, y, s)
        maelstrom(d, 74, 160, 20)
        maelstrom(d, 584, 350, 15)
        lighthouse(d, 590, 220)
        tossed_ship(d, 80, 250); tossed_ship(d, 560, 430, True)
        shipwreck(d, 50, 440)
        sea_rocks(d, rng, 600, 150); sea_rocks(d, rng, 46, 310)
        tentacles(d, 576, 300)
    elif name == "wind":
        for (x, y), s in zip(side[:6], [8, 6, 7, 9, 6, 8]):
            cloud(d, x, y, s, (248, 246, 236, 255))
        sky_island(d, rng, 64, 110, 36, "house")
        sky_island(d, rng, 82, 330, 30, "tree")
        sky_island(d, rng, 580, 150, 30, "tree")
        sky_island(d, rng, 46, 220, 18)
        sky_island(d, rng, 604, 430, 22)
        sky_tower(d, 588, 300)
        airship(d, 80, 40, 7)
        airship(d, 570, 60, 6, True)
        airship(d, 60, 410, 5, True)
        for x, y in gaps[:6]:
            wind_swirl(d, x - 6, y, 4, (60, 130, 110, 255))
        for x, y in side[6:12]:
            d.line([(x - 18, y), (x - 6, y - 2), (x + 6, y + 1), (x + 14, y - 1)], fill=INK_SOFT)
        for x, y in ((120, 70), (520, 220), (40, 160), (612, 360)):
            birds(d, x, y)
    elif name == "earth":
        for (x, y), h in zip(side[:8], [12, 10, 14, 9, 11, 13, 10, 12]):
            facet_crystal(d, x, y, h, (150, 110, 200, 255), (220, 200, 250, 255))
        for x, y in side[8:12]:
            snow_mountain(d, x, y, 9, (140, 120, 90, 255))
        for x, y in side[12:]:
            boulder(d, x, y, 6, rng)
        for x, y in gaps[:8]:
            boulder(d, x, y + 2, 4, rng)
        for x, y in gaps[8:]:
            facet_crystal(d, x, y + 3, 6, (110, 190, 190, 255), (210, 250, 250, 255))
        cave(d, 60, 250); cave(d, 590, 400)
    elif name == "thunder":
        ruins = ((64, 310), (596, 175), (76, 125), (582, 405), (606, 295))
        clear = lambda x, y: all(abs(x - rx) > 34 or abs(y - ry) > 40 for rx, ry in ruins)
        for (x, y), s in zip(side[:8], [8, 7, 9, 6, 8, 7, 9, 7]):
            if clear(x, y):
                storm_cloud(d, x, y, s)
        for (x, y), h in zip(side[8:12], [14, 10, 12, 9]):
            if clear(x, y):
                ruin_pillar(d, x, y + 6, h, (190, 184, 170, 255), h % 2 == 0)
        # Thunder temple remains (Chronicle 2026-12-24).
        torn_temple_tower(d, 64, 330, 46)
        torn_temple_tower(d, 596, 190, 38)
        temple_facade(d, 76, 140)
        temple_facade(d, 582, 420)
        rod_tower(d, 606, 320)
        for x, y in gaps[:6]:
            d.ellipse([x - 5, y - 3, x + 5, y + 3], outline=(170, 140, 40, 255))
            d.point((x, y), fill=(200, 160, 30, 255))
        for x, y in gaps[6:10]:
            bolt(d, x, y - 4, 8, (250, 220, 60, 255))
    im = sheet
    im.alpha_composite(ink_wash(deco))
    d = ImageDraw.Draw(im)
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


def save(im, name):
    im.resize((im.width * 2, im.height * 2), Image.NEAREST).save(os.path.join(OUT, name + ".png"))


INK_PEN = (59, 40, 28, 170)  # lighter pen for hatching
LM_WASH = 150                 # landmark wash opacity (of 255)


def tw(rgb): return rgb + (LM_WASH,)
RED, GOLD, BLUE, GREEN, PURPLE, PINK, STEEL, STONE, WOOD, BONE, FIRE = (
    tw((205, 80, 62)), tw((226, 170, 60)), tw((70, 130, 200)), tw((84, 160, 96)), tw((140, 90, 200)),
    tw((226, 120, 190)), tw((176, 186, 200)), tw((150, 140, 156)), tw((176, 128, 80)), tw((240, 232, 210)), tw((240, 130, 50)))

def shape(d, pts, fill):
    d.polygon(pts, fill=fill)
    d.polygon(pts, outline=INK)

def box(d, r, fill):
    d.rectangle(r, fill=fill, outline=INK)

def hatch(im, box_, step=3, keep=None):
    """Diagonal pen hatching inside box_ over pixels already drawn."""
    x0, y0, x1, y1 = box_
    p = im.load()
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if (x + y) % step == 0 and p[x, y][3] and p[x, y][3] < 255:
                p[x, y] = INK_PEN

def ground(d, cx, y, rx):
    d.line([(cx - rx, y), (cx + rx, y)], fill=INK)
    for x in range(cx - rx + 2, cx + rx - 1, 3):
        d.point((x, y + 1), fill=INK_PEN)
    d.line([(cx - rx - 3, y), (cx - rx - 2, y)], fill=INK_PEN)
    d.line([(cx + rx + 2, y), (cx + rx + 3, y)], fill=INK_PEN)
    for tx in (cx - rx + 1, cx + rx - 2):
        d.point([(tx, y - 1), (tx + 1, y - 2)], fill=INK)

def sword(im, x, y, length, flip):
    """A 45-degree sword drawn pixel by pixel, tip at (x, y), going down and
    right (or down and left when flip): steel blade, gold guard, wood grip."""
    px = im.load()
    def put(cx, cy, c):
        if flip:
            cx = 31 - cx
        if 0 <= cx < im.width and 0 <= cy < im.height:
            px[cx, cy] = c
    hi, steel, wood, gold = (236, 240, 246, 255), STEEL[:3] + (255,), WOOD[:3] + (255,), GOLD[:3] + (255,)
    for i in range(length):
        put(x + i, y + i, hi)
        put(x + i + 1, y + i, steel)
        put(x + i - 1, y + i, INK)
        put(x + i + 2, y + i, INK)
    put(x, y - 1, INK); put(x + 1, y - 1, INK)
    gx, gy = x + length, y + length            # the cross guard
    for k in range(-3, 4):
        put(gx - k, gy + k, gold)
        put(gx - k - 1, gy + k, INK); put(gx - k + 1, gy + k, INK)
    for i in range(1, 5):                      # the grip and pommel
        put(gx + i, gy + i, wood); put(gx + i - 1, gy + i, INK); put(gx + i + 1, gy + i, INK)
    put(gx + 5, gy + 5, gold); put(gx + 6, gy + 5, INK); put(gx + 4, gy + 5, INK); put(gx + 5, gy + 6, INK)


def lm_battle():
    im, d = canvas(32, 32)
    ground(d, 16, 28, 11)
    sword(im, 5, 2, 16, False)
    sword(im, 5, 2, 16, True)
    save(im, "node_battle")


def lm_elite():
    im, d = canvas(32, 32)
    ground(d, 16, 28, 10)
    # A purple skull with red eyes (Chronicle 2026-12-24).
    skull, shade = tw((150, 96, 210)), tw((110, 66, 170))
    d.ellipse([7, 4, 25, 21], fill=skull, outline=INK)
    box(d, [11, 19, 21, 26], skull)
    d.chord([7, 4, 25, 21], 300, 360, fill=shade)
    d.ellipse([9, 10, 14, 15], fill=INK); d.ellipse([18, 10, 23, 15], fill=INK)
    for ex in (11, 20):
        d.rectangle([ex, 12, ex + 1, 13], fill=(230, 40, 40, 255))
    d.polygon([(15, 17), (17, 17), (16, 19)], fill=INK)
    d.line([(11, 23), (21, 23)], fill=INK)
    for x in (13, 15, 17, 19):
        d.line([(x, 21), (x, 25)], fill=INK)
    d.line([(10, 6), (12, 9), (11, 11)], fill=INK)  # crack
    save(im, "node_elite")

def lm_boss():
    im, d = canvas(48, 48)
    ground(d, 24, 43, 20)
    for x in (6, 32):
        box(d, [x, 14, x + 9, 42], STONE)
        for cx in range(x, x + 10, 4):
            box(d, [cx, 10, cx + 2, 14], STONE)
        d.rectangle([x + 4, 20, x + 5, 23], fill=INK)
        d.line([(x + 4, 3), (x + 4, 10)], fill=INK)
        shape(d, [(x + 5, 3), (x + 11, 5), (x + 5, 7)], RED)
        hatch(im, (x + 6, 15, x + 8, 41))
    box(d, [15, 20, 32, 42], STONE)
    hatch(im, (28, 21, 31, 41))
    d.chord([18, 26, 29, 46], 180, 360, fill=INK)
    d.rectangle([18, 36, 29, 42], fill=INK)
    for x in range(20, 29, 3):
        d.line([(x, 31), (x, 42)], fill=STONE[:3] + (255,))
    for y in (25, 30, 35):  # stone courses
        d.point([(8, y), (12, y + 2), (34, y), (38, y + 2)], fill=INK_PEN)
    d.ellipse([20, 12, 27, 20], fill=BONE, outline=INK)
    box(d, [21, 19, 26, 22], BONE)
    d.point([(22, 16), (25, 16)], fill=RED[:3] + (255,))
    d.point([(22, 15), (25, 15)], fill=INK)
    save(im, "node_boss")

def lm_event():
    im, d = canvas(32, 32)
    ground(d, 16, 28, 11)
    # An open scroll with a question mark.
    paper = tw((236, 220, 180))
    box(d, [7, 6, 24, 24], paper)
    for y in (5, 24):                     # the rolled ends
        d.rounded_rectangle([4, y - 2, 27, y + 2], 2, fill=tw((210, 186, 140)), outline=INK)
        d.line([(6, y + 1), (25, y + 1)], fill=INK_PEN)
    d.line([(8, 7), (8, 21)], fill=INK_PEN)
    q = [(13, 11), (14, 9), (17, 9), (19, 10), (19, 12), (16, 14), (16, 16)]
    d.line(q, fill=BLUE[:3] + (255,), width=2)
    d.line([(x + 1, y + 1) for x, y in q], fill=INK)
    d.rectangle([15, 18, 16, 19], fill=INK)
    for x, y in ((2, 11), (29, 15)):
        d.line([(x - 1, y), (x + 1, y)], fill=BLUE[:3] + (255,)); d.line([(x, y - 1), (x, y + 1)], fill=BLUE[:3] + (255,))
    save(im, "node_event")


def lm_shop():
    im, d = canvas(32, 32)
    ground(d, 16, 28, 12)
    box(d, [6, 12, 7, 27], WOOD); box(d, [24, 12, 25, 27], WOOD)
    box(d, [4, 19, 27, 27], WOOD)
    hatch(im, (5, 22, 26, 26), 4)
    shape(d, [(2, 12), (16, 3), (29, 12)], GOLD)
    for i, x in enumerate(range(2, 28, 5)):
        shape(d, [(x, 12), (x + 5, 12), (x + 2, 15)], RED if i % 2 else GOLD)
    d.line([(9, 10), (16, 6), (23, 10)], fill=INK_PEN)
    d.ellipse([10, 13, 17, 20], fill=tw((214, 190, 150)), outline=INK)  # sack
    d.line([(12, 13), (15, 13)], fill=INK)
    d.ellipse([19, 15, 23, 19], fill=GOLD, outline=INK)  # coin
    save(im, "node_shop")

def lm_treasure():
    im, d = canvas(32, 32)
    ground(d, 16, 28, 12)
    # A closed chest.
    box(d, [6, 16, 25, 27], WOOD)
    d.chord([6, 8, 25, 24], 180, 360, fill=tw((156, 100, 58)))
    d.arc([6, 8, 25, 24], 180, 360, fill=INK)
    d.line([(6, 16), (25, 16)], fill=INK)
    for x in (9, 22):                      # iron bands
        d.line([(x, 9 if x == 9 else 9), (x, 27)], fill=INK)
        d.line([(x + 1, 11), (x + 1, 26)], fill=INK_PEN)
    hatch(im, (23, 17, 24, 26))
    box(d, [14, 14, 17, 19], GOLD)
    d.point((15, 17), fill=INK); d.point((16, 17), fill=INK)
    save(im, "node_treasure")


def lm_rest():
    im, d = canvas(32, 32)
    ground(d, 16, 28, 12)
    # A campfire: ring of stones, crossed logs, flames, a wisp of smoke.
    for x in (6, 10, 21, 25):
        d.ellipse([x - 2, 24, x + 2, 27], fill=STONE, outline=INK)
    d.line([(8, 27), (24, 22)], fill=INK, width=3); d.line([(8, 27), (24, 22)], fill=WOOD[:3] + (255,))
    d.line([(8, 22), (24, 27)], fill=INK, width=3); d.line([(8, 22), (24, 27)], fill=WOOD[:3] + (255,))
    shape(d, [(9, 23), (12, 13), (14, 17), (16, 8), (18, 16), (20, 12), (23, 23)], FIRE)
    shape(d, [(12, 23), (15, 15), (16, 18), (18, 14), (20, 23)], GOLD)
    for x, y in ((17, 5), (15, 3), (16, 1)):
        d.point((x, y), fill=INK_PEN)
    save(im, "node_rest")


def lm_mythic():
    im, d = canvas(32, 32)
    ground(d, 16, 28, 10)
    shape(d, [(11, 27), (13, 12), (16, 9), (19, 12), (21, 27)], STONE)
    hatch(im, (17, 12, 20, 26))
    d.line([(15, 15), (17, 17), (15, 19), (17, 21)], fill=PINK[:3] + (255,))
    star = []
    for i in range(10):
        r = 5 if i % 2 == 0 else 2.2
        a = -math.pi / 2 + i * math.pi / 5
        star.append((16 + math.cos(a) * r, 4.5 + math.sin(a) * r))
    shape(d, star, PINK)
    save(im, "node_mythic")

def lm_start():
    im, d = canvas(24, 24)
    d.ellipse([1, 5, 22, 18], fill=tw((176, 150, 210)), outline=INK)
    d.ellipse([5, 8, 18, 15], outline=INK_PEN)
    for x, y in ((11, 4), (11, 18), (0, 11), (22, 11)):
        d.point((x, y), fill=INK); d.point((x + 1, y), fill=INK)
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
