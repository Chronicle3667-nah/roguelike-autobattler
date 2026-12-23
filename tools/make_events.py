"""Event pictures for the journal event page (Chronicle 2026-12-23): one
hand-drawn 64x64 ink-and-colour vignette per event, shown at 4x.
python tools/make_events.py -> Sprites/UI/map/events/"""
import os, math, random
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), "..", "Sprites", "UI", "map", "events")
os.makedirs(OUT, exist_ok=True)
INK = (59, 40, 28, 255)
S = 64


def c(h, a=255):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (a,)


def canvas():
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def outline(im):
    src = im.copy(); px, sp = im.load(), src.load()
    for y in range(S):
        for x in range(S):
            if sp[x, y][3] > 100:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < S and 0 <= ny < S and sp[nx, ny][3] > 100 and sp[nx, ny][:3] != INK[:3]:
                    px[x, y] = INK
                    break
    return im


def ground(d, cx=32, y=56, rx=26, col="#a88a5c"):
    d.ellipse([cx - rx, y - 5, cx + rx, y + 5], fill=c(col))
    d.line([(cx - rx + 5, y - 3), (cx + rx - 8, y - 3)], fill=c("#c4a878"))
    for x in range(cx - rx + 4, cx + rx - 3, 6):
        d.point((x, y + 1), fill=c("#86683e"))


def rays(d, cx, cy, r0, r1, col, n=10, start=0.0):
    for i in range(n):
        a = start + TAU * i / n
        d.line([(cx + math.cos(a) * r0, cy + math.sin(a) * r0), (cx + math.cos(a) * r1, cy + math.sin(a) * r1)], fill=col)


TAU = math.tau


def save(im, name, glow=None):
    outline(im)
    if glow:
        # Soft glow behind, added after the outline so it stays outline-free.
        g = Image.new("RGBA", (S, S), (0, 0, 0, 0)); gd = ImageDraw.Draw(g)
        cx, cy, r, col = glow
        for i in range(4):
            rr = r - i * r // 5
            gd.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], fill=col[:3] + (40 + i * 18,))
        g.alpha_composite(im)
        im = g
    im.resize((S * 4, S * 4), Image.NEAREST).save(os.path.join(OUT, name + ".png"))


def coin(d, x, y):
    d.ellipse([x - 2, y - 1, x + 2, y + 1], fill=c("#f2c14e"))
    d.point((x - 1, y - 1), fill=c("#fff0a0"))


def treasure():
    im, d = canvas(); ground(d)
    for x, y in ((14, 53), (18, 55), (46, 54), (50, 52), (44, 56)):
        coin(d, x, y)
    d.rectangle([18, 36, 46, 54], fill=c("#8a5428"))
    d.rectangle([18, 36, 46, 38], fill=c("#a8683a"))
    for x in (18, 31, 32, 45, 46):
        d.line([(x, 36), (x, 54)], fill=c("#d8a440"))
    d.line([(18, 45), (46, 45)], fill=c("#d8a440"))
    d.rectangle([29, 40, 34, 46], fill=c("#f2c14e")); d.point((31, 44), fill=INK)
    # Lid flung open, gold heaped up.
    d.polygon([(18, 36), (20, 20), (44, 20), (46, 36)], fill=c("#6a3c1c"))
    d.line([(20, 21), (44, 21)], fill=c("#d8a440"))
    d.ellipse([20, 29, 44, 40], fill=c("#f2c14e"))
    for x, y in ((24, 32), (29, 30), (35, 31), (40, 33), (27, 35), (37, 35)):
        d.point((x, y), fill=c("#fff0a0"))
    d.polygon([(30, 24), (34, 24), (35, 30), (29, 30)], fill=c("#e05050"))  # a gem
    for x, y in ((12, 22), (52, 18), (50, 30), (16, 12), (40, 10)):
        d.line([(x - 2, y), (x + 2, y)], fill=c("#fff0a0")); d.line([(x, y - 2), (x, y + 2)], fill=c("#fff0a0"))
    save(im, "treasure", (32, 32, 28, c("#ffd060")))


