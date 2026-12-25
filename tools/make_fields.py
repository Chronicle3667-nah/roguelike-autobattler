"""Hand-drawn battlefield grounds and slot marks, one per act element
(Chronicle 2026-12-23). The ground fills the whole screen around the board:
it covers board x -900..900, y -800..900 at half scale (900x850 px, shown
at 2x). Slot marks are 26x26 (2x = the 52 px slot) and are drawn as insets
in the ground (translucent), so the grid meshes with the field.
  fire     volcano valley: basalt between two lava rivers, volcano cones
  water    underwater: blue seabed, light ripples, coral and kelp
  wind     cloud top: cloud floor, sky gaps, wind streaks
  earth    crystal cave: dark rock, glowing crystal clusters
  thunder  storm rock (placeholder until Chronicle picks a new idea)
python tools/make_fields.py -> Sprites/UI/fields/"""
import os, math, json
import numpy as np
from PIL import Image

OUT = os.environ.get("FIELDS_OUT") or os.path.join(os.path.dirname(__file__), "..", "Sprites", "UI", "fields")
W, H = 900, 850
X0, Y0 = -900, -800  # board coords of pixel (0, 0); 2 board units a pixel
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
BX, BY = xx * 2 + X0, yy * 2 + Y0  # board coords per pixel


def rgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32)


def value_noise(seed, cell, octaves=2, wrap=False):
    """Smooth noise. wrap=True tiles it top to bottom (H must be a multiple
    of every octave's cell), for the scrolling sea and sky."""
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
        if wrap:
            gh = H // c
            ya, yb = y0 % gh, (y0 + 1) % gh
        else:
            ya, yb = y0, y0 + 1
        a = g[ya, x0] * (1 - fx) + g[ya, x0 + 1] * fx
        b = g[yb, x0] * (1 - fx) + g[yb, x0 + 1] * fx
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


FX = {}  # per element: feature points for scripts/battle/field_fx.gd (board units)


def bxy(px, py):
    return [round(float(px) * 2 + X0, 1), round(float(py) * 2 + Y0, 1)]


def save(name, img, alpha=None, suffix="_ground"):
    """alpha: optional mask; where False the ground is see-through, so the
    scrolling layer (field_fx.gd) shows under a moving ship."""
    rgb8 = np.clip(img, 0, 255).astype(np.uint8)
    if alpha is None:
        Image.fromarray(rgb8, "RGB").save(os.path.join(OUT, name + suffix + ".png"))
    else:
        a = np.where(alpha, 255, 0).astype(np.uint8)[..., None]
        Image.fromarray(np.concatenate([rgb8, a], 2), "RGBA").save(os.path.join(OUT, name + suffix + ".png"))


SCROLL_H = 800  # scroll tiles: 900 x 800 art px, tiling top to bottom
GROUND_H = 850


def use_grid(h):
    """Switches the pixel grid between the ground (850 tall) and a scroll
    tile (800 tall, board y -800..800)."""
    global H, yy, xx, BX, BY
    H = h
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    BX, BY = xx * 2 + X0, yy * 2 + Y0


def river_mask(cx, width, seed, wobble=18.0):
    n = value_noise(seed, 60, 2)
    centre = cx + (np.sin(yy / 47.0 + seed) * 0.6 + (n - 0.5)) * wobble
    return np.abs(xx - centre)  # distance from the river centre line


# ---------------------------------------------------------------- fire
def lava_river(img, cx_board, seed, width=12.0):
    """A winding lava river down the whole ground at board x ~cx_board.
    Returns its centre line (board coords, top to bottom) for field_fx."""
    n = value_noise(seed, 50, 2)
    cx = (cx_board - X0) / 2 + (np.sin(yy / 41.0 + seed) * 0.7 + (n - 0.5) * 1.2) * 14
    d = np.abs(xx - cx)
    w = width + np.sin(yy / 23.0 + seed) * 2.5 + (value_noise(seed + 1, 8, 2) - 0.5) * 5
    crust = d < w + 3
    img[crust] = rgb("#22161a")
    img[d < w + 1.2] = rgb("#7a2a18")
    img[d < w] = rgb("#c8401c")
    img[d < w * 0.72] = rgb("#e8642a")
    swirl = np.sin(yy * 0.35 + xx * 0.6 + seed) > 0.55
    img[(d < w * 0.72) & swirl] = rgb("#ff8a32")
    core = (d < w * 0.22) | ((d < w * 0.45) & (np.sin(yy * 0.21 + seed) > 0.8))
    img[core] = rgb("#ffc860")
    line = []
    for py in range(0, H, 8):
        line.append(bxy(cx[py, int(np.clip((cx_board - X0) / 2, 0, W - 1))], py))
    return line, cx, w


def volcano_cone(img, bx, by, r, seed):
    """The top of a volcano cone seen from above: an uneven rocky base,
    gullied slopes lit from the upper left, a bright rim and a glowing
    crater, with a lava trickle winding down one side."""
    rng = np.random.default_rng(seed)
    cx, cy = (bx - X0) / 2, (by - Y0) / 2
    ang = np.arctan2(yy - cy, xx - cx)
    wob = 1 + 0.12 * np.sin(ang * 3 + seed) + 0.07 * np.sin(ang * 7 + seed * 2)
    d = np.hypot(xx - cx, (yy - cy) * 1.1) / wob
    cone = d < r
    n = value_noise(seed + 100, 6, 2)
    gully = (np.sin(ang * 9 + n * 5 + seed) > 0.55) & (d > r * 0.4)
    lit = np.cos(ang - math.radians(-135))
    slope = np.where((lit > 0.25)[..., None], rgb("#5e4234"), np.where((lit > -0.4)[..., None], rgb("#4a3229"), rgb("#33231e")))
    img[cone] = slope[cone]
    img[cone & gully] = (slope * 0.78)[cone & gully]
    img[cone & (n > 0.7)] = rgb("#6e625a")
    img[(d >= r) & (d < r + 1.5)] = rgb("#1c1214")
    img[d < r * 0.4] = rgb("#8a5a40")
    img[d < r * 0.33] = rgb("#2a1410")
    img[d < r * 0.27] = rgb("#c8401c")
    img[d < r * 0.17] = rgb("#ffb050")
    # a lava trickle winding down from the rim
    a0 = rng.uniform(0, math.tau)
    for t in np.linspace(r * 0.3, r * 0.95, 60):
        a = a0 + math.sin(t * 0.25) * 0.18
        x, y = int(cx + math.cos(a) * t), int(cy + math.sin(a) * t / 1.1)
        if 1 <= x < W - 1 and 1 <= y < H - 1:
            img[y, x - 1:x + 1] = rgb("#e0602a")
            img[y, x] = rgb("#ffb050")


