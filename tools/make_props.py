"""Battlefield props (Chronicle 2026-12-23): small hand-drawn pixel props
placed around each act's field by scripts/battle/field_fx.gd. Drawn at 1x
(the game shows them at 2x, like the grounds) with a dark 1px outline.
Parts that move (flag cloth, vent glow, anemone tentacles, mushroom glow,
rune glow, rod sparks) are drawn in game, not here.
python tools/make_props.py -> Sprites/UI/fields/props/"""
import os, math
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), "..", "Sprites", "UI", "fields", "props")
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


PROPS = {
    "obsidian": obsidian, "skull": skull, "vent": vent, "stump": stump,
    "clam": clam, "starfish": starfish, "anchor": anchor, "chest": chest, "anemone": anemone_base,
    "barrel": barrel, "crate": crate, "flagpole": flagpole, "planter": planter,
    "mushroom": mushroom, "stalagmite": stalagmite, "ore_rock": ore_rock, "crystal_small": crystal_small,
    "rune_stone": rune_stone, "rubble": rubble, "statue_head": statue_head, "lightning_rod": lightning_rod,
}
for name, fn in PROPS.items():
    save(name, fn())
print("ok", len(PROPS))