def evolution():
    im, d = canvas(); ground(d, rx=20)
    rays(d, 32, 30, 16, 27, c("#fff0a0"), 12)
    d.ellipse([20, 18, 44, 52], fill=c("#e8e0d0"))
    d.ellipse([22, 20, 34, 34], fill=c("#fffaf0"))
    for x, y in ((26, 40), (38, 30), (30, 46)):
        d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=c("#7ec0e8"))
    # Crack with light.
    d.line([(32, 18), (30, 24), (34, 28), (29, 34)], fill=c("#fff0a0"), width=2)
    d.line([(32, 18), (30, 24), (34, 28), (29, 34)], fill=c("#f2c14e"))
    # Little rising star.
    st = [(32 + math.cos(-math.pi / 2 + i * math.pi / 5) * (5 if i % 2 == 0 else 2), 9 + math.sin(-math.pi / 2 + i * math.pi / 5) * (5 if i % 2 == 0 else 2)) for i in range(10)]
    d.polygon(st, fill=c("#f2c14e"))
    save(im, "evolution", (32, 32, 30, c("#ffe080")))


def recruit():
    im, d = canvas(); ground(d, col="#7a9a5c")
    for bx, by, r in ((18, 40, 12), (34, 34, 14), (48, 42, 11)):
        d.ellipse([bx - r, by - r, bx + r, by + r], fill=c("#3e7a44"))
    for bx, by, r in ((18, 38, 7), (34, 31, 8), (48, 40, 6)):
        d.ellipse([bx - r, by - r, bx + r, by + r], fill=c("#5aa05a"))
    d.rectangle([12, 44, 54, 54], fill=c("#3e7a44"))
    # Curious eyes peeking out.
    for ex, ey in ((28, 38), (36, 38)):
        d.ellipse([ex - 3, ey - 3, ex + 3, ey + 3], fill=c("#fffaf0"))
        d.rectangle([ex - 1, ey - 1, ex + 1, ey + 1], fill=INK)
    d.polygon([(26, 30), (28, 24), (31, 31)], fill=c("#d89048"))
    d.polygon([(38, 30), (36, 24), (33, 31)], fill=c("#d89048"))
    # Paw prints leading in.
    for px_, py_ in ((10, 58), (16, 60), (22, 58)):
        d.point((px_, py_), fill=INK); d.point((px_ + 1, py_), fill=INK)
    d.line([(44, 16), (46, 12)], fill=c("#e05050")); d.point((45, 18), fill=c("#e05050"))  # "!"
    save(im, "recruit")


def ambush():
    im, d = canvas()
    d.rectangle([4, 10, 60, 58], fill=c("#1e2430"))
    for tx in (8, 22, 42, 56):
        d.polygon([(tx - 8, 50), (tx, 8), (tx + 8, 50)], fill=c("#28403a"))
        d.line([(tx, 50), (tx, 58)], fill=c("#3a2818"), width=2)
    d.rectangle([4, 50, 60, 58], fill=c("#22302a"))
    for ex, ey in ((16, 34), (21, 34), (40, 42), (45, 42), (30, 24), (34, 24)):
        d.rectangle([ex - 1, ey, ex + 1, ey + 1], fill=c("#ff4030"))
    # Crossed blades in front.
    d.line([(14, 58), (40, 30)], fill=c("#c4cad6"), width=2)
    d.line([(50, 58), (24, 30)], fill=c("#c4cad6"), width=2)
    d.line([(16, 52), (22, 58)], fill=c("#8a5a30"), width=2); d.line([(48, 52), (42, 58)], fill=c("#8a5a30"), width=2)
    save(im, "ambush")


def special_shop():
    im, d = canvas(); ground(d)
    d.rectangle([12, 30, 48, 50], fill=c("#8a5a30"))
    d.line([(12, 30), (48, 30)], fill=c("#b07840"))
    d.polygon([(8, 30), (16, 12), (44, 12), (52, 30)], fill=c("#6a3ab0"))
    for x in range(10, 52, 8):
        d.polygon([(x, 30), (x + 4, 30), (x + 2, 34)], fill=c("#f2c14e"))
    d.line([(16, 13), (44, 13)], fill=c("#9a6ad0"))
    for wx in (18, 42):
        d.ellipse([wx - 6, 46, wx + 6, 58], fill=c("#5a3418")); d.ellipse([wx - 2, 50, wx + 2, 54], fill=c("#b07840"))
    # Wares: potions and a gem.
    for x, col in ((20, "#e05050"), (27, "#50a0e0"), (34, "#60c060")):
        d.rectangle([x, 36, x + 3, 41], fill=c(col)); d.rectangle([x + 1, 34, x + 2, 35], fill=c("#e8e0d0"))
    d.polygon([(41, 41), (44, 36), (47, 41), (44, 44)], fill=c("#c070e0"))
    # Lantern.
    d.line([(52, 30), (56, 22)], fill=c("#5a3418"))
    d.rectangle([54, 22, 58, 28], fill=c("#ffd060"))
    save(im, "special_shop", (56, 25, 8, c("#ffd060")))