def voronoi_wrap(seed, n):
    """voronoi() that tiles top to bottom (for scroll tiles)."""
    rng = np.random.default_rng(seed)
    pts = np.stack([rng.uniform(-20, W + 20, n), rng.uniform(0, H, n)], 1).astype(np.float32)
    d0 = np.full((H, W), 1e9, np.float32); d1 = np.full((H, W), 1e9, np.float32); idx = np.zeros((H, W), np.int32)
    for i, (px, py) in enumerate(pts):
        for sy in (-H, 0, H):
            d = np.hypot(xx - px, yy - py - sy)
            closer = d < d0
            d1 = np.where(closer, d0, np.minimum(d1, d))
            idx = np.where(closer, i, idx)
            d0 = np.where(closer, d, d0)
    return d1 - d0, idx


RAFT = (340.0, 35.0, 435.0)  # Fire raft: half width, centre y, half height (board)


def raft_mask(pad=0.0):
    hx, cy, hy = RAFT
    n = (value_noise(9, 6, 2) - 0.5) * 0.06
    return (np.abs(BX) / (hx + pad)) ** 6 + (np.abs(BY - cy) / (hy + pad)) ** 6 < 1 + n


def lava_tile():
    """The magma river flowing down from the volcano, tiling top to bottom;
    field_fx.gd scrolls it down under the raft. Crusted plates with glowing
    cracks, bright flow lines, dark jagged banks with volcano cones and
    burnt trees beyond."""
    use_grid(SCROLL_H)
    edge, idx = voronoi_wrap(3, 140)
    rng = np.random.default_rng(4)
    img = np.zeros((H, W, 3), np.float32)
    img[:] = rgb("#e8642a")
    flow = np.sin(xx * 0.08 + value_noise(5, 40, 2, wrap=True) * 8 + yy * (2 * math.pi * 3 / SCROLL_H))
    img[flow > 0.6] = rgb("#ff8a32")
    img[flow > 0.9] = rgb("#ffc860")
    img[flow < -0.7] = rgb("#c8401c")
    crust = rng.random(140) < 0.45
    plate = crust[idx] & (edge > 2.5)
    img[plate] = rgb("#3a2422")
    img[plate & (edge < 4)] = rgb("#7a2a18")
    img[plate & (value_noise(6, 5, 1, wrap=True) > 0.7)] = rgb("#4a2e28")
    # banks: wobbling edges, dark jagged rock beyond
    wob = (value_noise(7, 50, 2, wrap=True) - 0.5) * 140
    bank = np.abs(BX) > 470 + wob
    rock_e, rock_i = voronoi_wrap(8, 120)
    rock = np.where((rock_i % 3 == 0)[..., None], rgb("#2a1e1c"), np.where((rock_i % 3 == 1)[..., None], rgb("#33241f"), rgb("#3a2a26")))
    img[bank] = rock[bank]
    img[bank & (rock_e < 1.2)] = rgb("#140c0c")
    lip = bank & ~(np.abs(BX) > 470 + wob + 10)
    img[lip] = rgb("#1c1214")
    glow = ~bank & (np.abs(BX) > 470 + wob - 12)
    img[glow] = rgb("#ffb050")
    cones = []
    for k, (bx, by, r) in enumerate(((-620, -420, 46), (640, 120, 50), (-640, 470, 40))):
        volcano_cone(img, bx, by, r, 50 + k)
        cones.append({"at": [bx, by], "r": r * 2})
    # burnt trees on the banks: dark trunks with branches, seen from above
    for k in range(10):
        side = rng.choice([-1, 1])
        bx, by = side * rng.uniform(560, 720), rng.uniform(-780, 780)
        cx, cy = P(bx, by)
        for a in rng.uniform(0, math.tau, 5):
            for t in range(9):
                x, y = int(cx + math.cos(a) * t), int(cy + math.sin(a) * t) % H
                if 0 <= x < W:
                    img[y, x] = rgb("#140c0c")
        img[int(cy) % H, int(cx)] = rgb("#ff7a1e")
    speckle(img, 3, 600, rgb("#ffe08a"))
    save("fire", img, suffix="_scroll")
    use_grid(GROUND_H)
    return {"cones": cones}


def fire():
    """Magma raft (Chronicle 2026-12-24): the field is a broad basalt slab
    sliding down a magma river from the volcano, heading up the screen.
    Only the raft is drawn here; the river, its crusted plates, the dark
    banks, volcano cones and burnt trees scroll past under it in game
    (fire_scroll.png), with the lava churning round the raft, embers, ash
    and smoke."""
    edge, idx = voronoi(1, 220)
    rng = np.random.default_rng(2)
    tone = rng.choice([0, 1, 2], 220)
    img = np.zeros((H, W, 3), np.float32)
    base = [rgb("#3a2a26"), rgb("#43312b"), rgb("#4c3830")]
    for k in range(3):
        img[tone[idx] == k] = base[k]
    img[edge < 1.1] = rgb("#22171a")
    hot = rng.random(220) < 0.12
    img[(edge < 0.8) & hot[idx] & (np.abs(BX) > 160)] = rgb("#d05424")
    ash = value_noise(5, 30, 2) > 0.66
    img[ash & (edge > 2)] = img[ash & (edge > 2)] * 0.8 + rgb("#6e625a") * 0.2
    raft = raft_mask()
    rim = raft & ~raft_mask(-14)
    img[rim] = rgb("#2a1e1c")
    img[rim & ~raft_mask(-6)] = rgb("#1c1214")
    img[rim & (value_noise(10, 4, 1) > 0.7)] = rgb("#5a4438")
    # glowing seams where the raft's underside is heated
    seam = rim & (value_noise(11, 3, 1) > 0.78)
    img[seam] = rgb("#ff7a1e")
    # top lip catches the light
    img[raft & ~np.roll(raft, 3, 0)] = rgb("#6a4a3c")
    speckle(img, 3, 500, rgb("#ffb050"))
    speckle(img, 4, 900, rgb("#5a4440"))
    FX["fire"] = lava_tile()
    save("fire", img, raft)


# ---------------------------------------------------------------- shared helpers
def P(bx, by):
    """Board coords -> ground pixel coords."""
    return (bx - X0) / 2, (by - Y0) / 2


def blob(bx, by, rx, ry, seed, rough=0.18):
    """A ragged oval mask around a board point (radii in board units)."""
    cx, cy = P(bx, by)
    ang = np.arctan2(yy - cy, xx - cx)
    wob = 1 + rough * (np.sin(ang * 3 + seed) * 0.6 + np.sin(ang * 7 + seed * 1.7) * 0.4)
    return np.hypot((xx - cx) / (rx / 2), (yy - cy) / (ry / 2)) < wob


