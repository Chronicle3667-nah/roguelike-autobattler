"""Rest screen campfire (Chronicle 2026-12-23): a stone ring with crossed
logs and glowing embers, plus an 8-frame flame loop. Drawn at 1x, shown at
2x in game (scripts/campaign/campfire_view.gd adds glow, sparks and smoke).
python tools/make_campfire.py -> Sprites/UI/camp/"""
import os, math
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), "..", "Sprites", "UI", "camp")
os.makedirs(OUT, exist_ok=True)
INK = (30, 18, 14, 255)


def outline(im):
    src = im.copy(); px, sp = im.load(), src.load()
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


def base():
    W, H = 44, 24
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    cx, cy = 22, 13
    # Ash bed with glowing embers.
    d.ellipse([cx - 15, cy - 5, cx + 15, cy + 6], fill=(60, 44, 40, 255))
    d.ellipse([cx - 10, cy - 3, cx + 10, cy + 4], fill=(120, 50, 30, 255))
    for x, y in ((16, 12), (20, 15), (25, 12), (28, 15), (22, 11), (18, 14)):
        d.point((x, y), fill=(255, 150, 60, 255))
    # Crossed logs.
    log, hi, end = (110, 66, 34, 255), (150, 98, 56, 255), (200, 160, 110, 255)
    d.line([(8, 17), (36, 8)], fill=log, width=4)
    d.line([(9, 15), (35, 7)], fill=hi)
    d.line([(8, 8), (36, 17)], fill=log, width=4)
    d.line([(9, 7), (35, 15)], fill=hi)
    for x, y in ((7, 17), (37, 8), (7, 8), (37, 17)):
        d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=end)
        d.point((x, y), fill=log)
    # Stone ring (front stones drawn last so they overlap the logs).
    stones = []
    for i in range(11):
        a = math.tau * i / 11
        stones.append((cx + math.cos(a) * 19, cy + math.sin(a) * 8))
    stones.sort(key=lambda p: p[1])
    for sx, sy in stones:
        d.ellipse([sx - 3, sy - 2, sx + 3, sy + 2], fill=(110, 104, 116, 255))
        d.line([(sx - 2, sy - 2), (sx + 1, sy - 2)], fill=(160, 154, 168, 255))
    outline(im)
    im.resize((W * 2, H * 2), Image.NEAREST).save(os.path.join(OUT, "fire_base.png"))


FLAME = [(176, 40, 24), (232, 96, 32), (255, 168, 56), (255, 226, 120), (255, 250, 214)]


def flames(frames=8):
    W, H = 36, 40
    sheet = Image.new("RGBA", (W * frames, H), (0, 0, 0, 0))
    for f in range(frames):
        ph = math.tau * f / frames
        im = Image.new("RGBA", (W, H), (0, 0, 0, 0)); px = im.load()
        tongues = [(-8, 0.62, 0.0), (-4, 0.85, 0.8), (0, 1.0, 1.6), (4, 0.8, 2.6), (8, 0.58, 3.5), (-2, 0.5, 4.4), (3, 0.55, 5.3)]
        for y in range(H):
            t = 1 - y / (H - 1)  # 1 at the bottom
            for x in range(W):
                dx = x - W / 2 + 0.5
                heat = 0.0
                for ox, hscale, off in tongues:
                    hgt = hscale * (0.82 + 0.18 * math.sin(ph * 2 + off))
                    up = 1 - y / (H - 1)  # 0 at bottom, 1 at top
                    if up > hgt:
                        continue
                    sway = math.sin(ph + off + up * 4.0) * 2.4 * up
                    width = 7.5 * (1 - up / hgt) ** 0.7 * (1.0 if ox == 0 else 0.8)
                    dist = abs(dx - ox - sway)
                    if dist < width:
                        heat = max(heat, (1 - dist / width) * (1 - up / hgt * 0.6))
                if heat <= 0.05:
                    continue
                level = min(4, int(heat * 5.2))
                px[x, y] = FLAME[level] + (255,)
        sheet.alpha_composite(im, (f * W, 0))
    sheet.resize((W * frames * 2, H * 2), Image.NEAREST).save(os.path.join(OUT, "flames.png"))


if __name__ == "__main__":
    base(); flames()
    print("done")