def forge():
    im, d = canvas(); ground(d, col="#7a6a5a")
    d.polygon([(18, 34), (46, 34), (42, 40), (22, 40)], fill=c("#5a5a66"))
    d.polygon([(10, 34), (18, 34), (18, 38)], fill=c("#5a5a66"))
    d.line([(18, 35), (44, 35)], fill=c("#9a9aaa"))
    d.rectangle([26, 40, 38, 48], fill=c("#4a4a56"))
    d.polygon([(22, 48), (42, 48), (44, 54), (20, 54)], fill=c("#4a4a56"))
    # Glowing blade on the anvil.
    d.line([(22, 32), (40, 32)], fill=c("#ff9040"), width=2); d.line([(24, 31), (38, 31)], fill=c("#ffe080"))
    # Hammer raised.
    d.line([(46, 30), (54, 14)], fill=c("#8a5a30"), width=2)
    d.rectangle([48, 8, 60, 14], fill=c("#6a6a78")); d.line([(48, 9), (60, 9)], fill=c("#a0a0b0"))
    for x, y in ((30, 24), (36, 20), (26, 18), (40, 26), (33, 14)):
        d.point((x, y), fill=c("#ffd060")); d.point((x + 1, y), fill=c("#ff9040"))
    save(im, "forge", (31, 30, 14, c("#ff9040")))


def trade_off_altar():
    im, d = canvas(); ground(d, col="#8a8478")
    d.rectangle([16, 40, 48, 54], fill=c("#8a8494"))
    d.rectangle([12, 36, 52, 40], fill=c("#a8a2b2"))
    d.line([(18, 44), (46, 44)], fill=c("#6a6474"))
    # Balance scale on the altar.
    d.line([(32, 36), (32, 12)], fill=c("#c09a40"), width=2)
    d.line([(16, 14), (48, 18)], fill=c("#c09a40"), width=2)
    for px_, py_, col in ((16, 14, "#e05050"), (48, 18, "#60a0e0")):
        d.line([(px_ - 5, py_ + 10), (px_, py_), (px_ + 5, py_ + 10)], fill=c("#8a6a30"))
        d.chord([px_ - 7, py_ + 6, px_ + 7, py_ + 16], 0, 180, fill=c("#c09a40"))
        d.ellipse([px_ - 3, py_ + 5, px_ + 3, py_ + 10], fill=c(col))
    d.ellipse([29, 8, 35, 14], fill=c("#f2c14e"))
    save(im, "trade_off_altar", (32, 22, 18, c("#c070e0")))


def salvage_camp():
    im, d = canvas(); ground(d)
    # Torn tent.
    d.polygon([(6, 52), (20, 24), (34, 52)], fill=c("#9a8a6a"))
    d.polygon([(20, 24), (34, 52), (24, 52)], fill=c("#7a6a4e"))
    d.polygon([(14, 40), (18, 36), (20, 42)], fill=c("#1e1610"))
    # Crates and a broken wheel.
    d.rectangle([36, 40, 48, 52], fill=c("#a8743a")); d.line([(36, 40), (48, 52)], fill=c("#7a4e22")); d.line([(36, 46), (48, 46)], fill=c("#7a4e22"))
    d.rectangle([44, 32, 54, 40], fill=c("#b8844a")); d.line([(44, 36), (54, 36)], fill=c("#7a4e22"))
    d.arc([46, 42, 62, 58], 180, 360, fill=c("#5a3418"), width=2)
    for a in (200, 250, 300, 340):
        r = math.radians(a)
        d.line([(54, 50), (54 + math.cos(r) * 7, 50 + math.sin(r) * 7)], fill=c("#5a3418"))
    # A gear piece glinting in the rubble.
    d.polygon([(26, 56), (30, 52), (34, 56), (30, 58)], fill=c("#c4cad6")); d.point((30, 54), fill=c("#ffffff"))
    save(im, "salvage_camp")