def puffy_clouds(img, seed, cell, cut, light, mid, shade):
    """Rounded cloud masses with a lit top and a shaded underside."""
    n = value_noise(seed, cell, 3)
    c = n > cut
    img[c] = mid
    img[c & (np.roll(n, 3, axis=0) <= cut)] = light          # top edge lit
    img[c & (np.roll(n, -3, axis=0) <= cut)] = shade         # bottom edge shaded
    img[c & (n > cut + 0.1)] = light
    return c


# ---------------------------------------------------------------- ship hulls
def hull_half_width(by, half=330.0, bow=-600.0, stern=470.0, stern_len=90.0):
    hw = np.where(by > bow + 300, half, half * np.sqrt(np.clip((by - bow) / 300, 0, 1)))
    return np.where(by > stern, half * np.sqrt(np.clip(1 - ((by - stern) / stern_len) ** 2, 0, 1)), hw)


def sea_tile():
    """A night storm sea that tiles top to bottom; field_fx.gd scrolls it
    down under the ship so the ship sails up the screen. Rocks with the
    lighthouse and a wreck pass by in the margins."""
    use_grid(SCROLL_H)
    n = value_noise(11, 40, 3, wrap=True)
    img = bands(n, [rgb("#14283a"), rgb("#1c3a52"), rgb("#244a66"), rgb("#2e5e7e")], [0.38, 0.5, 0.62])
    m = value_noise(12, 80, 2, wrap=True)
    sw = np.sin(yy * (2 * math.pi * 11 / SCROLL_H) + m * 9 + np.sin(xx * 0.02) * 2)
    img[(sw > 0.55) & (sw < 0.8)] = img[(sw > 0.55) & (sw < 0.8)] * 0.82
    crest_n = value_noise(13, 16, 2, wrap=True)
    img[(sw > 0.93) & (crest_n > 0.45)] = rgb("#e8f2f6")
    img[(sw > 0.85) & (sw <= 0.93) & (crest_n > 0.5)] = rgb("#7aa6c0")
    img[(value_noise(19, 8, 2, wrap=True) > 0.76) & (sw > 0.6)] = rgb("#a8c8d8")
    speckle(img, 14, 500, rgb("#c8e0ea"))
    # lighthouse rock (left) and a broken wreck (right), passing by
    rocks = np.zeros((H, W), bool)
    for k, (bx, by, r) in enumerate(((-520, -470, 110), (-450, -400, 60), (-580, -380, 50), (-490, -560, 50), (-470, 300, 40))):
        rocks |= blob(bx, by, r, r * 0.8, 60 + k, 0.3)
    img[rocks] = rgb("#3a3e48")
    img[rocks & ~np.roll(rocks, 2, 0)] = rgb("#6a6e7a")
    img[rocks & ~np.roll(rocks, -3, 0)] = rgb("#1e2028")
    img[rocks & (value_noise(61, 5, 1) > 0.65)] = rgb("#4e525e")
    surf = ~rocks & np.roll(rocks, 3, 0) | ~rocks & np.roll(rocks, -3, 1) | ~rocks & np.roll(rocks, 3, 1)
    img[surf] = rgb("#e8f2f6")
    lx, ly = P(-520, -480)
    dl = np.hypot(xx - lx, yy - ly)
    img[dl < 16] = rgb("#e8e2d4")
    img[(dl < 16) & (np.sin(np.arctan2(yy - ly, xx - lx) * 4) > 0) & (dl > 10)] = rgb("#c83a2c")
    img[dl < 10] = rgb("#3a3e48")
    img[dl < 8] = rgb("#ffd878")
    img[dl < 4] = rgb("#fff4c8")
    img[np.abs(dl - 16) < 0.8] = rgb("#1e2028")
    wreck = blob(540, 330, 150, 70, 70, 0.25) & (BY < 330 + (BX - 540) * 0.4 + 20)
    img[wreck] = rgb("#3e2618")
    img[wreck & (np.sin((xx + yy * 0.4) * 1.0) > 0.3)] = rgb("#5a4230")
    for bx in (490, 560, 620):
        cx, cy = P(bx, 330 + (bx - 540) * 0.3)
        img[(np.abs(xx - cx) < 1.5) & (np.abs(yy - cy) < 22)] = rgb("#2a1a10")
    img[wreck & ~np.roll(wreck, 3, 0)] = rgb("#e8f2f6")
    save("water", img, suffix="_scroll")
    use_grid(GROUND_H)
    return {"lighthouse": [-520, -480]}


