"""Hand-drawn paper scrap for pill-shaped boxes (pill kind "C" preview,
Chronicle 2026-12-23: "a more paper like theme"). A torn strip of old
journal paper: ragged left/right ends, slightly wavy top and bottom, a
darker worn rim and a few age specks. 9-slice friendly: the middle columns
repeat cleanly.
python tools/make_paper.py -> Sprites/UI/paper/paper_pill.png (+ _x2)"""
import os, random
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "Sprites", "UI", "paper")
W, H = 48, 20
INK = (74, 56, 38, 255)
PAPER = (239, 225, 191, 255)
WORN = (214, 193, 150, 255)
LIGHT = (248, 239, 214, 255)
SPECK = (196, 172, 128, 255)
random.seed(7)
# ragged ends: how far in each row starts (left) / ends (right)
left = [3, 2, 1, 2, 0, 1, 0, 1, 2, 1, 0, 0, 1, 0, 2, 1, 0, 1, 2, 3]
right = [2, 1, 2, 0, 1, 0, 2, 1, 0, 0, 1, 2, 0, 1, 0, 2, 1, 0, 1, 3]
# gentle wave on top/bottom, the same every 8 px so the middle tiles
wave = [0, 0, 1, 1, 1, 0, 0, 0]
im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
for y in range(H):
    for x in range(left[y], W - right[y]):
        top = wave[x % 8] if 8 <= x < W - 8 else 0
        bot = H - 1 - wave[(x + 3) % 8] if 8 <= x < W - 8 else H - 1
        if y < top or y > bot:
            continue
        edge = (x == left[y] or x == W - 1 - right[y] or y == top or y == bot)
        im.putpixel((x, y), INK if edge else PAPER)
# worn rim just inside the outline, light line under the top edge
px = im.load()
for y in range(H):
    for x in range(W):
        if px[x, y] != PAPER:
            continue
        n = [px[x + dx, y + dy] if 0 <= x + dx < W and 0 <= y + dy < H else (0, 0, 0, 0) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))]
        if any(c == INK for c in n):
            above_is_edge = y > 0 and px[x, y - 1] == INK
            px[x, y] = LIGHT if above_is_edge and y < H // 2 else WORN
for x, y in ((5, 5), (6, 14), (40, 6), (43, 13), (20, 15), (29, 4)):
    if px[x, y] == PAPER:
        px[x, y] = SPECK
im.save(os.path.join(OUT, "paper_pill.png"))
im.resize((W * 2, H * 2), Image.NEAREST).save(os.path.join(OUT, "paper_pill_x2.png"))
print("ok")