def blessing():
    im, d = canvas(); ground(d, col="#a8a090")
    # Light shaft from above.
    d.polygon([(22, 0), (42, 0), (46, 50), (18, 50)], fill=c("#fff4c0", 110))
    d.rectangle([26, 26, 38, 52], fill=c("#d8d0c0"))
    d.rectangle([22, 22, 42, 26], fill=c("#e8e0d0")); d.rectangle([22, 50, 42, 54], fill=c("#e8e0d0"))
    d.line([(29, 28), (29, 50)], fill=c("#b8b0a0")); d.line([(35, 28), (35, 50)], fill=c("#b8b0a0"))
    # Halo and a floating orb.
    d.ellipse([22, 6, 42, 14], outline=c("#f2c14e"))
    d.ellipse([28, 12, 36, 20], fill=c("#fff0a0"))
    for x, y in ((14, 18), (50, 22), (18, 36), (46, 40)):
        d.point((x, y), fill=c("#fff0a0")); d.point((x, y - 1), fill=c("#ffffff"))
    save(im, "blessing", (32, 16, 16, c("#fff0a0")))


def wandering_tamer():
    im, d = canvas(); ground(d)
    # Cloaked figure with a staff.
    d.polygon([(22, 54), (26, 26), (38, 26), (42, 54)], fill=c("#3a5a7a"))
    d.polygon([(26, 26), (32, 14), (38, 26)], fill=c("#2e4a66"))
    d.ellipse([28, 20, 36, 28], fill=c("#1e1a22"))
    d.point((30, 24), fill=c("#f2c14e")); d.point((34, 24), fill=c("#f2c14e"))
    d.line([(32, 32), (32, 50)], fill=c("#4a6a8a"))
    d.line([(44, 56), (46, 12)], fill=c("#8a5a30"), width=2)
    d.ellipse([42, 6, 50, 14], fill=c("#60c0a0"))
    # Little companion at the feet.
    d.ellipse([10, 46, 20, 56], fill=c("#e8a050")); d.polygon([(10, 48), (11, 42), (14, 46)], fill=c("#e8a050")); d.polygon([(20, 48), (19, 42), (16, 46)], fill=c("#e8a050"))
    d.point((13, 50), fill=INK); d.point((17, 50), fill=INK)
    save(im, "wandering_tamer", (46, 10, 8, c("#60e0c0")))


def unstable_lab():
    im, d = canvas(); ground(d, col="#7a6a8a")
    d.rectangle([6, 46, 58, 50], fill=c("#8a5a30")); d.line([(10, 50), (10, 58)], fill=c("#5a3418"), width=2); d.line([(54, 50), (54, 58)], fill=c("#5a3418"), width=2)
    # Flasks.
    d.ellipse([10, 30, 26, 46], fill=c("#c070e0")); d.rectangle([16, 22, 20, 32], fill=c("#d8d0e8"))
    d.polygon([(30, 46), (34, 28), (38, 28), (42, 46)], fill=c("#60d080")); d.rectangle([33, 22, 39, 28], fill=c("#d8d0e8"))
    d.rectangle([46, 30, 52, 46], fill=c("#e06060")); d.rectangle([47, 26, 51, 30], fill=c("#d8d0e8"))
    for x, y in ((14, 36), (20, 40), (35, 38), (38, 42), (49, 36)):
        d.point((x, y), fill=c("#ffffff"))
    # Fumes and bubbles.
    for (x, y, r) in ((18, 16, 4), (22, 10, 3), (15, 6, 2), (36, 14, 3), (40, 8, 2)):
        d.ellipse([x - r, y - r, x + r, y + r], fill=c("#b080d0", 200))
    d.line([(50, 24), (52, 18), (48, 14), (51, 8)], fill=c("#ffd060"))
    save(im, "unstable_lab", (34, 34, 26, c("#c070e0")))


def mythic_trial():
    im, d = canvas(); ground(d, col="#a8909a")
    rays(d, 32, 14, 9, 18, c("#ffb0e0"), 12)
    d.polygon([(22, 54), (26, 22), (32, 16), (38, 22), (42, 54)], fill=c("#8a8494"))
    d.line([(27, 24), (25, 52)], fill=c("#b4aec0"))
    d.line([(31, 28), (34, 32), (30, 36), (34, 40), (31, 44)], fill=c("#e060b0"))
    st = [(32 + math.cos(-math.pi / 2 + i * math.pi / 5) * (8 if i % 2 == 0 else 3), 12 + math.sin(-math.pi / 2 + i * math.pi / 5) * (8 if i % 2 == 0 else 3)) for i in range(10)]
    d.polygon(st, fill=c("#ff90d0"))
    d.point((32, 12), fill=c("#ffffff"))
    save(im, "mythic_trial", (32, 14, 20, c("#ff90d0")))


if __name__ == "__main__":
    for f in (treasure, evolution, recruit, ambush, special_shop, forge, trade_off_altar, salvage_camp, blessing, wandering_tamer, unstable_lab, mythic_trial):
        f()
    print("done")