# ---------------------------------------------------------------- water
def water():
    """Storm-tossed ship (Chronicle 2026-12-24): the field is the deck of a
    big sailing ship ploughing up through a stormy sea, bow at the top,
    planks running top to bottom. Only the ship is drawn here (the sea is
    see-through): the sea, its rocks, the lighthouse and a wreck scroll past
    under it in game (water_scroll.png), with the bow wave and wake, rain,
    spray, lightning and the lighthouse beam."""
    img = np.zeros((H, W, 3), np.float32)
    hw = hull_half_width(BY)
    inside = np.abs(BX) < hw
    wall = inside & (np.abs(BX) > hw - 18)
    rail = inside & (np.abs(BX) > hw - 26) & ~wall
    deck = inside & ~wall & ~rail
    img[wall] = rgb("#3e2618")
    img[wall & (np.abs(BX) < hw - 12)] = rgb("#5a3a24")
    img[rail] = rgb("#8c6a48")
    img[rail & (np.abs(BX) > hw - 21)] = rgb("#b08c64")
    img[rail & ((yy.astype(int) % 22) < 3)] = rgb("#5a4230")
    col = ((xx - W / 2) // 6).astype(int)
    rng = np.random.default_rng(16)
    offs = rng.integers(0, 70, 400)
    plank = np.where((col % 2 == 0)[..., None], rgb("#7a5a3c"), rgb("#725436"))
    tone = value_noise(17, 18, 2)
    plank = np.where((tone > 0.62)[..., None], plank * 0.95, plank)
    img[deck] = plank[deck]
    img[deck & (((xx - W / 2) % 6) < 1)] = rgb("#4a3624")
    img[deck & (((yy + offs[col % 400]) % 70) < 1)] = rgb("#4a3624")
    img[deck & (((yy + offs[col % 400]) % 70) == 3) & (((xx - W / 2) % 6) == 3)] = rgb("#a8a8b0")
    img[deck & (value_noise(18, 12, 2) > 0.7) & (((xx - W / 2) % 6) == 2)] = rgb("#a07c58")
    bs = (np.abs(BX) < 6) & (BY < -560) & (BY > -690)
    img[bs] = rgb("#5a4230")
    inside |= bs
    hx, hy = P(0, -440)
    hatch = (np.abs(xx - hx) < 18) & (np.abs(yy - hy) < 12)
    inner = hatch & (np.abs(xx - hx) < 16) & (np.abs(yy - hy) < 10)
    img[hatch] = rgb("#3e2618")
    img[inner & (((xx - hx).astype(int) % 4 < 2) ^ ((yy - hy).astype(int) % 4 < 2))] = rgb("#8c6a48")
    img[inner & (((xx - hx).astype(int) % 4 >= 2) & ((yy - hy).astype(int) % 4 >= 2))] = rgb("#1a1008")
    # main mast in the middle strip, a coiled rope round its foot
    mx, my = P(0, 0)
    dm = np.hypot(xx - mx, yy - my)
    angm = np.arctan2(yy - my, xx - mx)
    rope = (dm < 19) & (dm > 9) & (np.sin(dm * 1.7 - angm * 0.27) > -0.2)
    img[(dm < 19) & (dm > 9)] = rgb("#8a7050")
    img[rope] = rgb("#c8a878")
    img[rope & (np.sin(dm * 1.7 - angm * 0.27) > 0.75)] = rgb("#e0c898")
    img[dm < 9] = rgb("#3e2618")
    img[dm < 8] = rgb("#5a4230")
    img[(dm < 8) & (np.abs(dm - 5) < 0.7)] = rgb("#4a3624")
    img[(dm < 8) & (np.abs(dm - 7.4) < 0.7)] = rgb("#5a5a64")
    img[(np.abs(xx - mx + 2) < 2) & (np.abs(yy - my + 2) < 2)] = rgb("#8c6a48")
    # the helm at the stern
    wx, wy = P(0, 500)
    dw = np.hypot(xx - wx, yy - wy)
    img[(np.abs(dw - 9) < 1.2) | ((dw < 9) & (np.abs(np.sin(np.arctan2(yy - wy, xx - wx) * 4)) < 0.25))] = rgb("#5a3a24")
    img[(dw < 12) & (dw > 9) & (np.abs(np.sin(np.arctan2(yy - wy, xx - wx) * 4)) < 0.2)] = rgb("#8c6a48")
    img[dw < 2.5] = rgb("#ffc860")
    FX["water"] = sea_tile()
    save("water", img, inside | ((dw < 12) & (np.abs(np.sin(np.arctan2(yy - wy, xx - wx) * 4)) < 0.2)))


# ---------------------------------------------------------------- wind
def sky_tile():
    """Deep blue sky and puffy clouds that tile top to bottom; field_fx.gd
    scrolls them down under the airship. A cottage island and a wind-tower
    island float past far below."""
    use_grid(SCROLL_H)
    img = np.zeros((H, W, 3), np.float32)
    img[:] = rgb("#4a86d2")
    img[value_noise(20, 80, 2, wrap=True) > 0.58] = rgb("#5692da")
    n = value_noise(21, 50, 3, wrap=True)
    cut = 0.52
    c = n > cut
    img[c] = rgb("#c8d8ee")
    img[c & (np.roll(n, 3, axis=0) <= cut)] = rgb("#e8f0fa")
    img[c & (np.roll(n, -3, axis=0) <= cut)] = rgb("#a8c2e4")
    img[c & (n > cut + 0.1)] = rgb("#e8f0fa")
    speckle(img, 23, 200, rgb("#ffffff"))

    def island(bx, by, rx, ry, seed):
        top = blob(bx, by, rx, ry, seed, 0.12)
        under = np.roll(top, 9, axis=0) & ~top
        img[under] = rgb("#a0825f")
        img[under & ~np.roll(under, -4, 0)] = rgb("#7a5f44")
        img[under & (value_noise(seed + 5, 4, 1) > 0.65)] = rgb("#b89a74")
        rng = np.random.default_rng(seed)
        ys, xs = np.nonzero(under & ~np.roll(under, -1, 0))
        for k in rng.choice(len(xs), min(len(xs), 14), replace=False):
            x, y = xs[k], ys[k]
            img[y:min(H, y + rng.integers(3, 9)), x] = rgb("#5a3a24")
        g = value_noise(seed + 7, 6, 2)
        img[top] = rgb("#6eaa5a")
        img[top & (g > 0.6)] = rgb("#8ac46e")
        img[top & (g < 0.35)] = rgb("#5a9a4c")
        img[top & ~np.roll(top, -2, 0)] = rgb("#4c7840")
        img[top & ~np.roll(top, 2, 0)] = rgb("#a2d482")

    island(-560, -420, 140, 110, 26)
    island(580, 330, 130, 110, 27)
    island(-470, 520, 60, 50, 28)
    island(470, -620, 70, 56, 29)
    cx, cy = P(-560, -430)
    roof = (np.abs(xx - cx) < 16) & (np.abs(yy - cy) < 11)
    img[roof] = rgb("#d6604f")
    img[roof & (yy < cy)] = rgb("#e8806a")
    img[roof & (np.abs(yy - cy) < 1)] = rgb("#a84a3c")
    img[(np.abs(xx - cx - 9) < 2) & (np.abs(yy - cy + 6) < 2)] = rgb("#8a8478")
    img[(np.abs(xx - cx) < 17) & (np.abs(yy - cy - 12) < 1)] = rgb("#5a3a24")
    tx, ty = P(580, 320)
    dt = np.hypot(xx - tx, yy - ty)
    at = np.arctan2(yy - ty, xx - tx)
    img[dt < 20] = rgb("#8a8478")
    img[(dt < 20) & (np.sin(at * 16) > 0.6)] = rgb("#c8c0b0")
    img[dt < 16] = rgb("#46967a")
    img[(dt < 16) & (np.cos(at + 2.3) > 0.3)] = rgb("#6ec4a0")
    img[(dt < 16) & (np.sin(at * 8) > 0.85)] = rgb("#2e6e58")
    img[dt < 3] = rgb("#ffc860")
    img[np.abs(dt - 20) < 0.8] = rgb("#281a16")
    save("wind", img, suffix="_scroll")
    use_grid(GROUND_H)
    return {"mill": [580, 320]}


def wind():
    """Giant airship (Chronicle 2026-12-24): the field is the deck of a huge
    airship flying up through the sky, so the monsters are boarding it on
    the move. Pale plank deck with a stone-trimmed rim, red-painted hull
    with gold trim, a compass-rose medallion in the middle strip, the helm
    at the stern, two long balloon envelopes riding alongside on rigging,
    propeller outriggers. Only the ship is drawn here; the sky and the
    islands far below scroll past in game (wind_scroll.png), with the
    propellers turning, wind streaks, birds and passing airships."""
    img = np.zeros((H, W, 3), np.float32)
    hw = hull_half_width(BY, 330.0, -620.0, 480.0, 110.0)
    inside = np.abs(BX) < hw
    hull = inside & (np.abs(BX) > hw - 16)
    trim = inside & (np.abs(BX) > hw - 22) & ~hull
    deck = inside & ~hull & ~trim
    img[hull] = rgb("#d6604f")
    img[hull & (np.abs(BX) > hw - 6)] = rgb("#a84a3c")
    img[hull & (np.abs(BX) < hw - 12)] = rgb("#e8806a")
    img[hull & ((yy.astype(int) % 30) < 2)] = rgb("#ffc860")
    img[trim] = rgb("#a8a294")
    img[trim & ((yy.astype(int) % 10) == 0)] = rgb("#8a8478")
    row = (yy // 6).astype(int)
    rng = np.random.default_rng(25)
    offs = rng.integers(0, 60, 400)
    plank = np.where((row % 2 == 0)[..., None], rgb("#c8b48c"), rgb("#c0ac84"))
    img[deck] = plank[deck]
    img[deck & ((yy % 6) < 1)] = rgb("#9a845e")
    img[deck & (((xx + offs[row % 400]) % 60) < 1)] = rgb("#9a845e")
    img[deck & ((yy % 6) == 1)] = rgb("#d8c8a4")
    # gold figurehead spike at the bow
    fh = (np.abs(BX) < 5 + (BY + 620) * 0.06) & (BY < -600) & (BY > -680)
    img[fh] = rgb("#ffc860")
    img[fh & (BX > 0)] = rgb("#c8963c")
    inside |= fh
    # compass-rose medallion in the middle strip
    rose_r = np.hypot(BX, BY)
    ang = np.arctan2(BY, BX)
    img[rose_r < 56] = rgb("#a8b8cc")
    img[(rose_r < 56) & (np.abs(rose_r - 52) < 3)] = rgb("#46967a")
    for k in range(8):
        a = k * math.pi / 4
        L = 50 if k % 2 == 0 else 32
        pt = (np.abs(np.sin(ang - a)) * rose_r < (1 - rose_r / L) * 9) & (np.cos(ang - a) > 0) & (rose_r < L)
        img[pt] = rgb("#f4f0e4") if k % 2 == 0 else rgb("#4a86d2")
        img[pt & (np.sin(ang - a) > 0)] = (rgb("#d8d0bc") if k % 2 == 0 else rgb("#2e5a9a"))
    img[rose_r < 6] = rgb("#ffc860")
    img[np.abs(rose_r - 56) < 1.2] = rgb("#5a6478")
    # helm at the stern, hatch near the bow
    wx, wy = P(0, 520)
    dw = np.hypot(xx - wx, yy - wy)
    spoke = np.abs(np.sin(np.arctan2(yy - wy, xx - wx) * 4)) < 0.25
    img[(np.abs(dw - 9) < 1.2) | ((dw < 9) & spoke)] = rgb("#5a3a24")
    img[(dw < 12) & (dw > 9) & spoke] = rgb("#845834")
    img[dw < 2.5] = rgb("#ffc860")
    hx, hy = P(0, -470)
    hatch = (np.abs(xx - hx) < 16) & (np.abs(yy - hy) < 10)
    img[hatch] = rgb("#845834")
    img[hatch & ((np.abs(xx - hx) > 14) | (np.abs(yy - hy) > 8))] = rgb("#5a3a24")
    img[hatch & (np.abs(xx - hx) < 0.6)] = rgb("#5a3a24")
    img[(np.abs(xx - hx - 3) < 1) & (np.abs(yy - hy) < 1)] = rgb("#ffc860")
    # propeller outriggers: a strut out of each side with an engine pod
    outrig = np.zeros((H, W), bool)
    FXW = {"props": []}
    for sx in (-1, 1):
        for by in (-260, 300):
            cx, cy = P(sx * 372, by)
            strut = (np.abs(yy - cy) < 3) & (np.abs(BX) > 300) & (np.abs(BX) < 372) & (np.sign(BX) == sx)
            img[strut] = rgb("#845834")
            img[strut & (np.abs(yy - cy) < 1)] = rgb("#c8b48c")
            pod = np.hypot((xx - cx) / 7, (yy - cy) / 13) < 1
            img[pod] = rgb("#8a8478")
            img[pod & (xx < cx)] = rgb("#c8c0b0")
            img[pod & (np.abs(yy - cy + 4) < 1)] = rgb("#ffc860")
            outrig |= strut | pod
            FXW["props"].append([sx * 372, by - 28])
    # two long balloon envelopes riding alongside on rigging
    env = np.zeros((H, W), bool)
    for sx in (-1, 1):
        cx, cy = P(sx * 520, -20)
        e = np.hypot((xx - cx) / 48, (yy - cy) / 300) < 1
        stripe = (np.abs(np.sin((xx - cx) * 0.2)) < 0.3)
        img[e] = rgb("#d6604f")
        img[e & stripe] = rgb("#a84a3c")
        img[e & ((xx - cx) * -sx > 18)] = rgb("#e8806a")
        img[e & ~np.roll(e, 2, 1) | e & ~np.roll(e, -2, 1)] = rgb("#281a16")
        fin = (np.abs(xx - cx) < 22) & (yy > cy + 250) & (yy < cy + 300) & (np.abs(xx - cx) < (yy - cy - 250) * 0.6)
        img[fin & ~e] = rgb("#46967a")
        env |= e | fin
        for by in (-360, -120, 120, 360):
            ry = P(0, by)[1]
            rig = (np.abs(yy - ry - (np.abs(BX) - 330) * 0.15) < 0.6) & (np.abs(BX) > 330) & (np.abs(BX) < 472) & (np.sign(BX) == sx)
            img[rig] = rgb("#5a3a24")
            env |= rig
    FX["wind"] = sky_tile()
    FX["wind"].update(FXW)
    save("wind", img, inside | outrig | env)


# ---------------------------------------------------------------- earth
def earth():
    """Crystal mine (Chronicle 2026-12-24): large purple-grey cave flagstones
    with dark seams, faceted crystal clusters glowing in the margins, mine
    cart rails on sleepers down one side, timber shaft frames, cracked
    boulders and pebbles near the edges. Crystal glints, dust and lantern
    flicker move in game."""
    edge, idx = voronoi(31, 150)
    rng = np.random.default_rng(32)
    tone = rng.choice([0, 1, 2], 150)
    img = np.zeros((H, W, 3), np.float32)
    base = [rgb("#4a4058"), rgb("#463c54"), rgb("#504660")]
    for t in range(3):
        img[tone[idx] == t] = base[t]
    wear = value_noise(34, 10, 2)
    img[(wear > 0.66) & (edge > 2)] = img[(wear > 0.66) & (edge > 2)] * 0.92
    img[edge < 1.4] = rgb("#2c2438")
    img[(edge >= 1.4) & (edge < 2.4) & (np.roll(edge, 2, 0) < 1.4)] = rgb("#6a5e78")
    # rough cave rock beyond the floor
    out = np.abs(BX) > 390 + (value_noise(35, 16, 2) - 0.5) * 90
    e2, i2 = voronoi(36, 300)
    rock = np.where((i2 % 3 == 0)[..., None], rgb("#2c2438"), rgb("#342a40"))
    img[out] = rock[out]
    img[out & (e2 < 1.2)] = rgb("#1a1522")
    img[out & (e2 >= 1.2) & (e2 < 2.2)] = rgb("#4a4058")
    # mine-cart rails down the left margin
    rx, _ = P(-345, 0)
    sleeper = (np.abs(xx - rx) < 11) & ((yy.astype(int) % 9) < 3)
    img[sleeper] = rgb("#5a3e28")
    img[sleeper & ((yy.astype(int) % 9) == 0)] = rgb("#8c6440")
    for off in (-7, 6):
        r = np.abs(xx - rx - off) < 1
        img[r] = rgb("#8a8a9a")
        img[np.abs(xx - rx - off + 1) < 0.5] = rgb("#c8c8d8")
    # timber shaft frames: a dark pit with a timber collar
    for bx, by in ((360, -330), (-470, 420)):
        cx, cy = P(bx, by)
        frame = (np.abs(xx - cx) < 20) & (np.abs(yy - cy) < 15)
        pit = (np.abs(xx - cx) < 15) & (np.abs(yy - cy) < 10)
        img[frame] = rgb("#8c6440")
        img[frame & ((np.abs(yy - cy) > 13) | (np.abs(xx - cx) > 18))] = rgb("#5a3e28")
        img[frame & (np.abs(yy - cy + 14) < 1)] = rgb("#b08458")
        img[pit] = rgb("#0e0a14")
        img[pit & (yy < cy - 7)] = rgb("#1a1522")
        img[(np.abs(xx - cx) < 15) & (np.abs(yy - cy) < 1)] = rgb("#5a3e28")
        img[(np.abs(xx - cx - 5) < 1) & (np.abs(yy - cy) < 10)] = rgb("#5a3e28")
    # crystal clusters, faceted, with violet / teal glow pools
    clusters = [(330, -120, 0), (-330, -300, 1), (360, 300, 1), (-560, 120, 0), (560, -40, 1), (-470, -470, 0), (480, 600, 0)]
    FX["earth"] = {"crystals": []}
    glow = np.zeros((H, W), np.float32)
    for bx, by, kind in clusters:
        cx, cy = P(bx, by)
        glow += np.exp(-(((xx - cx) ** 2 + (yy - cy) ** 2) / 40.0 ** 2))
    g = np.clip(glow, 0, 1)[..., None]
    img = img * (1 - 0.35 * g) + rgb("#8a6ac8") * 0.35 * g
    for bx, by, kind in clusters:
        cx, cy = P(bx, by)
        cols = [(rgb("#8a5ad0"), rgb("#d8b8ff"), rgb("#5a3a9a")), (rgb("#3ab0b8"), rgb("#a0f0f0"), rgb("#1e6a78"))]
        for k in range(7):
            a = math.radians(rng.uniform(0, 360) if k else -90)
            L, w = rng.uniform(14, 26), rng.uniform(4, 7)
            c = cols[(kind + (k % 3 == 2)) % 2]
            for t in np.arange(0, L, 0.4):
                ww = w * (1 - (t / L) ** 3) if t < L * 0.75 else w * (1 - t / L) * 3.2 * (1 - 0.75 ** 3)
                for sgn in np.arange(-ww, ww, 0.4):
                    x = cx + math.cos(a) * t - math.sin(a) * sgn
                    y = cy + math.sin(a) * t + math.cos(a) * sgn
                    if 0 <= x < W and 0 <= y < H:
                        img[int(y), int(x)] = c[1] if abs(sgn) < 0.6 else (c[0] if sgn < 0 else c[2])
        img[(np.hypot(xx - cx, yy - cy) < 3)] = rgb("#f4ecff")
        FX["earth"]["crystals"].append({"at": [bx, by], "size": 34.0, "kind": kind})
    # boulders and pebbles near the edges
    for k in range(26):
        side = rng.choice([-1, 1])
        bx, by = side * rng.uniform(300, 640), rng.uniform(-780, 880)
        r = rng.uniform(4, 12)
        cx, cy = P(bx, by)
        d = np.hypot(xx - cx, (yy - cy) * 1.2)
        img[d < r + 1] = rgb("#1a1522")
        img[d < r] = rgb("#5a5262")
        img[(d < r) & ((xx - cx) + (yy - cy) < -r * 0.3)] = rgb("#7e768a")
    speckle(img, 33, 500, rgb("#6a5e78"))
    save("earth", img)


# ---------------------------------------------------------------- thunder
def storm_tile():
    """Night storm clouds that tile top to bottom; field_fx.gd scrolls them
    down under the flying temple platform. Remains of the thunder temple
    ride on cloud banks and drift past: torn tower stumps, a broken arch,
    fallen columns and loose blocks."""
    use_grid(SCROLL_H)
    n = value_noise(41, 40, 3, wrap=True)
    img = bands(n, [rgb("#16162c"), rgb("#1e1e3c"), rgb("#28284a"), rgb("#34325a")], [0.4, 0.52, 0.64])
    img[(n > 0.64) & (np.roll(n, 3, axis=0) <= 0.64)] = rgb("#4a4672")
    img[(n > 0.7) & (np.roll(n, 3, axis=0) <= 0.7)] = rgb("#6a6496")
    rng = np.random.default_rng(46)
    ruins = []

    def cloud_bank(bx, by, rx, ry, seed):
        m = blob(bx, by, rx, ry, seed, 0.3)
        img[m] = rgb("#4a4672")
        img[m & ~np.roll(m, 3, 0)] = rgb("#8a84b4")
        img[m & ~np.roll(m, -3, 0)] = rgb("#34325a")
        return m

    def stone(m, lit=True):
        img[m] = rgb("#a8a294")
        if lit:
            img[m & ~np.roll(m, 2, 0)] = rgb("#d8d2c4")
        img[m & ~np.roll(m, -2, 0)] = rgb("#6c6a7c")

    # a torn tower stump on a cloud bank (left, high)
    cloud_bank(-560, -480, 220, 120, 1)
    cx, cy = P(-560, -500)
    d = np.hypot(xx - cx, yy - cy)
    a = np.arctan2(yy - cy, xx - cx)
    jag = 20 + np.sin(a * 7) * 3 + np.sin(a * 13) * 1.5
    img[d < jag + 1] = rgb("#281a16")
    stone(d < jag)
    img[d < jag * 0.45] = rgb("#3a3848")
    img[d < jag * 0.22] = rgb("#e6b43c")
    ruins.append([-560, -500])
    # a broken arch on a cloud bank (right, middle)
    cloud_bank(600, 60, 240, 120, 2)
    for sx in (-1, 1):
        cx, cy = P(600 + sx * 50, 50)
        stone((np.abs(xx - cx) < 7) & (np.abs(yy - cy) < 7))
    cx, cy = P(575, 50)
    stone((np.abs(xx - cx) < 20) & (np.abs(yy - cy) < 4))
    img[(np.abs(xx - cx) < 2) & (np.abs(yy - cy) < 2)] = rgb("#e6b43c")
    # fallen column drums and loose blocks on a low bank (left, low)
    cloud_bank(-600, 420, 200, 110, 3)
    for k in range(3):
        cx, cy = P(-640 + k * 40, 400 + k * 14)
        stone(np.hypot((xx - cx) / 9, (yy - cy) / 5) < 1)
    # loose blocks drifting in the open storm
    for k in range(14):
        bx, by = rng.choice([-1, 1]) * rng.uniform(470, 760), rng.uniform(-780, 780)
        cx, cy = P(bx, by)
        sz = rng.uniform(3, 7)
        stone((np.abs(xx - cx) < sz) & (np.abs(yy - cy) < sz * 0.7))
    speckle(img, 45, 300, rgb("#9aa0d8"))
    save("thunder", img, suffix="_scroll")
    use_grid(GROUND_H)
    return {"ruins": ruins}


def thunder():
    """Flying temple platform (Chronicle 2026-12-24, redesigned): the field
    is the great octagonal sanctum floor of the thunder temple, torn loose
    and flying up through the storm. Flagstones with gold lightning rays
    running out from a round bolt medallion in the middle strip, a carved
    border band with violet bolt tiles and a gold inlay line, broken column
    bases standing round the rim, two torn tower stumps at opposite corners,
    a cracked corner broken away, and a rocky underside hung with glowing
    storm crystals. Only the platform is drawn here; the storm and the
    temple remains on the clouds scroll past under it (thunder_scroll.png)."""
    from matplotlib.path import Path as MPath
    img = np.zeros((H, W, 3), np.float32)
    rng = np.random.default_rng(42)
    HX, TOP, BOT, CUT = 370.0, -400.0, 460.0, 190.0
    cy0 = (TOP + BOT) / 2
    u = np.abs(BX)
    v = np.abs(BY - cy0)
    hy = (BOT - TOP) / 2
    oct_d = np.maximum(np.maximum(u - HX, v - hy), (u - HX) + (v - hy) + CUT)   # <0 inside
    rough = (value_noise(43, 5, 2) - 0.5) * 10
    # a corner broken away (upper right) and a bite out of the lower left rim
    broken = (np.hypot(BX - 330, BY + 380) < 110 + rough * 2) | (np.hypot(BX + 400, BY - 300) < 60 + rough * 2)
    floor = (oct_d + rough < 0) & ~broken
    # underside: thick rock showing below the lower edges, with hanging crystals
    under = np.zeros((H, W), bool)
    for k in range(1, 30):
        under |= np.roll(floor, k, axis=0)
    under &= ~floor
    img[under] = rgb("#34324a")
    img[under & np.roll(floor, 4, axis=0)] = rgb("#5a5870")
    img[under & (np.sin(yy * 0.8 + xx * 0.07) > 0.75)] = rgb("#2a283e")
    img[under & ~np.roll(under, -2, 0)] = rgb("#1e1c30")
    ys, xs = np.nonzero(under & ~np.roll(under, -1, 0))
    for k in rng.choice(len(xs), min(len(xs), 16), replace=False):
        x, y = xs[k], ys[k]
        L = rng.integers(7, 16)
        for t in range(L):
            w = max(0, int((L - t) / 3))
            if y + t < H:
                img[y + t, max(0, x - w):x + w + 1] = rgb("#ffe650") if t % 3 else rgb("#e6b43c")
                under[y + t, max(0, x - w):x + w + 1] = True
    # flagstones in staggered courses
    row = (yy // 16).astype(int)
    shift = (row % 2) * 10
    colk = ((xx + shift) // 20).astype(int)
    tn = rng.integers(0, 3, (H // 16 + 2, W // 20 + 3))
    tones = np.array([rgb("#6c6a7c"), rgb("#646274"), rgb("#74728a")])
    stone = tones[tn[row, colk]]
    img[floor] = stone[floor]
    img[floor & (((yy % 16) < 1) | (((xx + shift) % 20) < 1))] = rgb("#4a4858")
    img[floor & ((yy % 16) >= 1) & ((yy % 16) < 2)] = rgb("#86849a")
    # gold lightning rays running out from the centre, zigzagging
    cx, cy = P(0, 0)
    ang = np.arctan2(yy - cy, xx - cx)
    r = np.hypot(xx - cx, yy - cy)
    for k in range(8):
        a = k * math.pi / 4 + math.pi / 8
        zig = np.sin(r * 0.25) * 0.04
        ray = floor & (np.abs(((ang - a - zig + math.pi) % math.tau) - math.pi) * r < 1.2) & (r > 34)
        # kept faint so the slots read clearly over them
        img[ray] = img[ray] * 0.6 + rgb("#a8843c") * 0.4
    # border band: carved dark stone, a gold inlay line, violet bolt tiles
    band = floor & (oct_d + rough > -34)
    img[band] = rgb("#4a4858")
    img[band & (oct_d + rough > -4)] = rgb("#3a3848")
    img[band & (np.abs(oct_d + rough + 33) < 1.2)] = rgb("#86849a")
    img[band & (np.abs(oct_d + rough + 27) < 1.0)] = rgb("#e6b43c")
    tile_idx = ((xx + yy) // 12).astype(int)
    tiles = band & (oct_d + rough < -7) & (oct_d + rough > -22) & (tile_idx % 2 == 0)
    img[tiles] = rgb("#6e6496")
    img[tiles & ((xx + yy) % 12 < 2)] = rgb("#ffe650")
    # the round bolt medallion in the middle strip
    med = r < 30
    img[med] = rgb("#4a4858")
    img[r < 27] = rgb("#5a5870")
    img[np.abs(r - 28.5) < 0.8] = rgb("#e6b43c")
    runes = (np.abs(r - 23) < 1.3) & (np.sin(ang * 12) > 0.55)
    img[runes] = rgb("#e6b43c")
    bolt = MPath([(cx + a, cy + b) for a, b in ((3, -18), (-8, 2), (-1, 2), (-4, 18), (9, -3), (2, -3), (6, -18))])
    bm = bolt.contains_points(np.stack([xx.ravel(), yy.ravel()], 1)).reshape(H, W)
    img[bm] = rgb("#e6b43c")
    img[bm & (xx < cx)] = rgb("#ffe650")
    # cracks across the floor
    for _ in range(40):
        x, y = rng.uniform(0, W), rng.uniform(0, H)
        for step in range(rng.integers(10, 30)):
            ix, iy = int(x), int(y)
            if 0 <= ix < W and 0 <= iy < H and floor[iy, ix] and not med[iy, ix]:
                img[iy, ix] = rgb("#34325a")
            x += rng.choice((-1, 0, 1)); y += rng.choice((-1, 0, 1, 1))
    # broken column bases standing round the rim
    def column(bx, by, rad=9, tall=False):
        cx, cy = P(bx, by)
        d = np.hypot(xx - cx, yy - cy)
        a = np.arctan2(yy - cy, xx - cx)
        jag = rad + (np.sin(a * 5 + bx) * 1.2 if not tall else 0)
        img[(d < jag + 3) & (np.abs(np.abs(xx - cx) - (jag + 1)) < 2) & (np.abs(yy - cy) < jag + 3)] = rgb("#8a8478")
        img[d < jag + 1] = rgb("#281a16")
        img[d < jag] = rgb("#c4beb0")
        img[(d < jag) & (np.sin(a * 10) > 0.4)] = rgb("#a8a294")
        img[(d < jag * 0.6) & (yy < cy)] = rgb("#d8d2c4")
        if not tall:
            img[(d < jag * 0.45) & (np.sin(a * 3 + by) > 0)] = rgb("#8a8478")
    for by in (-200, -70, 70, 200):
        for sx in (-1, 1):
            if (sx, by) == (-1, 200):
                continue
            column(sx * 344, by)
    # torn tower stumps at two opposite corners
    for bx, by, sd in ((-255, -305, 44), (255, 365, 45)):
        cx, cy = P(bx, by)
        d = np.hypot(xx - cx, yy - cy)
        a = np.arctan2(yy - cy, xx - cx)
        jag = 19 + np.sin(a * 7 + sd) * 2.5 + np.sin(a * 13) * 1.5
        img[(d < jag + 7) & (value_noise(sd, 3, 1) > 0.5) & floor] = rgb("#8a8478")
        img[d < jag + 1] = rgb("#281a16")
        img[d < jag] = rgb("#c4beb0")
        img[(d < jag) & (np.cos(a + 2.3) < -0.2)] = rgb("#a8a294")
        img[(d < jag) & (np.abs(d - jag * 0.55) < 1)] = rgb("#8a8478")
        img[d < jag * 0.4] = rgb("#3a3848")
        img[d < jag * 0.25] = rgb("#e6b43c")
        floor |= d < jag + 1
    FX["thunder"] = storm_tile()
    save("thunder", img, floor | under)


# ---------------------------------------------------------------- slot tiles
# (Chronicle 2026-12-24) Each slot tile is a square, slightly sunken mark in
# the stage's own material with a thin lighter rim; the leader tile has a
# gold rim and corner studs. Materials from the reference sheet.
SLOT = {
    #           floor colours (2 tones),   seam,      rim,       dark lip
    "fire":    (("#2a201c", "#322622"), "#1a1214", "#ff7a1e", "#140c0c"),
    "earth":   (("#6a6474", "#625c6c"), "#4a4058", "#b482ff", "#2c2438"),
    "wind":    (("#d8c8a4", "#cebe98"), "#9a845e", "#a8a294", "#6a6458"),
    "thunder": (("#6c6a7c", "#646274"), "#4a4858", "#e6b43c", "#2e2c3c"),
    "water":   (("#5a4230", "#523c2c"), "#2e2016", "#c8a878", "#1a1008"),
}


def slot(name, leader):
    S = 26
    (f1, f2), seam, rimc, lip = SLOT[name]
    f1, f2, seam, rimc, lip = (tuple(rgb(c).astype(int)) for c in (f1, f2, seam, rimc, lip))
    a = np.zeros((S, S, 4), np.uint8)
    rng = np.random.default_rng(len(name))
    for y in range(S):
        for x in range(S):
            cut = min(x, S - 1 - x) + min(y, S - 1 - y)
            if cut < 2:
                continue
            e = min(x, y, S - 1 - x, S - 1 - y)
            if e == 0 or cut == 2:
                a[y, x] = (*lip, 235)                               # dark groove
            elif e == 1:
                a[y, x] = (*rimc, 230) if (y > 1 and x > 1) else (*[int(c * 0.6) for c in rimc], 230)
            elif e == 2 and (y == 2 or x == 2):
                a[y, x] = (0, 0, 0, 120)                            # shadow under the upper lip
            else:
                # the material
                if name in ("wind", "water"):
                    band = (x - 3) // 5 if name == "water" else (y - 3) // 5
                    on_seam = ((x - 3) % 5 == 4) if name == "water" else ((y - 3) % 5 == 4)
                    c = seam if on_seam else (f1 if band % 2 == 0 else f2)
                elif name in ("thunder", "earth"):
                    c = seam if (x == 12 or (y == 12 and name == "thunder") or (y == 9 and x < 12 and name == "earth") or (y == 16 and x > 12 and name == "earth")) else (f1 if (x < 12) ^ (y < 12) else f2)
                else:
                    c = f1 if rng.random() < 0.7 else f2
                    if (x + y * 3) % 11 == 0 and 4 < x < 21 and 4 < y < 21:
                        c = seam
                a[y, x] = (*c, 225)
    if name == "thunder":
        for x in range(5, 21):                                      # faint gold rune line
            if x % 3:
                a[20, x] = (230, 180, 60, 150)
    if name == "fire":
        for x, y in ((7, 8), (8, 9), (16, 15), (17, 16), (18, 16)):
            a[y, x] = (255, 122, 30, 200)
    if name == "water":
        for y in range(3, 23, 4):                                   # rope binding on the rim
            for x in (1, S - 2):
                a[y, x] = (138, 112, 80, 240)
            a[1, y] = a[S - 2, y] = (138, 112, 80, 240)
    if leader:
        for y in range(S):
            for x in range(S):
                e = min(x, y, S - 1 - x, S - 1 - y)
                if e == 1 and min(x, S - 1 - x) + min(y, S - 1 - y) > 2:
                    a[y, x] = (255, 214, 96, 240)
        for x, y in ((3, 3), (S - 4, 3), (3, S - 4), (S - 4, S - 4)):
            a[y, x] = (255, 244, 184, 255)
            a[y + (1 if y < 13 else -1), x] = (168, 120, 40, 255)
    return Image.fromarray(a, "RGBA")


for name, fn in (("fire", fire), ("water", water), ("wind", wind), ("earth", earth), ("thunder", thunder)):
    if os.environ.get("ONLY") and os.environ["ONLY"] != name:
        continue
    fn()
    slot(name, False).save(os.path.join(OUT, name + "_slot.png"))
    slot(name, True).save(os.path.join(OUT, name + "_leader.png"))
with open(os.path.join(OUT, "field_fx.json"), "w") as f:
    json.dump(FX, f)
print("ok")
