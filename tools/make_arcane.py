"""Arcane summoner kit (Chronicle 2026-12-23, option B): a summoner's tome
look, deep indigo vellum, silver corner fittings, faint violet rune circles,
glowing violet accents. Drawn by hand in code.
Pieces (1x, 2x copies in x2/): panel, box, row_lit, row_dim, button,
tab_on, tab_off, node, node_on, tree_frame, strip, arrow_l/r,
bench_tray, bench_slot, bench_leader.
python tools/make_arcane.py -> Sprites/UI/arcane/"""
import os, random
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "Sprites", "UI", "arcane")
INK = (14, 11, 26, 255)
VELLUM_DARK = (30, 24, 56, 255)
VELLUM = (40, 33, 76, 255)
VELLUM_MID = (48, 40, 90, 255)
VELLUM_LIGHT = (66, 56, 118, 255)
INSET = (24, 20, 44, 255)
RULE = (74, 70, 120, 255)
RUNE = (78, 62, 140, 255)
SILVER_DARK = (90, 105, 136, 255)
SILVER = (160, 172, 196, 255)
SILVER_LIGHT = (226, 232, 244, 255)
GLOW_DARK = (106, 72, 200, 255)
GLOW = (154, 107, 255, 255)
GLOW_LIGHT = (214, 184, 255, 255)
DIM = (30, 28, 46, 255)
DIM_EDGE = (58, 56, 82, 255)


def base(W, H, cut=1):
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    for y in range(H):
        for x in range(W):
            c = min(x, W - 1 - x) + min(y, H - 1 - y)
            if c < cut:
                continue
            e = min(x, y, W - 1 - x, H - 1 - y)
            px[x, y] = INK if (e == 0 or c == cut) else None or VELLUM
    return im, px


def cloth(px, x0, y0, x1, y1, seed):
    rnd = random.Random(seed)
    for y in range(y0, y1):
        for x in range(x0, x1):
            px[x, y] = rnd.choice((VELLUM,) * 10 + (VELLUM_MID,) * 3 + (VELLUM_DARK,))


def bracket(px, x, y, dx, dy, n=5):
    """Silver L-shaped corner fitting with a rivet."""
    for i in range(n):
        px[x + dx * i, y] = SILVER if i else SILVER_LIGHT
        px[x, y + dy * i] = SILVER if i else SILVER_LIGHT
        px[x + dx * i, y + dy] = SILVER_DARK
        px[x + dx, y + dy * i] = SILVER_DARK
    px[x + dx, y + dy] = SILVER_DARK
    px[x + dx * 2, y + dy * 2] = SILVER_LIGHT


def rune_circle(px, cx, cy, r):
    for a in range(0, 360, 12):
        import math
        x = round(cx + r * math.cos(math.radians(a)))
        y = round(cy + r * math.sin(math.radians(a)))
        px[x, y] = RUNE
    for dx, dy in ((0, -r + 2), (r - 2, 0), (0, r - 2), (-r + 2, 0)):
        px[cx + dx, cy + dy] = RUNE


def ring_centered(px, W, H, r, color, dotted=True):
    """A ring centred on the image's true middle ((W-1)/2, (H-1)/2), built
    mirror-symmetric so it can't lean to one side."""
    import math
    cx, cy = (W - 1) / 2.0, (H - 1) / 2.0
    for y in range(H):
        for x in range(W):
            if abs(math.hypot(x - cx, y - cy) - r) < 0.55:
                qx, qy = min(x, W - 1 - x), min(y, H - 1 - y)
                if not dotted or (qx + qy) % 2 == 0:
                    px[x, y] = color


