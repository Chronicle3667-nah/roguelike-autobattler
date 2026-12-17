"""Draws the main action buttons (plaque style) as 9-slice PNGs, at 2x.
python tools/make_buttons.py -> Sprites/UI/buttons/plaque_<name>.png"""
import os
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "Sprites", "UI", "buttons")
W, H = 40, 16  # 1x pixels
EDGE = (11, 12, 17)
GOLD, GOLD_D, GOLD_L = (212, 168, 69), (138, 100, 36), (247, 214, 120)
FILLS = {  # base, highlight, shadow
    "green": ((63, 138, 74), (104, 181, 102), (36, 88, 48)),
    "bronze": ((150, 98, 40), (196, 140, 64), (98, 60, 24)),
    "red": ((150, 46, 42), (196, 82, 70), (96, 26, 26)),
    "slate": ((52, 55, 70), (78, 82, 102), (32, 34, 44)),
}


def plaque(base, hi, lo):
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    p = im.load()
    for y in range(H):
        for x in range(W):
            corner = (x in (0, W - 1)) and (y in (0, H - 1))
            if corner:
                continue
            if x in (0, W - 1) or y in (0, H - 1):
                p[x, y] = EDGE + (255,)
            elif x in (1, W - 2) or y in (1, H - 2):
                # gold rim: light on top/left, dark on bottom/right
                p[x, y] = (GOLD_L if y == 1 else GOLD_D if y == H - 2 or x == W - 2 else GOLD) + (255,)
            elif y == 2:
                p[x, y] = hi + (255,)
            elif y >= H - 4:
                p[x, y] = lo + (255,)
            else:
                p[x, y] = base + (255,)
    # inner corner notches on the rim for a carved look
    for x, y in ((2, 2), (W - 3, 2), (2, H - 3), (W - 3, H - 3)):
        p[x, y] = GOLD + (255,)
    return im


os.makedirs(OUT, exist_ok=True)
for name, (b, h, l) in FILLS.items():
    im = plaque(b, h, l)
    im.resize((W * 2, H * 2), Image.NEAREST).save(os.path.join(OUT, f"plaque_{name}.png"))
print("ok")
