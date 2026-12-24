"""Battlefield props (Chronicle 2026-12-23): small hand-drawn pixel props
placed around each act's field by scripts/battle/field_fx.gd. Drawn at 1x
(the game shows them at 2x, like the grounds) with a dark 1px outline.
Parts that move (flag cloth, vent glow, anemone tentacles, mushroom glow,
rune glow, rod sparks) are drawn in game, not here.
python tools/make_props.py -> Sprites/UI/fields/props/"""
import os, math
from PIL import Image, ImageDraw

OUT = os.environ.get("PROPS_OUT") or os.path.join(os.path.dirname(__file__), "..", "Sprites", "UI", "fields", "props")
os.makedirs(OUT, exist_ok=True)
INK = (16, 12, 20, 255)


def hexc(h, a=255):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (a,)


def canvas(w, h):
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def outline(im):
    """Adds a 1px ink outline around every opaque pixel."""
    src = im.copy()
    px, sp = im.load(), src.load()
    for y in range(im.height):
        for x in range(im.width):
            if sp[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < im.width and 0 <= ny < im.height and sp[nx, ny][3] and sp[nx, ny] != INK:
                    px[x, y] = INK
                    break
    return im


def save(name, im):
    outline(im).save(os.path.join(OUT, name + ".png"))


# ---------------------------------------------------------------- fire
def obsidian():
    im, d = canvas(20, 16)
    d.polygon([(2, 15), (5, 6), (9, 2), (12, 7), (15, 4), (18, 15)], fill=hexc("#2a2030"))
    d.polygon([(5, 6), (9, 2), (10, 9), (7, 15), (2, 15)], fill=hexc("#3e3048"))
    d.line([(9, 2), (10, 9)], fill=hexc("#5a4a68"))
    d.line([(11, 10), (13, 12), (12, 15)], fill=hexc("#ff7a2e"))
    d.point((13, 12), fill=hexc("#ffd070"))
    return im


def skull():
    im, d = canvas(14, 12)
    d.ellipse([2, 1, 11, 9], fill=hexc("#d8ccb0"))
    d.rectangle([4, 8, 9, 10], fill=hexc("#c4b898"))
    d.rectangle([4, 4, 5, 6], fill=hexc("#2a1c18"))
    d.rectangle([8, 4, 9, 6], fill=hexc("#2a1c18"))
    d.point((6, 7), fill=hexc("#2a1c18")); d.point((7, 7), fill=hexc("#2a1c18"))
    d.line([(5, 10), (5, 11)], fill=hexc("#8a7c60")); d.line([(8, 10), (8, 11)], fill=hexc("#8a7c60"))
    d.line([(3, 2), (5, 1)], fill=hexc("#f4ecd8"))
    return im


def vent():
    im, d = canvas(22, 14)
    d.polygon([(1, 13), (6, 4), (15, 4), (20, 13)], fill=hexc("#4a3028"))
    d.polygon([(1, 13), (6, 4), (9, 4), (7, 13)], fill=hexc("#5e3c30"))
    d.ellipse([6, 2, 15, 6], fill=hexc("#2a1814"))
    d.ellipse([8, 3, 13, 5], fill=hexc("#c8401c"))
    return im


def stump():
    im, d = canvas(16, 18)
    d.rectangle([5, 6, 10, 16], fill=hexc("#2a201c"))
    d.line([(6, 6), (6, 16)], fill=hexc("#3e302a"))
    d.line([(10, 8), (14, 3)], fill=hexc("#2a201c"), width=2)
    d.line([(5, 9), (1, 5)], fill=hexc("#2a201c"), width=2)
    d.line([(7, 6), (8, 1)], fill=hexc("#2a201c"), width=2)
    d.point((8, 12), fill=hexc("#ff7a2e")); d.point((7, 14), fill=hexc("#c8401c"))
    d.rectangle([3, 16, 12, 17], fill=hexc("#1e1614"))
    return im


# ---------------------------------------------------------------- water
def clam():
    im, d = canvas(16, 12)
    d.pieslice([1, 1, 14, 16], 180, 360, fill=hexc("#c88aa0"))
    for x in (4, 7, 10):
        d.line([(7.5, 9), (x, 2)], fill=hexc("#a8687e"))
    d.rectangle([2, 8, 13, 10], fill=hexc("#e8b0c0"))
    d.ellipse([6, 6, 9, 9], fill=hexc("#f4f0ff"))
    d.point((7, 7), fill=(255, 255, 255, 255))
    return im


def starfish():
    im, d = canvas(14, 14)
    pts = []
    for k in range(10):
        r = 6.5 if k % 2 == 0 else 2.6
        a = -math.pi / 2 + k * math.pi / 5
        pts.append((7 + r * math.cos(a), 7 + r * math.sin(a)))
    d.polygon(pts, fill=hexc("#f0904a"))
    for k in range(5):
        a = -math.pi / 2 + k * 2 * math.pi / 5
        d.point((round(7 + 3.5 * math.cos(a)), round(7 + 3.5 * math.sin(a))), fill=hexc("#ffd0a0"))
    return im


def anchor():
    im, d = canvas(16, 18)
    c, hi = hexc("#5a6670"), hexc("#8a96a0")
    d.line([(8, 3), (8, 15)], fill=c, width=2)
    d.ellipse([6, 0, 10, 4], outline=c)
    d.line([(4, 5), (12, 5)], fill=c)
    d.arc([2, 8, 14, 17], 0, 180, fill=c, width=2)
    d.polygon([(1, 12), (3, 10), (4, 13)], fill=c)
    d.polygon([(15, 12), (13, 10), (12, 13)], fill=c)
    d.line([(8, 4), (8, 12)], fill=hi)
    d.point((5, 16), fill=hexc("#3e7a4a")); d.point((10, 16), fill=hexc("#3e7a4a"))
    return im


def chest():
    im, d = canvas(18, 14)
    d.rectangle([2, 6, 15, 13], fill=hexc("#6a4628"))
    d.pieslice([2, 1, 15, 11], 180, 360, fill=hexc("#7e5634"))
    d.rectangle([2, 6, 15, 7], fill=hexc("#a08048"))
    d.rectangle([8, 7, 9, 9], fill=hexc("#e0c060"))
    for x in (4, 13):
        d.line([(x, 2), (x, 13)], fill=hexc("#4a3a30"))
    d.point((11, 5), fill=hexc("#ffe080")); d.point((6, 4), fill=hexc("#ffe080"))
    d.line([(1, 13), (16, 13)], fill=hexc("#3e7a4a"))
    return im


def anemone_base():
    im, d = canvas(14, 8)
    d.ellipse([1, 2, 12, 7], fill=hexc("#6a5a70"))
    d.ellipse([3, 2, 10, 5], fill=hexc("#8a7a90"))
    return im


# ---------------------------------------------------------------- wind
def barrel():
    im, d = canvas(12, 16)
    d.ellipse([1, 1, 10, 14], fill=hexc("#8a5a34"))
    d.rectangle([1, 3, 10, 12], fill=hexc("#8a5a34"))
    d.line([(1, 4), (10, 4)], fill=hexc("#5a5a64")); d.line([(1, 11), (10, 11)], fill=hexc("#5a5a64"))
    d.line([(3, 2), (3, 13)], fill=hexc("#a8744a"))
    d.ellipse([2, 0, 9, 3], fill=hexc("#a8744a"))
    return im


def crate():
    im, d = canvas(14, 14)
    d.rectangle([1, 1, 12, 12], fill=hexc("#a07a48"))
    d.rectangle([1, 1, 12, 12], outline=hexc("#6a4a2a"))
    d.line([(2, 2), (11, 11)], fill=hexc("#6a4a2a")); d.line([(2, 11), (11, 2)], fill=hexc("#6a4a2a"))
    d.line([(2, 2), (11, 2)], fill=hexc("#c8a070"))
    return im


def flagpole():
    im, d = canvas(6, 26)
    d.rectangle([2, 2, 3, 24], fill=hexc("#5a5048"))
    d.point((2, 2), fill=hexc("#8a8078"))
    d.ellipse([1, 0, 4, 3], fill=hexc("#e0c060"))
    d.rectangle([0, 23, 5, 25], fill=hexc("#7a7468"))
    return im


def planter():
    im, d = canvas(14, 14)
    d.polygon([(2, 7), (11, 7), (10, 13), (3, 13)], fill=hexc("#b06a40"))
    d.line([(2, 7), (11, 7)], fill=hexc("#d08a5a"))
    for x, h, c in ((4, 2, "#4a9a5a"), (7, 0, "#5ab86a"), (10, 3, "#4a9a5a")):
        d.line([(x, 7), (x, h + 1)], fill=hexc(c))
        d.point((x - 1, h + 2), fill=hexc(c)); d.point((x + 1, h + 3), fill=hexc(c))
    d.point((7, 0), fill=hexc("#f0e070"))
    return im


# ---------------------------------------------------------------- earth
def mushroom():
    im, d = canvas(14, 14)
    d.rectangle([6, 7, 7, 13], fill=hexc("#d8d0e0"))
    d.pieslice([1, 1, 12, 13], 180, 360, fill=hexc("#7a4ab8"))
    d.point((4, 4), fill=hexc("#d8b8ff")); d.point((8, 3), fill=hexc("#d8b8ff")); d.point((9, 6), fill=hexc("#d8b8ff"))
    d.rectangle([9, 10, 10, 13], fill=hexc("#d8d0e0"))
    d.pieslice([7, 7, 12, 13], 180, 360, fill=hexc("#3ab0b8"))
    return im


def stalagmite():
    im, d = canvas(12, 20)
    d.polygon([(1, 19), (5, 1), (6, 1), (10, 19)], fill=hexc("#4a3e58"))
    d.polygon([(1, 19), (5, 1), (5, 19)], fill=hexc("#5a4e6a"))
    d.line([(3, 12), (7, 12)], fill=hexc("#3a3048")); d.line([(4, 7), (6, 7)], fill=hexc("#3a3048"))
    return im


def ore_rock():
    im, d = canvas(16, 12)
    d.polygon([(1, 11), (3, 4), (8, 1), (13, 3), (15, 11)], fill=hexc("#3c3048"))
    d.polygon([(1, 11), (3, 4), (8, 1), (7, 11)], fill=hexc("#4a3e58"))
    for x, y in ((5, 6), (10, 5), (9, 9)):
        d.rectangle([x, y, x + 1, y + 1], fill=hexc("#a0f0f0"))
    return im


def crystal_small():
    im, d = canvas(14, 16)
    d.polygon([(6, 15), (4, 5), (7, 0), (9, 5), (8, 15)], fill=hexc("#8a5ad0"))
    d.polygon([(6, 15), (4, 5), (7, 0), (7, 15)], fill=hexc("#c8a0ff"))
    d.polygon([(8, 15), (10, 8), (12, 6), (12, 15)], fill=hexc("#3ab0b8"))
    d.line([(11, 7), (11, 14)], fill=hexc("#a0f0f0"))
    d.polygon([(5, 15), (2, 10), (1, 11), (3, 15)], fill=hexc("#6a3ab0"))
    return im


# ---------------------------------------------------------------- thunder
def rune_stone():
    im, d = canvas(12, 18)
    d.polygon([(1, 17), (2, 3), (5, 0), (9, 1), (10, 17)], fill=hexc("#4a4860"))
    d.polygon([(1, 17), (2, 3), (5, 0), (5, 17)], fill=hexc("#5c5a74"))
    d.rectangle([0, 16, 11, 17], fill=hexc("#2e2c3c"))
    return im


def rubble():
    im, d = canvas(18, 10)
    for x0, y0, w, h, c in ((1, 4, 6, 5, "#5e5c70"), (6, 2, 7, 7, "#6a6678"), (12, 5, 5, 4, "#56546a")):
        d.rectangle([x0, y0, x0 + w - 1, y0 + h - 1], fill=hexc(c))
        d.line([(x0, y0), (x0 + w - 1, y0)], fill=hexc("#7a7688"))
    return im


def statue_head():
    im, d = canvas(16, 16)
    d.ellipse([2, 2, 13, 14], fill=hexc("#6a6678"))
    d.polygon([(2, 7), (8, 0), (14, 7)], fill=hexc("#7a7688"))
    d.rectangle([5, 7, 6, 8], fill=hexc("#2e2c3c")); d.rectangle([9, 7, 10, 8], fill=hexc("#2e2c3c"))
    d.line([(7, 9), (7, 11)], fill=hexc("#56546a"))
    d.line([(10, 3), (12, 9)], fill=hexc("#3e3c50"))
    d.rectangle([1, 13, 15, 15], fill=hexc("#56546a"))
    return im


def lightning_rod():
    im, d = canvas(10, 26)
    d.line([(5, 1), (5, 23)], fill=hexc("#8a6a3a"), width=2)
    d.line([(5, 1), (5, 22)], fill=hexc("#c8a060"))
    d.polygon([(4, 3), (5, 0), (6, 3)], fill=hexc("#f0d070"))
    d.line([(2, 8), (8, 8)], fill=hexc("#8a6a3a"))
    d.rectangle([2, 22, 8, 25], fill=hexc("#4a4860"))
    return im


# ================================================================ stage redesign
# (Chronicle 2026-12-24) Props from the Battle stage art reference sheet, one
# set per new stage. Bigger than the first set (about 24-36 x 24-52). Parts
# that move (smoke, crater glow, lava bubbles, embers, lantern light, windmill
# sails, pennant, rod sparks, emblem glow, tentacle sway) are drawn in game.
def px(d, pts, c):
    for p in pts:
        d.point(p, fill=hexc(c))


# ---------------------------------------------------------------- fire: volcano valley
def volcano_small():
    im, d = canvas(32, 26)
    d.polygon([(1, 25), (11, 6), (20, 6), (30, 25)], fill=hexc("#4a3229"))
    d.polygon([(1, 25), (11, 6), (15, 6), (12, 25)], fill=hexc("#5e4234"))
    d.polygon([(20, 6), (30, 25), (24, 25)], fill=hexc("#33231e"))
    for x0, x1 in ((6, 8), (17, 19), (22, 25)):
        d.line([(x0 + 4, 9), (x0, 24)], fill=hexc("#3a2822"))
    d.ellipse([10, 3, 21, 8], fill=hexc("#7a5038"))
    d.ellipse([12, 4, 19, 7], fill=hexc("#2a1410"))
    d.line([(13, 5), (18, 5)], fill=hexc("#c8401c"))
    # a lava trickle down the front
    d.line([(16, 8), (15, 12), (17, 16), (16, 20)], fill=hexc("#e0602a"))
    px(d, [(16, 9), (15, 12), (17, 15)], "#ffb050")
    d.rectangle([0, 24, 31, 25], fill=hexc("#2a1e1c"))
    return im


def lava_pool():
    im, d = canvas(32, 22)
    d.ellipse([0, 4, 31, 21], fill=hexc("#2a1e1c"))
    for x, y in ((2, 8), (8, 4), (18, 4), (26, 7), (28, 14), (4, 15)):
        d.ellipse([x - 3, y - 2, x + 3, y + 2], fill=hexc("#4a3a32"))
        d.point((x - 1, y - 1), fill=hexc("#6e625a"))
    d.ellipse([5, 8, 26, 18], fill=hexc("#7a2a18"))
    d.ellipse([6, 8, 25, 17], fill=hexc("#c8401c"))
    d.ellipse([9, 10, 22, 15], fill=hexc("#ff7a1e"))
    d.ellipse([12, 11, 18, 13], fill=hexc("#ffd25a"))
    d.line([(7, 9), (12, 8)], fill=hexc("#ffb050"))
    return im


def burnt_tree():
    im, d = canvas(26, 38)
    bark, lit = hexc("#2a201c"), hexc("#4a3a32")
    d.polygon([(10, 37), (11, 14), (14, 14), (16, 37)], fill=bark)
    d.line([(11, 36), (12, 15)], fill=lit)
    for path in (((12, 18), (6, 11), (3, 4)), ((6, 11), (2, 10)), ((13, 15), (17, 7), (16, 1)),
                 ((17, 7), (22, 4)), ((14, 22), (21, 16), (24, 15)), ((12, 26), (7, 22))):
        d.line(path, fill=bark, width=1)
    d.line([(12, 18), (6, 11)], fill=bark, width=2)
    d.line([(13, 15), (17, 7)], fill=bark, width=2)
    d.line([(10, 37), (6, 37)], fill=bark); d.line([(16, 37), (21, 37)], fill=bark)
    # cracks glowing with embers inside the trunk
    d.line([(13, 28), (12, 31), (13, 34)], fill=hexc("#c8321e"))
    px(d, [(12, 31)], "#ff7a1e")
    d.rectangle([4, 36, 22, 37], fill=hexc("#3a2a26"))
    return im


def obsidian_shard():
    im, d = canvas(28, 32)
    d.polygon([(2, 31), (6, 14), (11, 2), (15, 12), (19, 6), (23, 18), (26, 31)], fill=hexc("#1c1622"))
    d.polygon([(2, 31), (6, 14), (11, 2), (12, 31)], fill=hexc("#2e2438"))
    d.polygon([(15, 12), (19, 6), (18, 31), (14, 31)], fill=hexc("#2e2438"))
    d.line([(11, 3), (12, 20)], fill=hexc("#6a4a8a"))
    d.line([(19, 7), (18, 18)], fill=hexc("#5a3e78"))
    px(d, [(10, 6), (9, 9), (18, 9)], "#b48ad8")
    d.line([(21, 22), (23, 26), (22, 30)], fill=hexc("#ff7a1e"))
    d.rectangle([0, 30, 27, 31], fill=hexc("#2a1e1c"))
    return im


# ---------------------------------------------------------------- earth: crystal mine
def crystal_cluster():
    im, d = canvas(30, 32)
    def prism(base, tip, w, cols):
        (bx, by), (tx, ty) = base, tip
        dx, dy = tx - bx, ty - by
        L = math.hypot(dx, dy); nx, ny = -dy / L * w, dx / L * w
        sx, sy = bx + dx * 0.78, by + dy * 0.78
        d.polygon([(bx + nx, by + ny), (sx + nx, sy + ny), (tx, ty), (sx, sy), (bx, by)], fill=hexc(cols[0]))
        d.polygon([(bx - nx, by - ny), (sx - nx, sy - ny), (tx, ty), (sx, sy), (bx, by)], fill=hexc(cols[1]))
        d.line([(bx, by), (sx, sy), (tx, ty)], fill=hexc(cols[2]))
    V = ("#8a5ad0", "#5a3a9a", "#d8b8ff"); T = ("#3ab0b8", "#1e6a78", "#a0f0f0")
    prism((8, 30), (3, 12), 3, T)
    prism((22, 30), (27, 14), 3, V)
    prism((14, 30), (12, 1), 4, V)
    prism((18, 30), (20, 8), 3.5, T)
    d.polygon([(2, 31), (6, 27), (24, 26), (29, 31)], fill=hexc("#4a4058"))
    d.line([(6, 27), (24, 26)], fill=hexc("#6a5e78"))
    return im


def cracked_boulder():
    im, d = canvas(32, 26)
    d.polygon([(1, 25), (2, 14), (7, 5), (15, 2), (24, 4), (30, 12), (31, 25)], fill=hexc("#5a5262"))
    d.polygon([(1, 25), (2, 14), (7, 5), (15, 2), (14, 25)], fill=hexc("#6a6274"))
    d.polygon([(7, 5), (15, 2), (24, 4), (16, 8)], fill=hexc("#7e768a"))
    d.line([(16, 3), (17, 10), (14, 16), (16, 24)], fill=hexc("#2c2438"))
    d.line([(17, 10), (22, 14)], fill=hexc("#2c2438"))
    for x, y in ((5, 8), (8, 6), (11, 5), (24, 6), (27, 9)):
        d.rectangle([x, y, x + 1, y], fill=hexc("#4c7840"))
    px(d, [(9, 5), (26, 8)], "#6e9a5a")
    d.rectangle([0, 24, 31, 25], fill=hexc("#2c2438"))
    return im


def mine_cart():
    im, d = canvas(36, 28)
    # rail piece
    d.rectangle([0, 24, 35, 24], fill=hexc("#8a8a9a"))
    for x in (2, 11, 20, 29):
        d.rectangle([x, 25, x + 5, 27], fill=hexc("#5a3e28"))
    d.rectangle([0, 23, 35, 23], fill=hexc("#c8c8d8"))
    # ore heap
    d.polygon([(6, 9), (10, 3), (15, 5), (19, 1), (25, 4), (30, 9)], fill=hexc("#6a6274"))
    for x, y in ((11, 5), (17, 3), (23, 5), (14, 7)):
        d.rectangle([x, y, x + 2, y + 1], fill=hexc("#8a8296"))
    px(d, [(12, 4), (20, 3), (26, 6), (16, 7)], "#ffc860")
    # cart body
    d.polygon([(4, 8), (32, 8), (29, 20), (7, 20)], fill=hexc("#8c6440"))
    d.line([(4, 8), (32, 8)], fill=hexc("#b08458"))
    d.line([(6, 13), (30, 13)], fill=hexc("#5a3e28"))
    d.rectangle([4, 8, 5, 19], fill=hexc("#5a5a64")); d.rectangle([30, 8, 31, 19], fill=hexc("#5a5a64"))
    for cx in (11, 25):
        d.ellipse([cx - 3, 18, cx + 3, 24], fill=hexc("#3a3a42"))
        d.point((cx, 21), fill=hexc("#8a8a9a"))
    return im


def lantern_post():
    im, d = canvas(22, 46)
    d.rectangle([4, 4, 7, 44], fill=hexc("#8c6440"))
    d.line([(4, 4), (4, 44)], fill=hexc("#b08458"))
    d.rectangle([4, 4, 19, 6], fill=hexc("#8c6440"))
    d.line([(4, 4), (19, 4)], fill=hexc("#b08458"))
    d.line([(8, 7), (12, 11)], fill=hexc("#5a3e28"))
    d.line([(16, 7), (16, 11)], fill=hexc("#3a3a42"))
    # lantern: frame and glass (the flame flickers in game)
    d.rectangle([13, 12, 19, 21], fill=hexc("#3a3a42"))
    d.rectangle([14, 13, 18, 20], fill=hexc("#ffc860"))
    d.rectangle([15, 15, 17, 19], fill=hexc("#fff4b8"))
    d.line([(13, 11), (19, 11)], fill=hexc("#5a5a64"))
    d.rectangle([1, 42, 10, 45], fill=hexc("#5a5262"))
    return im


# ---------------------------------------------------------------- wind: sky island
def airship():
    im, d = canvas(40, 30)
    # balloon
    d.ellipse([3, 1, 37, 15], fill=hexc("#d6604f"))
    d.ellipse([5, 2, 30, 9], fill=hexc("#e8806a"))
    for x in (12, 20, 28):
        d.line([(x, 2), (x, 14)], fill=hexc("#a84a3c"))
    d.ellipse([3, 1, 37, 15], outline=hexc("#a84a3c"))
    d.polygon([(35, 5), (39, 2), (39, 13), (35, 10)], fill=hexc("#46967a"))
    # ropes and gondola
    d.line([(11, 14), (14, 21)], fill=hexc("#5a3a24")); d.line([(29, 14), (26, 21)], fill=hexc("#5a3a24"))
    d.polygon([(10, 21), (30, 21), (27, 27), (13, 27)], fill=hexc("#845834"))
    d.line([(10, 21), (30, 21)], fill=hexc("#c8b48c"))
    d.line([(12, 24), (28, 24)], fill=hexc("#5a3a24"))
    d.rectangle([4, 21, 7, 23], fill=hexc("#c8b48c"))
    d.line([(7, 22), (10, 22)], fill=hexc("#5a3a24"))
    return im


def mini_island():
    im, d = canvas(32, 34)
    # rock underside with hanging roots
    d.polygon([(2, 14), (30, 14), (24, 24), (16, 31), (9, 24)], fill=hexc("#a0825f"))
    d.polygon([(2, 14), (16, 14), (16, 31), (9, 24)], fill=hexc("#b89a74"))
    d.line([(6, 18), (12, 18)], fill=hexc("#7a5f44")); d.line([(18, 21), (24, 20)], fill=hexc("#7a5f44"))
    for x, l in ((7, 5), (13, 8), (22, 6), (26, 3)):
        d.line([(x, 20), (x + 1, 20 + l)], fill=hexc("#5a3a24"))
    # grass top
    d.ellipse([1, 9, 31, 18], fill=hexc("#6eaa5a"))
    d.ellipse([3, 10, 22, 15], fill=hexc("#8ac46e"))
    # round tree
    d.rectangle([15, 5, 16, 13], fill=hexc("#5a3a24"))
    d.ellipse([9, 0, 23, 10], fill=hexc("#4c7840"))
    d.ellipse([10, 1, 18, 6], fill=hexc("#6eaa5a"))
    return im


def windmill_post():
    im, d = canvas(28, 46)
    d.polygon([(11, 45), (12, 12), (16, 12), (17, 45)], fill=hexc("#845834"))
    d.line([(12, 44), (12, 13)], fill=hexc("#c8b48c"))
    for y in (22, 34):
        d.line([(12, y), (16, y)], fill=hexc("#5a3a24"))
    d.rectangle([10, 9, 18, 13], fill=hexc("#46967a"))
    d.line([(10, 9), (18, 9)], fill=hexc("#6ec4a0"))
    d.rectangle([7, 43, 21, 45], fill=hexc("#8a8478"))
    return im


def pennant_pole():
    im, d = canvas(20, 52)
    d.rectangle([3, 3, 4, 50], fill=hexc("#845834"))
    d.line([(3, 3), (3, 50)], fill=hexc("#c8b48c"))
    d.ellipse([2, 0, 5, 3], fill=hexc("#ffc860"))
    d.rectangle([0, 49, 8, 51], fill=hexc("#8a8478"))
    return im


# ---------------------------------------------------------------- thunder: temple ruins
def column_drum():
    im, d = canvas(36, 22)
    d.rectangle([5, 3, 31, 19], fill=hexc("#a8a294"))
    for y in (5, 9, 13, 17):
        d.line([(6, y), (30, y)], fill=hexc("#8a8478"))
    d.line([(6, 4), (30, 4)], fill=hexc("#d8d2c4"))
    d.ellipse([27, 2, 35, 20], fill=hexc("#c4beb0"))
    d.ellipse([29, 5, 33, 17], fill=hexc("#a8a294"))
    d.ellipse([1, 2, 9, 20], fill=hexc("#8a8478"))
    d.line([(14, 3), (16, 9), (13, 13)], fill=hexc("#4a4858"))
    d.rectangle([2, 19, 34, 21], fill=hexc("#34325a"))
    return im


def tower_stump():
    im, d = canvas(32, 36)
    d.polygon([(3, 35), (3, 12), (7, 6), (10, 10), (14, 3), (18, 9), (22, 5), (26, 12), (29, 9), (29, 35)], fill=hexc("#a8a294"))
    d.polygon([(3, 35), (3, 12), (7, 6), (10, 10), (11, 35)], fill=hexc("#c4beb0"))
    for y in (17, 24, 31):
        d.line([(3, y), (29, y)], fill=hexc("#8a8478"))
    for x, y in ((14, 17), (21, 24), (8, 24), (17, 31)):
        d.line([(x, y - 6), (x, y)], fill=hexc("#8a8478"))
    # bolt emblem carved in the front
    d.polygon([(17, 12), (13, 19), (16, 19), (14, 25), (20, 16), (17, 16), (19, 12)], fill=hexc("#e6b43c"))
    d.line([(17, 12), (19, 12)], fill=hexc("#ffe650"))
    # rubble at its foot
    for x, y, w in ((0, 32, 4), (26, 31, 5), (12, 33, 3)):
        d.rectangle([x, y, x + w, 35], fill=hexc("#6c6a7c"))
        d.line([(x, y), (x + w, y)], fill=hexc("#8a8478"))
    return im


def bolt_stone():
    im, d = canvas(28, 28)
    d.polygon([(2, 7), (8, 2), (25, 2), (25, 22), (19, 27), (2, 27)], fill=hexc("#6c6a7c"))
    d.polygon([(2, 7), (8, 2), (25, 2), (19, 7)], fill=hexc("#8a8898"))
    d.polygon([(19, 7), (25, 2), (25, 22), (19, 27)], fill=hexc("#4a4858"))
    d.rectangle([2, 7, 19, 27], fill=hexc("#6c6a7c"))
    d.rectangle([4, 9, 17, 25], outline=hexc("#4a4858"))
    d.polygon([(12, 10), (6, 18), (10, 18), (7, 24), (15, 15), (11, 15), (14, 10)], fill=hexc("#e6b43c"))
    d.line([(12, 10), (14, 10)], fill=hexc("#ffe650"))
    d.line([(20, 12), (22, 16)], fill=hexc("#34325a"))
    return im


def iron_rod():
    im, d = canvas(16, 52)
    d.rectangle([7, 3, 8, 44], fill=hexc("#5a5a6a"))
    d.line([(7, 3), (7, 44)], fill=hexc("#9a9aae"))
    d.polygon([(6, 4), (7, 0), (8, 0), (9, 4)], fill=hexc("#ffe650"))
    for y in (12, 22):
        d.line([(4, y), (11, y)], fill=hexc("#5a5a6a"))
        d.point((4, y - 1), fill=hexc("#9a9aae")); d.point((11, y - 1), fill=hexc("#9a9aae"))
    d.polygon([(2, 51), (3, 44), (12, 44), (13, 51)], fill=hexc("#6c6a7c"))
    d.line([(3, 44), (12, 44)], fill=hexc("#8a8898"))
    d.line([(8, 46), (9, 49)], fill=hexc("#4a4858"))
    return im


# ---------------------------------------------------------------- water: storm-tossed ship
def lashed_barrel():
    im, d = canvas(24, 28)
    d.rectangle([3, 4, 20, 24], fill=hexc("#8c6a48"))
    d.ellipse([3, 1, 20, 7], fill=hexc("#a8845c"))
    d.ellipse([5, 2, 18, 6], fill=hexc("#6a4e34"))
    d.ellipse([3, 21, 20, 27], fill=hexc("#8c6a48"))
    for x in (7, 12, 16):
        d.line([(x, 6), (x, 25)], fill=hexc("#6a4e34"))
    d.line([(4, 6), (4, 24)], fill=hexc("#b08c64"))
    for y in (8, 20):
        d.line([(3, y), (20, y)], fill=hexc("#4a4a52"))
    # rope lashing across
    d.line([(1, 11), (22, 17)], fill=hexc("#c8a878"), width=2)
    d.line([(1, 17), (22, 11)], fill=hexc("#c8a878"), width=2)
    px(d, [(5, 12), (9, 13), (13, 14), (17, 15)], "#8a7050")
    return im


def coiled_rope():
    im, d = canvas(28, 24)
    for k, (r, c) in enumerate(((12, "#a8885c"), (9, "#c8a878"), (6, "#a8885c"), (3, "#c8a878"))):
        d.ellipse([14 - r, 13 - r * 0.75, 14 + r, 13 + r * 0.75], fill=hexc(c))
        d.ellipse([14 - r, 13 - r * 0.75, 14 + r, 13 + r * 0.75], outline=hexc("#6a5034"))
    d.ellipse([12, 11, 16, 15], fill=hexc("#5a4230"))
    for a in range(0, 360, 30):
        x = 14 + math.cos(math.radians(a)) * 10.5; y = 13 + math.sin(math.radians(a)) * 7.8
        d.point((round(x), round(y)), fill=hexc("#e0c898"))
    d.line([(25, 14), (27, 20), (24, 23)], fill=hexc("#c8a878"), width=2)
    return im


def kraken_tentacle():
    im, d = canvas(26, 42)
    # a curling arm drawn as a chain of shrinking discs
    pts = []
    for i in range(30):
        t = i / 29
        x = 8 + math.sin(t * 2.6) * 7 + t * 6
        y = 38 - t * 30
        pts.append((x, y, 5.5 - t * 3.8))
    curl = [(16 + math.cos(a) * r, 8 + math.sin(a) * r, 1.6) for a, r in ((math.radians(-90 + k * 30), 5 - k * 0.4) for k in range(10))]
    for x, y, r in pts + curl:
        d.ellipse([x - r, y - r, x + r, y + r], fill=hexc("#7a4e8a"))
    for x, y, r in pts[::1]:
        d.ellipse([x - r * 0.9, y - r * 0.4, x - r * 0.1, y + r * 0.4], fill=hexc("#9a6aaa"))
    for x, y, r in pts[2:26:3]:
        d.ellipse([x + r * 0.1, y - 1, x + r * 0.9, y + 1], fill=hexc("#e8b8d0"))
    # foam at its foot
    d.ellipse([1, 35, 24, 41], fill=hexc("#e8f2f6"))
    d.ellipse([4, 36, 20, 39], fill=hexc("#ffffff"))
    return im


def ship_lantern():
    im, d = canvas(18, 42)
    d.rectangle([7, 12, 10, 40], fill=hexc("#8c6a48"))
    d.line([(7, 12), (7, 40)], fill=hexc("#b08c64"))
    d.rectangle([4, 38, 13, 41], fill=hexc("#5a4230"))
    # brass lantern (the light glows in game)
    d.rectangle([4, 3, 13, 12], fill=hexc("#a8843c"))
    d.rectangle([5, 4, 12, 11], fill=hexc("#ffd878"))
    d.rectangle([7, 5, 10, 10], fill=hexc("#fff4c8"))
    d.line([(8, 4), (8, 11)], fill=hexc("#a8843c"))
    d.polygon([(4, 3), (8, 0), (9, 0), (13, 3)], fill=hexc("#c8a050"))
    return im


# ---------------------------------------------------------------- ship supplies
# (Chronicle 2026-12-24) Cargo and stores lashed on the airship and ship
# decks: crates, barrels, sacks, ballast, gas tanks, shot, casks.
WOOD, WOOD_L, WOOD_D = "#9a6e42", "#b88a5a", "#5a3a24"
IRON, IRON_L = "#4a4a52", "#8a8a96"
BRASS, BRASS_L = "#c8963c", "#ffc860"


def _crate(d, x0, y0, w, h, top=5, mark=None):
    """A plank crate seen from the front and a little from above."""
    d.rectangle([x0, y0 + top, x0 + w - 1, y0 + h - 1], fill=hexc(WOOD))
    d.polygon([(x0, y0 + top), (x0 + 3, y0), (x0 + w + 2, y0), (x0 + w - 1, y0 + top)], fill=hexc(WOOD_L))
    d.polygon([(x0 + w - 1, y0 + top), (x0 + w + 2, y0), (x0 + w + 2, y0 + h - 4), (x0 + w - 1, y0 + h - 1)], fill=hexc(WOOD_D))
    for k in range(1, 3):
        y = y0 + top + (h - top) * k // 3
        d.line([(x0 + 1, y), (x0 + w - 2, y)], fill=hexc(WOOD_D))
    d.line([(x0 + 1, y0 + top + 1), (x0 + w - 2, y0 + h - 2)], fill=hexc(WOOD_D))
    for cx, cy in ((x0, y0 + top), (x0 + w - 2, y0 + top), (x0, y0 + h - 2), (x0 + w - 2, y0 + h - 2)):
        d.rectangle([cx, cy, cx + 1, cy + 1], fill=hexc(IRON))
    if mark:
        d.rectangle([x0 + w // 2 - 3, y0 + top + 3, x0 + w // 2 + 2, y0 + top + 6], fill=hexc(mark))


def cargo_crate():
    im, d = canvas(28, 26)
    _crate(d, 1, 1, 23, 24, 6, "#d6604f")
    return im


def crate_stack():
    im, d = canvas(32, 38)
    _crate(d, 1, 14, 26, 23, 6)
    _crate(d, 6, 1, 18, 17, 5, "#46967a")
    # a rope round the stack
    d.line([(14, 6), (14, 36)], fill=hexc("#c8a878"))
    d.line([(15, 6), (15, 36)], fill=hexc("#8a7050"))
    return im


def barrel_pair():
    im, d = canvas(30, 26)
    for x0 in (1, 14):
        d.rectangle([x0, 5, x0 + 12, 23], fill=hexc("#8c6a48"))
        d.ellipse([x0, 1, x0 + 12, 8], fill=hexc("#b08c64"))
        d.ellipse([x0 + 2, 2, x0 + 10, 7], fill=hexc("#6a4e34"))
        d.ellipse([x0, 20, x0 + 12, 25], fill=hexc("#8c6a48"))
        for y in (8, 19):
            d.line([(x0, y), (x0 + 12, y)], fill=hexc(IRON))
        d.line([(x0 + 2, 6), (x0 + 2, 23)], fill=hexc("#b08c64"))
        d.line([(x0 + 8, 8), (x0 + 8, 23)], fill=hexc("#6a4e34"))
    d.rectangle([4, 12, 8, 15], fill=hexc("#f2ebda"))
    d.point((6, 13), fill=hexc("#d6604f"))
    return im


def grain_sacks():
    im, d = canvas(32, 24)
    for x0, y0, c in ((1, 9, "#c8b48c"), (15, 9, "#b8a47c"), (8, 1, "#d8c8a4")):
        d.ellipse([x0, y0 + 2, x0 + 15, y0 + 14], fill=hexc(c))
        d.polygon([(x0 + 5, y0 + 3), (x0 + 7, y0), (x0 + 9, y0), (x0 + 11, y0 + 3)], fill=hexc(c))
        d.line([(x0 + 5, y0 + 3), (x0 + 11, y0 + 3)], fill=hexc("#8a7050"))
        d.line([(x0 + 3, y0 + 9), (x0 + 6, y0 + 11)], fill=hexc("#a8946c"))
    d.rectangle([12, 15, 16, 17], fill=hexc("#5a3a24"))
    px(d, [(5, 20), (24, 21), (16, 22)], "#ffc860")
    return im


def cannonballs():
    im, d = canvas(30, 22)
    d.rectangle([1, 14, 28, 20], fill=hexc(WOOD))
    d.line([(1, 14), (28, 14)], fill=hexc(WOOD_L))
    d.line([(2, 17), (27, 17)], fill=hexc(WOOD_D))
    for cx, cy in ((7, 11), (14, 11), (21, 11), (10, 6), (17, 6), (13, 1)):
        d.ellipse([cx - 3, cy - 3 + 2, cx + 3, cy + 3 + 2], fill=hexc("#2e2e36"))
        d.point((cx - 1, cy + 1), fill=hexc("#6a6a76"))
    return im


def sandbags():
    im, d = canvas(30, 24)
    for x0, y0 in ((1, 13), (11, 13), (20, 13), (6, 6), (15, 6), (10, 0)):
        d.rounded_rectangle([x0, y0, x0 + 9, y0 + 8], 3, fill=hexc("#b8a47c"))
        d.line([(x0 + 1, y0 + 1), (x0 + 8, y0 + 1)], fill=hexc("#d8c8a4"))
        d.line([(x0 + 4, y0 + 2), (x0 + 4, y0 + 7)], fill=hexc("#8a7050"))
    d.rectangle([0, 21, 29, 23], fill=hexc(WOOD_D))
    return im


def gas_tanks():
    im, d = canvas(28, 32)
    d.rectangle([1, 26, 26, 31], fill=hexc(WOOD))
    d.line([(1, 26), (26, 26)], fill=hexc(WOOD_L))
    for x0 in (3, 10, 17):
        d.rounded_rectangle([x0, 4, x0 + 6, 27], 3, fill=hexc(BRASS))
        d.line([(x0 + 1, 6), (x0 + 1, 25)], fill=hexc(BRASS_L))
        d.rectangle([x0 + 2, 1, x0 + 4, 4], fill=hexc(IRON))
        d.point((x0 + 3, 1), fill=hexc(IRON_L))
    d.line([(2, 12), (25, 12)], fill=hexc("#5a3a24"), width=2)
    d.line([(2, 21), (25, 21)], fill=hexc("#5a3a24"), width=2)
    d.rectangle([24, 14, 26, 18], fill=hexc("#d6604f"))
    return im


def net_bundle():
    """Bundled cargo under a rope net, tied at the top."""
    im, d = canvas(32, 26)
    d.rounded_rectangle([1, 4, 30, 25], 7, fill=hexc("#c8b48c"))
    d.rounded_rectangle([3, 6, 14, 24], 3, fill=hexc(WOOD))
    d.ellipse([15, 6, 29, 22], fill=hexc("#b8a47c"))
    d.line([(4, 7), (13, 7)], fill=hexc(WOOD_L))
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([1, 4, 30, 25], 7, fill=255)
    net = Image.new("RGBA", im.size, (0, 0, 0, 0))
    nd = ImageDraw.Draw(net)
    for k in range(-20, 40, 6):
        nd.line([(k, 4), (k + 21, 25)], fill=hexc("#5a3a24"))
        nd.line([(k + 21, 4), (k, 25)], fill=hexc("#5a3a24"))
    im.paste(net, (0, 0), Image.composite(net, Image.new("RGBA", im.size), mask).split()[3])
    d.polygon([(13, 5), (16, 0), (19, 5)], fill=hexc("#c8a878"))
    d.line([(14, 4), (18, 4)], fill=hexc("#8a7050"))
    return im


def cask_rack():
    im, d = canvas(30, 26)
    d.polygon([(2, 25), (6, 14), (8, 14), (6, 25)], fill=hexc(WOOD_D))
    d.polygon([(28, 25), (24, 14), (22, 14), (24, 25)], fill=hexc(WOOD_D))
    d.rectangle([3, 22, 27, 24], fill=hexc(WOOD))
    d.ellipse([3, 3, 27, 19], fill=hexc("#8c6a48"))
    d.ellipse([5, 4, 25, 11], fill=hexc("#b08c64"))
    for x in (8, 22):
        d.line([(x, 4), (x, 18)], fill=hexc(IRON))
    d.ellipse([1, 6, 7, 16], fill=hexc("#6a4e34"))
    d.rectangle([0, 10, 2, 12], fill=hexc(BRASS))
    return im


def sea_chest():
    im, d = canvas(28, 22)
    d.rectangle([1, 8, 26, 21], fill=hexc("#6a3e2a"))
    d.pieslice([1, 1, 26, 15], 180, 360, fill=hexc("#8a5434"))
    d.line([(3, 3), (24, 3)], fill=hexc("#a86e48"))
    for x in (5, 21):
        d.line([(x, 2), (x, 21)], fill=hexc(BRASS))
    d.line([(1, 8), (26, 8)], fill=hexc(BRASS))
    d.rectangle([12, 9, 15, 13], fill=hexc(BRASS_L))
    d.point((13, 11), fill=hexc("#281a16"))
    return im


PROPS = {
    "obsidian": obsidian, "skull": skull, "vent": vent, "stump": stump,
    "clam": clam, "starfish": starfish, "anchor": anchor, "chest": chest, "anemone": anemone_base,
    "barrel": barrel, "crate": crate, "flagpole": flagpole, "planter": planter,
    "mushroom": mushroom, "stalagmite": stalagmite, "ore_rock": ore_rock, "crystal_small": crystal_small,
    "rune_stone": rune_stone, "rubble": rubble, "statue_head": statue_head, "lightning_rod": lightning_rod,
    # stage redesign 2026-12-24
    "volcano_small": volcano_small, "lava_pool": lava_pool, "burnt_tree": burnt_tree, "obsidian_shard": obsidian_shard,
    "crystal_cluster": crystal_cluster, "cracked_boulder": cracked_boulder, "mine_cart": mine_cart, "lantern_post": lantern_post,
    "airship": airship, "mini_island": mini_island, "windmill_post": windmill_post, "pennant_pole": pennant_pole,
    "column_drum": column_drum, "tower_stump": tower_stump, "bolt_stone": bolt_stone, "iron_rod": iron_rod,
    "lashed_barrel": lashed_barrel, "coiled_rope": coiled_rope, "kraken_tentacle": kraken_tentacle, "ship_lantern": ship_lantern,
    # ship supplies 2026-12-24
    "cargo_crate": cargo_crate, "crate_stack": crate_stack, "barrel_pair": barrel_pair, "grain_sacks": grain_sacks,
    "cannonballs": cannonballs, "sandbags": sandbags, "gas_tanks": gas_tanks, "net_bundle": net_bundle,
    "cask_rack": cask_rack, "sea_chest": sea_chest,
}
for name, fn in PROPS.items():
    save(name, fn())
print("ok", len(PROPS))