def panel():
    W, H = 48, 48
    im, px = base(W, H, 2)
    cloth(px, 1, 1, W - 1, H - 1, 3)
    for y in range(H):
        for x in range(W):
            c = min(x, W - 1 - x) + min(y, H - 1 - y)
            if c < 2:
                px[x, y] = (0, 0, 0, 0)
            elif min(x, y, W - 1 - x, H - 1 - y) == 0 or c == 2:
                px[x, y] = INK
            elif min(x, y, W - 1 - x, H - 1 - y) == 1:
                px[x, y] = VELLUM_LIGHT if (y == 1 or x == 1) else VELLUM_DARK
    for cx, cy in ((10, 10), (W - 11, 10), (10, H - 11), (W - 11, H - 11)):
        rune_circle(px, cx, cy, 5)
    bracket(px, 2, 2, 1, 1)
    bracket(px, W - 3, 2, -1, 1)
    bracket(px, 2, H - 3, 1, -1)
    bracket(px, W - 3, H - 3, -1, -1)
    return im


def box():
    W, H = 24, 24
    im, px = base(W, H, 1)
    for y in range(1, H - 1):
        for x in range(1, W - 1):
            px[x, y] = INSET
    for x in range(1, W - 1):
        px[x, 1] = INK
        px[x, H - 2] = VELLUM
    for y in range(3, H - 3):
        px[3, y] = RULE
        px[W - 4, y] = RULE
    for x in range(3, W - 3):
        px[x, 3] = RULE
        px[x, H - 4] = RULE
    for x, y in ((3, 3), (W - 4, 3), (3, H - 4), (W - 4, H - 4)):
        px[x, y] = SILVER
    return im


def row(lit):
    W, H = 24, 18
    im, px = base(W, H, 1)
    fill = VELLUM_MID if lit else DIM
    for y in range(1, H - 1):
        for x in range(1, W - 1):
            px[x, y] = fill
    edge, edge_hi = (GLOW_DARK, GLOW) if lit else (DIM_EDGE, DIM_EDGE)
    for x in range(1, W - 1):
        px[x, 1] = edge_hi
        px[x, H - 2] = edge
    for y in range(1, H - 1):
        px[1, y] = edge_hi
        px[W - 2, y] = edge
    if lit:
        for x in range(2, W - 2):
            px[x, 2] = VELLUM_LIGHT
        for x, y in ((3, 3), (W - 4, 3), (3, H - 4), (W - 4, H - 4)):
            px[x, y] = GLOW_LIGHT
    return im


def button():
    W, H = 24, 16
    im, px = base(W, H, 1)
    for y in range(1, H - 1):
        for x in range(1, W - 1):
            px[x, y] = VELLUM_MID
    for x in range(1, W - 1):
        px[x, 1] = SILVER_LIGHT
        px[x, 2] = SILVER_DARK
        px[x, H - 2] = VELLUM_DARK
        px[x, H - 3] = VELLUM
    for y in range(3, H - 2):
        px[1, y] = VELLUM_LIGHT
        px[W - 2, y] = VELLUM_DARK
    return im


def tab(on):
    W, H = 24, 16
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    for y in range(H):
        for x in range(W):
            if min(x, W - 1 - x) + y < 2:
                continue
            e = min(x, y, W - 1 - x)
            if e == 0 or min(x, W - 1 - x) + y == 2:
                px[x, y] = INK
            elif y == 1:
                px[x, y] = GLOW_LIGHT if on else SILVER_DARK
            elif y == 2 and on:
                px[x, y] = GLOW
            else:
                px[x, y] = (VELLUM_MID if on else DIM)
    if on:
        for x in range(1, W - 1):
            px[x, H - 1] = VELLUM_MID
    else:
        for x in range(0, W):
            px[x, H - 1] = INK
    return im


def node(on):
    W, H = 24, 24
    im, px = base(W, H, 1)
    for y in range(1, H - 1):
        for x in range(1, W - 1):
            px[x, y] = INSET if not on else VELLUM_MID
    edge = GLOW if on else RULE
    for x in range(1, W - 1):
        px[x, 1] = edge
        px[x, H - 2] = edge
    for y in range(1, H - 1):
        px[1, y] = edge
        px[W - 2, y] = edge
    bracket(px, 1, 1, 1, 1, 4)
    bracket(px, W - 2, 1, -1, 1, 4)
    bracket(px, 1, H - 2, 1, -1, 4)
    bracket(px, W - 2, H - 2, -1, -1, 4)
    return im


