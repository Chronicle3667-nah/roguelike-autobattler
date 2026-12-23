"""Hand-drawn battlefield grounds and slot marks, one per act element
(Chronicle 2026-12-23). The ground fills the whole screen around the board:
it covers board x -900..900, y -800..900 at half scale (900x850 px, shown
at 2x). Slot marks are 26x26 (2x = the 52 px slot) and are drawn as insets
in the ground (translucent), so the grid meshes with the field.
  fire     volcano: basalt plates, a volcano at the enemy end, magma rivers
  water    underwater: blue seabed, light ripples, coral and kelp
  wind     cloud top: cloud floor, sky gaps, wind streaks
  earth    crystal cave: dark rock, glowing crystal clusters
  thunder  storm rock (placeholder until Chronicle picks a new idea)
python tools/make_fields.py -> Sprites/UI/fields/"""
import os, math
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "Sprites", "UI", "fields")
W, H = 900, 850
X0, Y0 = -900, -800  # board coords of pixel (0, 0); 2 board units a pixel
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
BX, BY = xx * 2 + X0, yy * 2 + Y0  # board coords per pixel


def rgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32)


def value_noise(seed, cell, octaves=2):
    rng = np.random.default_rng(seed)
    out = np.zeros((H, W), np.float32)
    amp, total = 1.0, 0.0
    for o in range(octaves):
        c = max(2, cell // (2 ** o))
        g = rng.random((H // c + 2, W // c + 2)).astype(np.float32)
        gy, gx = yy / c, xx / c
        y0, x0 = gy.astype(int), gx.astype(int)
        fy, fx = gy - y0, gx - x0
        fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
        a = g[y0, x0] * (1 - fx) + g[y0, x0 + 1] * fx
        b = g[y0 + 1, x0] * (1 - fx) + g[y0 + 1, x0 + 1] * fx
        out += (a * (1 - fy) + b * fy) * amp
        total += amp
        amp *= 0.5
    return out / total


def voronoi(seed, n):
    """Returns (edge distance d1-d0, cell index) per pixel."""
    rng = np.random.default_rng(seed)
    pts = np.stack([rng.uniform(-20, W + 20, n), rng.uniform(-20, H + 20, n)], 1).astype(np.float32)
    d0 = np.full((H, W), 1e9, np.float32); d1 = np.full((H, W), 1e9, np.float32); idx = np.zeros((H, W), np.int32)
    for i, (px, py) in enumerate(pts):
        d = np.hypot(xx - px, yy - py)
        closer = d < d0
        d1 = np.where(closer, d0, np.minimum(d1, d))
        idx = np.where(closer, i, idx)
        d0 = np.where(closer, d, d0)
    return d1 - d0, idx


def shade(img, mask, color):
    img[mask] = color


def bands(v, colors, edges):
    """Quantize v (0..1) into flat colour bands: pixel-art shading."""
    out = np.zeros((H, W, 3), np.float32)
    out[:] = colors[0]
    for c, e in zip(colors[1:], edges):
        out[v > e] = c
    return out


def speckle(img, seed, count, color):
    rng = np.random.default_rng(seed)
    ys, xs = rng.integers(0, H, count), rng.integers(0, W, count)
    img[ys, xs] = color


def save(name, img):
    Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB").save(os.path.join(OUT, name + "_ground.png"))


def river_mask(cx, width, seed, wobble=18.0):
    n = value_noise(seed, 60, 2)
    centre = cx + (np.sin(yy / 47.0 + seed) * 0.6 + (n - 0.5)) * wobble
    return np.abs(xx - centre)  # distance from the river centre line


# ---------------------------------------------------------------- fire
def fire():
    edge, idx = voronoi(1, 260)
    rng = np.random.default_rng(2)
    tone = rng.choice([0, 1, 2], 260)
    img = np.zeros((H, W, 3), np.float32)
    base = [rgb("#2a2024"), rgb("#33272a"), rgb("#3c2e2e")]
    for t in range(3):
        img[tone[idx] == t] = base[t]
    hot = rng.random(260) < 0.28
    crack = edge < 1.2
    img[crack] = rgb("#140d10")
    glow = crack & (hot[idx]) & (edge < 0.8)
    img[glow] = rgb("#e0602a")
    img[(edge >= 1.2) & (edge < 2.4) & hot[idx]] = rgb("#6a2a1c")
    # volcanoes in the two top corners beside the enemy rows, each feeding a
    # magma river down its side of the field (board x about +-275)
    for side, seed in ((-1, 5), (1, 9)):
        vx, vy = (side * 345 - X0) / 2, (-250 - Y0) / 2   # crater, board (+-345, -250)
        rough = value_noise(seed + 50, 12, 2) * 10
        slope = (yy - vy) * 0.6 + 8 + rough * 0.6
        cone = (np.abs(xx - vx) < slope) & (yy > vy - 4) & (yy < vy + 48 + rough * 0.6)
        lit = (xx - vx) * side < 0
        img[cone & lit] = rgb("#6a4a3c")
        img[cone & ~lit] = rgb("#46302a")
        band = cone & (np.sin((yy - vy) * 0.45 + rough * 0.3) > 0.7)
        img[band] = img[band] * 0.8
        for k, off in enumerate((-0.55, 0.0, 0.5)):
            lane = cone & (np.abs(xx - vx - off * (yy - vy) - np.sin(yy / 5.0 + k) * 2) < 1.6) & (yy < vy + 30 + k * 8)
            img[lane] = rgb("#ff7a2e")
        rim = cone & (np.abs(np.abs(xx - vx) - slope) < 1.5)
        img[rim] = rgb("#140d10")
        img[((xx - vx) ** 2 / 12 ** 2 + (yy - vy) ** 2 / 4 ** 2) < 1] = rgb("#ff8a32")
        img[((xx - vx) ** 2 / 7 ** 2 + (yy - vy) ** 2 / 2 ** 2) < 1] = rgb("#ffe08a")
        smoke = ((xx - vx - np.sin(yy / 6.0) * 4) ** 2 / 14 ** 2 + (yy - vy + 22) ** 2 / 16 ** 2) < 1
        sm = smoke & (yy < vy - 4)
        img[sm] = img[sm] * 0.4 + rgb("#6a5a5a") * 0.6
        d = river_mask((side * 345 - X0) / 2, 0, seed, 8.0)
        width = 10 + 2 * np.sin(yy / 33.0 + seed)
        below = yy > vy
        img[below & (d < width + 3)] = rgb("#1a1012")
        img[below & (d < width + 1.5)] = rgb("#7a2416")
        img[below & (d < width)] = rgb("#c8401c")
        flow = (np.sin(yy * 0.35 - xx * 0.15 + np.sin(xx * 0.4) * 1.5) > 0.55) & (d < width - 2) & below
        img[flow] = rgb("#ff9a3a")
        img[below & (d < width * 0.3) & (np.sin(yy * 0.5 + xx * 0.7) > 0.3)] = rgb("#ffd27a")
    speckle(img, 3, 900, rgb("#ffb050"))
    speckle(img, 4, 1500, rgb("#4a3a38"))
    save("fire", img)


# ---------------------------------------------------------------- water
def water():
    n = value_noise(11, 40, 3)
    img = bands(n, [rgb("#123a5c"), rgb("#164466"), rgb("#1a4e72"), rgb("#1f5a80")], [0.42, 0.52, 0.62])
    sand = value_noise(12, 70, 2)
    seabed = sand > 0.5
    img[seabed] = np.where((sand > 0.62)[seabed][:, None], rgb("#3a6a7e")[None], rgb("#2e5c74")[None])
    # light ripples (caustics)
    a = np.sin(xx * 0.11 + np.sin(yy * 0.07) * 2.2)
    b = np.sin(yy * 0.13 + np.sin(xx * 0.05) * 2.6)
    caustic = np.abs(a + b) < 0.12
    img[caustic] = img[caustic] * 0.55 + rgb("#8ad8f0") * 0.45
    # depth: darker far from the middle
    dist = np.clip((np.abs(BX) - 300) / 500, 0, 1)
    img *= (1 - 0.45 * dist)[..., None]
    # kelp at both sides
    rng = np.random.default_rng(13)
    for _ in range(46):
        side = rng.choice([-1, 1])
        cx = (side * rng.uniform(320, 520) - X0) / 2
        top, bot = rng.uniform(0, H - 200), rng.uniform(120, 260)
        for y in range(int(top), int(min(H, top + bot))):
            x = int(cx + math.sin(y / 9.0 + cx) * 4)
            img[y, x:x + 3] = rgb("#2f7a4a") if y % 6 else rgb("#4ea062")
    # coral clusters near the sides
    for _ in range(40):
        side = rng.choice([-1, 1])
        cx, cy = (side * rng.uniform(300, 480) - X0) / 2, rng.uniform(0, H)
        col = [rgb("#e0708a"), rgb("#f0a050"), rgb("#b070d0")][rng.integers(3)]
        r = rng.uniform(6, 14)
        for k in range(7):
            ang = rng.uniform(-math.pi, 0)
            for t in range(int(r)):
                x, y = int(cx + math.cos(ang) * t), int(cy + math.sin(ang) * t)
                if 0 <= x < W - 1 and 0 <= y < H - 1:
                    img[y, x:x + 2] = col
    speckle(img, 14, 700, rgb("#c8f0ff"))
    save("water", img)


# ---------------------------------------------------------------- wind
def wind():
    sky = bands(yy / H, [rgb("#5a8ed0"), rgb("#6a9cd8"), rgb("#7aaade")], [0.33, 0.66])
    n = value_noise(21, 46, 3)
    # clouds thicken toward the middle so the field stands on cloud
    centre = np.exp(-(BX / 520.0) ** 2)
    cloud = n * 0.55 + centre * 0.55
    img = sky.copy()
    puff = value_noise(24, 18, 2)
    img[cloud > 0.5] = rgb("#b8cbe2")
    img[cloud > 0.56] = rgb("#cbd9ea")
    inner = cloud > 0.6
    img[inner & (puff > 0.45)] = rgb("#d6e2ef")
    img[inner & (puff > 0.58)] = rgb("#e2ebf5")
    ring = inner & (np.abs(puff - 0.45) < 0.012)
    img[ring] = rgb("#aec2dc")
    # shading: lower edge of each puff in blue-grey
    lower = (cloud > 0.5) & (np.roll(cloud, -3, axis=0) <= 0.5)
    img[lower] = rgb("#9fb6d4")
    upper = (cloud > 0.56) & (np.roll(cloud, 3, axis=0) <= 0.56)
    img[upper] = rgb("#eef3fa")
    # wind streaks: long thin white dashes, slanted
    rng = np.random.default_rng(22)
    for _ in range(140):
        x, y, L = rng.uniform(0, W), rng.uniform(0, H), rng.uniform(14, 40)
        for t in range(int(L)):
            px, py = int(x + t), int(y + t * 0.12)
            if 0 <= px < W and 0 <= py < H:
                img[py, px] = img[py, px] * 0.4 + rgb("#ffffff") * 0.6
    speckle(img, 23, 300, rgb("#ffffff"))
    save("wind", img)


# ---------------------------------------------------------------- earth
def earth():
    edge, idx = voronoi(31, 220)
    rng = np.random.default_rng(32)
    tone = rng.choice([0, 1, 2], 220)
    img = np.zeros((H, W, 3), np.float32)
    base = [rgb("#2c2436"), rgb("#342a40"), rgb("#3c3048")]
    for t in range(3):
        img[tone[idx] == t] = base[t]
    img[edge < 1.2] = rgb("#1a1522")
    img[(edge >= 1.2) & (edge < 2.2)] = rgb("#4a3e58")
    glow_map = np.zeros((H, W), np.float32)
    crystals = []
    for _ in range(40):
        side = rng.choice([-1, 1, 1, -1, 0], p=[0.3, 0.3, 0.15, 0.15, 0.1])
        bx = side * rng.uniform(300, 600) if side else rng.uniform(-260, 260)
        by = rng.uniform(-780, 880) if side else rng.choice([rng.uniform(-780, -300), rng.uniform(400, 880)])
        crystals.append(((bx - X0) / 2, (by - Y0) / 2, rng.uniform(10, 26), rng.integers(2)))
    for cx, cy, size, kind in crystals:
        glow_map += np.exp(-(((xx - cx) ** 2 + (yy - cy) ** 2) / (size * 3.2) ** 2))
    glow = np.clip(glow_map, 0, 1)
    img = img * (1 - 0.5 * glow[..., None]) + np.where(glow[..., None] > 0, rgb("#7a5aa8"), 0) * 0.5 * glow[..., None]
    for cx, cy, size, kind in crystals:
        cols = [(rgb("#8a5ad0"), rgb("#c8a0ff"), rgb("#4a2a80")), (rgb("#3ab0b8"), rgb("#a0f0f0"), rgb("#1a5a6a"))][kind]
        for k in range(rng.integers(2, 5)):
            ang = math.radians(rng.uniform(-150, -30))
            L, w = size * rng.uniform(0.8, 1.6), max(2, size * 0.28)
            for t in np.arange(0, L, 0.5):
                x, y = cx + math.cos(ang) * t, cy + math.sin(ang) * t
                ww = w * (1 - t / L) + 0.6
                for s in np.arange(-ww, ww, 0.5):
                    px, py = int(x - math.sin(ang) * s), int(y + math.cos(ang) * s)
                    if 0 <= px < W and 0 <= py < H:
                        img[py, px] = cols[1] if s < -ww * 0.3 else (cols[2] if s > ww * 0.5 else cols[0])
    speckle(img, 33, 600, rgb("#d8c0ff"))
    save("earth", img)


# ---------------------------------------------------------------- thunder (placeholder)
def thunder():
    edge, idx = voronoi(41, 200)
    rng = np.random.default_rng(42)
    tone = rng.choice([0, 1, 2], 200)
    img = np.zeros((H, W, 3), np.float32)
    base = [rgb("#2c2c3a"), rgb("#34344a"), rgb("#3c3c52")]
    for t in range(3):
        img[tone[idx] == t] = base[t]
    img[edge < 1.2] = rgb("#1a1a24")
    img[(edge >= 1.2) & (edge < 2.2)] = rgb("#48485e")
    puddle = value_noise(43, 30, 2) > 0.7
    img[puddle] = rgb("#262a46")
    speckle(img, 44, 800, rgb("#9aa0c8"))
    save("thunder", img)


# ---------------------------------------------------------------- slot marks
ACCENT = {"fire": "#ff8a3a", "water": "#9ae0ff", "wind": "#ffffff", "earth": "#c8a0ff", "thunder": "#ffe060"}


def slot(name, leader):
    S = 26
    a = np.zeros((S, S, 4), np.uint8)
    acc = rgb(ACCENT[name]).astype(np.uint8)
    for y in range(S):
        for x in range(S):
            cut = min(x, S - 1 - x) + min(y, S - 1 - y)
            if cut < 2:
                continue
            e = min(x, y, S - 1 - x, S - 1 - y)
            if e == 0 or cut == 2:
                a[y, x] = (10, 8, 14, 150)                     # dark groove
            elif e == 1 and (y == 1 or x == 1):
                a[y, x] = (0, 0, 0, 90)                        # shadowed upper lip
            elif e == 1:
                a[y, x] = (*acc, 120)                          # lit lower lip
            else:
                a[y, x] = (0, 0, 0, 46)                        # sunken floor
    for x, y in ((3, 3), (S - 4, 3), (3, S - 4), (S - 4, S - 4)):
        a[y, x] = (*acc, 200)
    if leader:
        for y in range(S):
            for x in range(S):
                e = min(x, y, S - 1 - x, S - 1 - y)
                if e == 1 and min(x, S - 1 - x) + min(y, S - 1 - y) > 2:
                    a[y, x] = (255, 214, 96, 220)
    return Image.fromarray(a, "RGBA")


for name, fn in (("fire", fire), ("water", water), ("wind", wind), ("earth", earth), ("thunder", thunder)):
    fn()
    slot(name, False).save(os.path.join(OUT, name + "_slot.png"))
    slot(name, True).save(os.path.join(OUT, name + "_leader.png"))
print("ok")
