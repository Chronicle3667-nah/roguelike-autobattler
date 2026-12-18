"""Builds the ink-brush pixel fonts from glyphs_body.py.
  python tools/font/build_font.py  ->  Fonts/summoners_hand.ttf (body, 8px caps)
                                       Fonts/summoners_hand_title.ttf (title, 16px caps)
Use the body font at size 12 (or 24 for 2x) and the title at size 24 (48 for 2x)
so every font pixel lands on whole screen pixels."""
import os, sys
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
sys.path.insert(0, os.path.dirname(__file__))
from glyphs_body import G, SPACE

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "Fonts")
PX = 100  # font units per pixel
MEDIEVAL = True  # pen serifs on stems
THIN = False  # elegant: 2px down-strokes drawn 1px
ITALIC = False  # pixel slant: rows shift right 1px per ITALIC_STEP rows above the baseline
ITALIC_STEP = 4


def bitmap(rows, thin=False):
    w = max((len(r) for r in rows), default=0)
    bmp = [[c == "#" for c in r.ljust(w, ".")] for r in rows]
    if thin:  # exact 2px runs keep only their left pixel
        for row in bmp:
            for x in range(w - 1):
                if row[x] and row[x + 1] and (x == 0 or not row[x - 1]) and (x + 2 >= w or not row[x + 2]):
                    row[x + 1] = False
    return bmp, w


def gothic(bmp, w):
    """Medieval pen serifs on stems: a flag serif to the left of each stem
    top and a foot to the right of each stem bottom. Pads one column per side."""
    h = len(bmp)
    b = [[False] + row + [False] for row in bmp]
    w += 2
    get = lambda x, y: 0 <= y < h and 0 <= x < w and b[y][x]
    out = [row[:] for row in b]
    sw = 1 if THIN else 2  # stem width
    for y in range(h):
        for x in range(w):
            if not all(get(x + i, y) for i in range(sw)) or get(x - 1, y) or get(x + sw, y):
                continue
            col = lambda yy: all(get(x + i, yy) for i in range(sw))
            none = lambda yy: not any(get(x + i, yy) for i in range(sw))
            # stem top (stem at least 3px tall): flag serif to the left
            if none(y - 1) and col(y + 1) and (not THIN or (col(y + 2) and not get(x + sw, y + 1))) and not get(x - 1, y + 1) and not get(x - 1, y - 1):
                out[y][x - 1] = True
            # stem bottom: foot to the right
            if none(y + 1) and col(y - 1) and (not THIN or (col(y - 2) and not get(x - 1, y - 1))) and not get(x + sw, y - 1) and not get(x + sw, y + 1) and not get(x + sw + 1, y):
                out[y][x + sw] = True
    return out, w


def brush(bmp, w):
    """2x upscale, then ink-brush details: angled nib cut on stroke tops,
    tapered stroke ends and a small ink blob where strokes finish."""
    h = len(bmp)
    W, H = w * 2, h * 2
    def src(x, y):
        return 0 <= y < h and 0 <= x < w and bmp[y][x]
    big = [[False] * W for _ in range(H)]
    for y in range(h):
        for x in range(w):
            if not bmp[y][x]:
                continue
            # thin side-strokes (no ink above or below) stay 1px: pen pressure contrast
            thin = not src(x, y - 1) and not src(x, y + 1)
            for dy in ((1,) if thin else (0, 1)):
                big[y * 2 + dy][x * 2] = big[y * 2 + dy][x * 2 + 1] = True
    get = lambda g, x, y: 0 <= y < H and 0 <= x < W and g[y][x]
    out = [row[:] for row in big]
    for y in range(H):
        for x in range(W):
            if not big[y][x]:
                # ink blob: fill concave elbows so joins look pooled
                if get(big, x - 1, y) and get(big, x, y + 1) and get(big, x - 1, y + 1) and not get(big, x + 1, y) and not get(big, x, y - 1) and get(big, x - 1, y - 1):
                    out[y][x] = True
                continue
            up, down = get(big, x, y - 1), get(big, x, y + 1)
            left, right = get(big, x - 1, y), get(big, x + 1, y)
            # nib cut: top-left corner of a stroke that is at least 3px wide/tall
            if not up and not left and right and down and get(big, x + 2, y) and get(big, x, y + 2):
                out[y][x] = False
            # taper: bottom-left corner of a stroke end
            if not down and not left and right and up and not get(big, x + 2, y) and get(big, x + 1, y - 1):
                out[y][x] = False
    return out, W