def tree_frame():
    """Evolution tree box: dark inset vellum with a faint dot grid, a
    double silver rule and rune-circle corners."""
    W, H = 32, 32
    im, px = base(W, H, 1)
    for y in range(1, H - 1):
        for x in range(1, W - 1):
            px[x, y] = INSET
    for x in range(1, W - 1):
        px[x, 1] = INK
    for i in range(2, W - 2):
        for e in (2, 4):
            px[i, e] = SILVER_DARK if e == 2 else RULE
            px[i, H - 1 - e] = SILVER_DARK if e == 2 else RULE
            px[e, i] = SILVER_DARK if e == 2 else RULE
            px[W - 1 - e, i] = SILVER_DARK if e == 2 else RULE
    for cx, cy in ((6, 6), (W - 7, 6), (6, H - 7), (W - 7, H - 7)):
        px[cx, cy] = GLOW
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            px[cx + dx, cy + dy] = RUNE
    for x, y in ((2, 2), (W - 3, 2), (2, H - 3), (W - 3, H - 3)):
        px[x, y] = SILVER_LIGHT
    return im


def strip():
    """Leader selection rail: a recessed shelf with silver rails top and
    bottom, studded every few pixels."""
    W, H = 24, 24
    im, px = base(W, H, 1)
    for y in range(1, H - 1):
        for x in range(1, W - 1):
            px[x, y] = INSET
    for x in range(1, W - 1):
        for y, c in ((1, SILVER_LIGHT), (2, SILVER), (3, SILVER_DARK), (H - 4, SILVER_LIGHT), (H - 3, SILVER), (H - 2, SILVER_DARK)):
            px[x, y] = c
    for y in range(4, H - 4):
        px[1, y] = SILVER_DARK
        px[W - 2, y] = SILVER_DARK
    for x in (5, 12, 18):
        px[x, 2] = SILVER_LIGHT
        px[x, H - 3] = SILVER_LIGHT
    return im


def arrow(direction):
    """Small arcane button with a silver chevron (for the leader rail)."""
    W, H = 14, 20
    im, px = base(W, H, 1)
    for y in range(1, H - 1):
        for x in range(1, W - 1):
            px[x, y] = VELLUM_MID
    for x in range(1, W - 1):
        px[x, 1] = VELLUM_LIGHT
        px[x, H - 2] = VELLUM_DARK
    for i in range(4):
        for t in range(2):
            x = 5 + i + t if direction > 0 else 8 - i - t
            px[x, 6 + i] = SILVER_LIGHT if t == 0 else SILVER
            px[x, 13 - i] = SILVER_LIGHT if t == 0 else SILVER
    return im


GOLD_DARK = (138, 98, 34, 255)
GOLD = (214, 166, 64, 255)
GOLD_LIGHT = (255, 226, 140, 255)


def bench_tray():
    """Bench tray (Chronicle 2026-12-23): a summoner's tab that sits on top
    of the gate bar. Cut top corners, open flat bottom, silver brackets and
    rune circles in the top corners, a violet glow line under the lip."""
    W, H = 48, 32
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    cloth(px, 0, 0, W, H, 9)
    for y in range(H):
        for x in range(W):
            c = min(x, W - 1 - x) + y
            if c < 3:
                px[x, y] = (0, 0, 0, 0)
            elif y == 0 or x in (0, W - 1) or c == 3:
                px[x, y] = INK
            elif y == 1 or x in (1, W - 2):
                px[x, y] = VELLUM_LIGHT if (y == 1 or x == 1) else VELLUM_DARK
    for x in range(3, W - 3):
        px[x, 3] = GLOW_DARK
    for x in range(1, W - 1):
        px[x, H - 1] = INK
        px[x, H - 2] = VELLUM_DARK
    for cx in (9, W - 10):
        rune_circle(px, cx, 12, 5)
    bracket(px, 3, 3, 1, 1)
    bracket(px, W - 4, 3, -1, 1)
    return im


def bench_slot(gold):
    """A socket in the tray: dark inset with a faint rune ring; the leader
    spot has a gold rim."""
    W, H = 24, 24
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    rim, rim_hi, rim_lo = (GOLD, GOLD_LIGHT, GOLD_DARK) if gold else (SILVER_DARK, SILVER, INK)
    for y in range(H):
        for x in range(W):
            c = min(x, W - 1 - x) + min(y, H - 1 - y)
            if c < 2:
                continue
            e = min(x, y, W - 1 - x, H - 1 - y)
            if e == 0 or c == 2:
                px[x, y] = INK
            elif e == 1:
                px[x, y] = rim_lo if (y == 1 or x == 1) else rim_hi
            else:
                px[x, y] = INSET
    for x in range(2, W - 2):
        px[x, 2] = INK
    ring_centered(px, W, H, 7.5, RUNE)
    for x, y in ((3, 3), (W - 4, 3), (3, H - 4), (W - 4, H - 4)):
        px[x, y] = rim
    return im


ELEMENTS = {
    # rim, rim_hi, rim_lo, inner, ring (from the act banner palettes)
    "fire": ((196, 98, 40), (250, 184, 92), (86, 22, 18), (40, 16, 16), (255, 150, 50)),
    "water": ((70, 130, 190), (190, 236, 255), (14, 38, 88), (12, 24, 50), (110, 205, 240)),
    "wind": ((92, 170, 140), (214, 250, 228), (22, 66, 58), (14, 36, 34), (166, 236, 198)),
    "earth": ((136, 104, 60), (214, 182, 120), (66, 46, 26), (34, 26, 18), (190, 222, 118)),
    "thunder": ((196, 160, 48), (255, 236, 130), (32, 28, 68), (22, 20, 44), (248, 208, 58)),
}


def leader_socket(name):
    """The Leader spot (Chronicle 2026-12-23): the leader's element colours,
    a double metal rim, an element rune ring and bright corner studs."""
    rim, hi, lo, inner, ring = (c + (255,) for c in ELEMENTS[name])
    W, H = 24, 24
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    for y in range(H):
        for x in range(W):
            c = min(x, W - 1 - x) + min(y, H - 1 - y)
            if c < 2:
                continue
            e = min(x, y, W - 1 - x, H - 1 - y)
            if e == 0 or c == 2:
                px[x, y] = INK
            elif e == 1:
                px[x, y] = hi if (y == 1 or x == 1) else rim
            elif e == 2:
                px[x, y] = lo
            else:
                px[x, y] = inner
    ring_centered(px, W, H, 6.5, ring, dotted=False)
    for x, y in ((11, 4), (12, 4), (11, 19), (12, 19), (4, 11), (4, 12), (19, 11), (19, 12)):
        px[x, y] = hi
    for x, y in ((3, 3), (W - 4, 3), (3, H - 4), (W - 4, H - 4)):
        px[x, y] = hi
        px[x + (1 if x < 12 else -1), y] = ring
        px[x, y + (1 if y < 12 else -1)] = ring
    return im


pieces = {"bench_tray": bench_tray(), "bench_slot": bench_slot(False), "bench_leader": bench_slot(True), "tree_frame": tree_frame(), "strip": strip(), "arrow_l": arrow(-1), "arrow_r": arrow(1), "panel": panel(), "box": box(), "row_lit": row(True), "row_dim": row(False), "button": button(),
          "tab_on": tab(True), "tab_off": tab(False), "node": node(False), "node_on": node(True)}
for el in ELEMENTS:
    pieces["leader_" + el] = leader_socket(el)
for name, im in pieces.items():
    im.save(os.path.join(OUT, name + ".png"))
    im.resize((im.width * 2, im.height * 2), Image.NEAREST).save(os.path.join(OUT, "x2", name + ".png"))
print("ok")