def slant(bmp, w, cap, lp, step):
    """Pixel italic: shift each row right by its height above the baseline / step.
    Descender rows shift left. Keeps the baseline column position."""
    shifts = [max(0, (cap - 1 - r) // step) for r in range(len(bmp))]  # descenders stay put
    lo = min(shifts + [0])
    hi = max(shifts + [0])
    nw = w + hi - lo
    out = []
    for r, row in enumerate(bmp):
        s = shifts[r] - lo
        out.append([False] * s + row + [False] * (nw - w - s))
    return out, nw, lp - lo  # left descender overhang counts as hang-in


def draw(rows_bool, w, top_row_from_baseline, shift=0):
    pen = TTGlyphPen(None)
    for r, row in enumerate(rows_bool):
        y1 = (top_row_from_baseline - r) * PX
        y0 = y1 - PX
        x = 0
        while x < w:
            if row[x]:
                s = x
                while x < w and row[x]:
                    x += 1
                a, z = (s + shift) * PX, (x + shift) * PX
                pen.moveTo((a, y0)); pen.lineTo((a, y1)); pen.lineTo((z, y1)); pen.lineTo((z, y0)); pen.closePath()
            else:
                x += 1
    return pen.glyph()


def build(name, family, scale, path):
    cap = 8 * scale
    ascent, descent = cap + scale, 3 * scale  # px
    upem = (ascent + descent) * PX
    order, cmap, glyphs, metrics = [".notdef", "space"], {32: "space"}, {}, {}
    bitmaps = {" ": {"rows": [], "lp": 0, "advance": SPACE}}
    glyphs[".notdef"] = TTGlyphPen(None).glyph(); metrics[".notdef"] = (SPACE * scale * PX, 0)
    glyphs["space"] = TTGlyphPen(None).glyph(); metrics["space"] = (SPACE * scale * PX, 0)
    for ch, rows in G.items():
        gname = "uni%04X" % ord(ch)
        bmp, w = bitmap(rows, THIN and ch.isalnum())
        lp = 0
        if MEDIEVAL and ch.isalnum():
            bmp, w = gothic(bmp, w)
            while w > 1 and not any(r[w - 1] for r in bmp):  # drop unused right pad
                bmp = [r[:-1] for r in bmp]; w -= 1
            if any(r[0] for r in bmp):
                lp = 1  # left serif hangs into the gap before the letter
            else:
                bmp = [r[1:] for r in bmp]; w -= 1
        if scale == 2:
            bmp, w = brush(bmp, w)
        lp *= scale  # left hang in real pixels
        advance = w - lp + scale  # upright advance; italic tops lean into the gap
        if ITALIC:
            bmp, w, lp = slant(bmp, w, cap, lp, ITALIC_STEP * scale)
        if scale == 1:
            bitmaps[ch] = {"rows": ["".join("#" if c else "." for c in r) for r in bmp], "lp": lp, "advance": advance}
        glyphs[gname] = draw(bmp, w, cap, -lp)  # row 0 top edge sits at cap height
        metrics[gname] = (advance * PX, 0)
        order.append(gname); cmap[ord(ch)] = gname
    fb = FontBuilder(upem, isTTF=True)
    fb.setupGlyphOrder(order)
    fb.setupCharacterMap(cmap)
    fb.setupGlyf(glyphs)
    fb.setupHorizontalMetrics(metrics)
    fb.setupHorizontalHeader(ascent=ascent * PX, descent=-descent * PX)
    fb.setupNameTable({"familyName": family, "styleName": "Regular"})
    fb.setupOS2(sTypoAscender=ascent * PX, sTypoDescender=-descent * PX, usWinAscent=ascent * PX,
                usWinDescent=descent * PX, sCapHeight=cap * PX, sxHeight=6 * scale * PX)
    fb.setupPost()
    fb.save(path)
    if scale == 1:  # pixel bitmaps for UI pills drawn in-game (scripts/ui/pill_maker.gd)
        import json
        with open(os.path.join(OUT, "summoners_hand_glyphs.json"), "w", encoding="utf8") as f:
            json.dump(bitmaps, f, ensure_ascii=False, separators=(",", ":"))
    print("saved", path, "use size", ascent + descent)


os.makedirs(OUT, exist_ok=True)
build("body", "Summoners Hand", 1, os.path.join(OUT, "summoners_hand.ttf"))
build("title", "Summoners Hand Title", 2, os.path.join(OUT, "summoners_hand_title.ttf"))
