"""Hub characters, drawn by hand in code (Chronicle 2026-12-24).

The summoner (player): hooded robe, a summoner tome tucked at the waist, a
backpack on the back. About 32 art px tall in a 48 x 48 frame.
The three indoor NPCs from the Indoor NPCs reference sheet: Builder,
Librarian, Scholar, about 36 px tall in 48 x 48 frames.

Rules from the sheet: side view facing right, 1x art pixels (the game shows
them at 2x), flat 3-4 shade ramps, light from the upper left, a 1 px
#281A16 outline on the outer edge only, transparent background, feet on the
bottom row. Strips are horizontal, one 48 x 48 frame after another.

Each figure is a list of layers drawn back to front; a layer is a small
ASCII grid with a key per colour, placed at an (x, y) in the frame. The
animation moves layers by whole pixels.

Run: python tools/make_characters.py  (CHARS_OUT overrides the folder)
"""
import os
from PIL import Image

OUT = os.environ.get("CHARS_OUT") or (os.path.join(os.path.dirname(__file__), "..", "Sprites", "Characters"))
F = 48
OUTLINE = (0x28, 0x1A, 0x16, 255)


def hx(c):
    c = c.lstrip("#")
    return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16), 255)


class Frame:
    def __init__(self):
        self.im = Image.new("RGBA", (F, F), (0, 0, 0, 0))
        self.px = self.im.load()

    def grid(self, rows, keys, x, y, flip=False):
        for j, row in enumerate(rows):
            if flip:
                row = row[::-1]
            for i, ch in enumerate(row):
                if ch in (" ", "."):
                    continue
                X, Y = x + i, y + j
                if 0 <= X < F and 0 <= Y < F:
                    self.px[X, Y] = hx(keys[ch])

    def dot(self, x, y, c):
        if 0 <= x < F and 0 <= y < F:
            self.px[x, y] = hx(c)

    def outlined(self):
        """Adds the 1 px outline on the outer edge (4-neighbours)."""
        src = self.im.copy()
        s = src.load()
        out = src.copy()
        o = out.load()
        for y in range(F):
            for x in range(F):
                if s[x, y][3]:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    X, Y = x + dx, y + dy
                    if 0 <= X < F and 0 <= Y < F and s[X, Y][3]:
                        o[x, y] = OUTLINE
                        break
        return out


def strip(frames, name):
    os.makedirs(OUT, exist_ok=True)
    im = Image.new("RGBA", (F * len(frames), F), (0, 0, 0, 0))
    for i, fr in enumerate(frames):
        im.alpha_composite(fr.outlined(), (i * F, 0))
    im.save(os.path.join(OUT, name + ".png"))
    return im


# ======================================================================
# The summoner
# ======================================================================
SUMMONER = {
    "H": "#33244f", "h": "#4e3780", "l": "#6c51a8", "L": "#8f76c8",   # robe ramp
    "s": "#f0c8a0", "S": "#c89870", "e": "#281a16",                     # face
    "b": "#8a5c36", "B": "#5a3a24", "c": "#b07c4c",                     # backpack leather
    "r": "#4c7840", "R": "#36592e",                                     # bedroll
    "k": "#3e2618", "y": "#ffc860", "Y": "#c8963c",                     # belt, gold
    "t": "#a83a2c", "T": "#7a2a20", "p": "#f2ebda", "g": "#9ef0ff",     # tome
    "f": "#3e2618", "F": "#5a3a24",                                     # boots
}

# Hood and face, facing right (13 x 11).
S_HOOD = [
    "    hhhhh    ",
    "  hhhllllhh  ",
    " Hhhlllllllh ",
    " HhllLLllllhh",
    "HHhllLlllhhhh",
    "HHhlllhSsssh ",
    "HHhhhhSssesh ",
    "HHhhhhSsssss ",
    "HHHhhhhSssh  ",
    " HHHhhhhhhh  ",
    "  HHHhhhhh   ",
]
S_HOOD_BLINK = list(S_HOOD)
S_HOOD_BLINK[6] = "HHhhhhSsssSh "

# Robe from the shoulders to the hem (15 x 15).
S_ROBE = [
    "   Hhhhhhhh    ",
    "  HHhhhlllhh   ",
    "  HHhhllllhhh  ",
    "  HHhhllllhhh  ",
    " HHHhhllllhhh  ",
    " HHHhhlllhhhh  ",
    " HHkkkkkkkkkk  ",
    " HHHhhhllhhhhh ",
    " HHHhhhllhhhhh ",
    " HHHhhhllhhhhh ",
    " HHHhhhllhhhhh ",
    "HHHHhhhllhhhhh ",
    "HHHHhhhllhhhhh ",
    "HHHHhhhllhhhhhh",
    "HHHHhhhllhhhhhh",
    "HHHHhhhlllhhhhh",
    "HHHHhhhlllhhhhh",
    "HHHHHhhhllhhhhh",
    "HHHHHhhhlhhhhhh",
    "HHHHHHhhhhhhhhh",
    " HHHHHHHhhhhhH ",
]
# The front arm: sleeve and hand hanging at the side (5 x 8).
S_ARM = [
    "hll  ",
    "hlll ",
    "hlll ",
    "hhll ",
    "hhhl ",
    " hhh ",
    " sSs ",
    "  S  ",
]
# Backpack with a bedroll on top (7 x 12), on the back (left).
S_PACK = [
    " rrrrr ",
    "rRrrrRr",
    " RRRRR ",
    "bccccb ",
    "bcbbbcb",
    "bbbbbbb",
    "bBBBBbb",
    "bbyybbb",
    "bbbbbbb",
    "bbbbbbB",
    "Bbbbbbb",
    " BBBBB ",
]
# Summoner tome tucked in the belt at the front hip (5 x 6), gold clasp and rune.
S_TOME = [
    "ppppT",
    "tttTT",
    "tygtT",
    "tttTT",
    "tttTT",
    " TTT ",
]
S_TOME_GLOW = [
    "ppppT",
    "tttTT",
    "tygtT",
    "tggtT",
    "tttTT",
    " TTT ",
]
S_FOOT = ["fFFf", "ffff"]


def summoner_frame(bob=0, step=None, blink=False, glow=False, sway=0, pack=0, hem=0):
    """step: None standing, or (back_foot_dx, front_foot_dx, lift_back, lift_front)."""
    fr = Frame()
    X0, TOP = 17, 15            # hood origin; feet end on row 47
    hy = TOP + bob
    # Feet (behind the hem).
    if step is None:
        fr.grid(S_FOOT, SUMMONER, X0 + 2, 46)
        fr.grid(S_FOOT, SUMMONER, X0 + 7, 46)
    else:
        bdx, fdx, bl, fl = step
        fr.grid(S_FOOT, SUMMONER, X0 + 2 + bdx, 46 - bl)
        fr.grid(S_FOOT, SUMMONER, X0 + 7 + fdx, 46 - fl)
    # Robe, then the hem sways a pixel when walking.
    # The hem swings a pixel toward the leading foot when walking.
    fr.grid(S_ROBE[:-6], SUMMONER, X0 - 2, hy + 10)
    fr.grid(S_ROBE[-6:-3], SUMMONER, X0 - 2 + (hem + 1) // 2 if hem > 0 else X0 - 2 + hem // 2, hy + 10 + len(S_ROBE) - 6)
    fr.grid(S_ROBE[-3:], SUMMONER, X0 - 2 + hem, hy + 10 + len(S_ROBE) - 3)
    # Backpack on the back.
    fr.grid(S_PACK, SUMMONER, X0 - 7, hy + 7 + pack)
    # Strap over the shoulder.
    fr.dot(X0 + 1, hy + 11, "#5a3a24")
    fr.dot(X0 + 2, hy + 12, "#5a3a24")
    # Hood on top.
    fr.grid(S_HOOD_BLINK if blink else S_HOOD, SUMMONER, X0, hy)
    # Tome at the front hip, under the belt line.
    fr.grid(S_TOME_GLOW if glow else S_TOME, SUMMONER, X0 + 8, hy + 16)
    # Front arm over everything.
    fr.grid(S_ARM, SUMMONER, X0 + 4 + sway, hy + 11)
    return fr


# Seated on the dock bench, back to the viewer (the seat is 9 art px above
# the feet line, so the robe ends on row 38).
S_SIT_HOOD = [
    "     hhh     ",
    "   hhllhhh   ",
    "  hhlllLlhh  ",
    " hhlllllllhh ",
    " hhllllllhhh ",
    "Hhhlllllhhhh ",
    "HHhhhhhhhhhH ",
    "HHHhhhhhhhHH ",
    " HHHhhhhhHH  ",
]
S_SIT_BODY = [
    "  HHhhhhhhhhh  ",
    " HHhhhhhhhhhhh ",
    "HHHhhhhhhhhhhhh",
    "HHHhhhhhhhhhhhH",
    "HHHhhhhhhhhhhhH",
    "HHHHhhhhhhhhhHH",
    "HHHHhhhhhhhhhHH",
    "HHHHHhhhhhhhHHH",
    " HHHHHHHHHHHHH ",
]
S_SIT_PACK = [
    " rrrrrrr ",
    "rRrrrrrRr",
    " RRRRRRR ",
    "bcccccccb",
    "bcbbbbbcb",
    "bbbbbbbbb",
    "bbbyyybbb",
    "bbbbbbbbb",
    "BbbbbbbbB",
    " BBBBBBB ",
]


def summoner_sit_frame(bob=0):
    fr = Frame()
    fr.grid(S_SIT_BODY, SUMMONER, 16, 30 + bob)
    fr.grid(S_SIT_HOOD, SUMMONER, 17, 22 + bob)
    fr.grid(S_SIT_PACK, SUMMONER, 19, 28 + bob)
    # Straps over both shoulders.
    for x in (19, 27):
        fr.dot(x, 29 + bob, "#5a3a24")
    return fr


def make_summoner():
    strip([summoner_sit_frame(1 if i in (2, 3) else 0) for i in range(6)], "summoner_sit")
    idle = []
    for i in range(6):
        idle.append(summoner_frame(bob=1 if i in (2, 3) else 0, blink=i == 4, glow=i in (1, 2)))
    strip(idle, "summoner_idle")
    # Walk: 8 frames; feet pass each other, body bobs on the passing frames.
    steps = [(-4, 4, 0, 0), (-2, 2, 1, 0), (0, 0, 2, 0), (2, -2, 1, 0),
             (4, -4, 0, 0), (2, -2, 0, 1), (0, 0, 0, 2), (-2, 2, 0, 1)]
    hems = [1, 1, 0, -1, -1, -1, 0, 1]
    walk = []
    for i, st in enumerate(steps):
        b = 1 if i in (2, 6) else 0
        walk.append(summoner_frame(bob=-b, step=st, sway=(1 if i < 4 else -1) if i % 4 else 0, pack=b, hem=hems[i]))
    strip(walk, "summoner_walk")


# ======================================================================
# Indoor NPCs (Indoor NPCs reference sheet)
# ======================================================================
SKIN = {"s": "#f0c8a0", "S": "#c89870", "e": "#281a16", "m": "#7a3a2c"}


def npc_frame(parts, keys):
    """parts: list of (rows, x, y) drawn back to front."""
    fr = Frame()
    for rows, x, y in parts:
        fr.grid(rows, keys, x, y)
    return fr


# ---------------------------------------------------------------- Builder
BUILDER = dict(SKIN, **{
    "k": "#5a3424", "K": "#3e2418",                     # hair
    "R": "#a0522d", "r": "#7a3a20",                     # beard
    "y": "#ffc860", "Y": "#c8963c",                     # pencil, buckle
    "w": "#f2ebda", "W": "#cfc3a8",                     # cream shirt
    "a": "#d9a24a", "A": "#a8782e",                     # ochre apron
    "u": "#5a3a24", "U": "#3e2618", "f": "#3e2618", "F": "#2a1a10",
    "b": "#7fb2e0", "B": "#4e82b8", "x": "#e8f2fa",     # blueprint
    "h": "#8a8a96", "H": "#5a3a24", "z": "#e0c070",     # hammer, ruler
})
B_HEAD = [
    "  KkkkkK   ",
    " Kkkkkkkk  ",
    "KkkkkkkkkK ",
    "Kkyssssssk ",
    "Kyysssesss ",
    "KkSsssssss ",
    " kSssssssS ",
    " RRrsssRRs ",
    " RRRRRRRR  ",
    "  RRRRRRR  ",
    "   RRRRR   ",
]
B_HEAD_BLINK = list(B_HEAD)
B_HEAD_BLINK[4] = "KyysssSsss "
B_HEAD_TALK = list(B_HEAD)
B_HEAD_TALK[8] = " RRRRmmRR  "
B_BODY = [
    "  WwwwwwwW     ",
    " WwwwwwwwwwW   ",
    "WwwwwwwwaaawW  ",
    "WwwwwwwaaaaaW  ",
    "WWwwwwwaaaaaa  ",
    "WWwwwwwaaaaaa  ",
    "WWwwwwaaaaaaa  ",
    "UUYUUUUUUUUUU  ",
    "WWwwwwaaaAaaa  ",
    "WWwwwwaaaAaaa  ",
    " WwwwwaaaAaaa  ",
    " uuuuuaaaAaaa  ",
    " uuuuuaaaaaa   ",
    " uuuuuuaaaaa   ",
]
B_TOOLS = [          # hammer and ruler hanging from the belt at the back
    "hhh ",
    " H z",
    " H z",
    " H z",
]
B_LEGS = [
    " uuuuuuuuu  ",
    " uuuuUuuuu  ",
    " uuuuUuuuu  ",
    " uuuU uuuu  ",
    " uuuU uuuu  ",
    " uuuU uuuu  ",
    " uuuU uuuu  ",
    " ffff fffff ",
    " FFFF FFFFF ",
]
B_ROLL = [           # rolled blueprint under the back arm
    "BbbbbbbbbbB",
    "bxbbbxbbbxb",
    "BbbbbbbbbbB",
]
B_ARM_BACK = [
    "Www",
    "Wwww",
    "Ssss",
    " sss",
    " Ss",
]
B_ARM_FRONT = [
    "www ",
    "wwww",
    "WwWw",
    "ssss",
    "ssss",
    "Ssss",
    " sss",
    " SS ",
]


def builder_frame(bob=0, blink=False, tap=0, talk=False, unroll=False):
    X, TOP = 17, 15
    y = TOP + bob
    parts = [
        (B_LEGS, X + 1, 39),
        (B_TOOLS, X - 1, y + 18),
        (B_ARM_BACK, X + 1, y + 12),
        (B_BODY, X, y + 10),
        (B_HEAD_TALK if talk else (B_HEAD_BLINK if blink else B_HEAD), X + 2, y),
    ]
    roll = B_ROLL if not unroll else [r + "bb" for r in B_ROLL]
    parts.append((roll, X + 3, y + 15 - tap))
    parts.append((B_ARM_FRONT, X + 8, y + 11 - tap))
    return npc_frame(parts, BUILDER)


def make_builder():
    # Idle: breathe, tap the roll against the palm (frames 2-3), blink.
    idle = [builder_frame(bob=1 if i in (3, 4) else 0, tap=[0, 1, 2, 1, 0, 0][i], blink=i == 5) for i in range(6)]
    strip(idle, "npc_builder_idle")
    talk = [builder_frame(bob=0, tap=[2, 3, 3, 2, 3, 2][i], talk=i % 2 == 0, unroll=True) for i in range(6)]
    strip(talk, "npc_builder_talk")


# ---------------------------------------------------------------- Librarian
LIBRARIAN = dict(SKIN, **{
    "g": "#d8d8e0", "G": "#a0a0b4",                     # silver hair
    "o": "#ffc860",                                     # gold spectacles, brooch
    "n": "#2e4a7a", "N": "#1e3256", "v": "#4a6fa5",     # robe
    "w": "#f2ebda", "W": "#cfc3a8",                     # collar, pages
    "t": "#a83a2c", "T": "#7a2a20", "q": "#ffc860",     # book, ribbon
    "f": "#3e2618",
})
L_HEAD = [
    "  GggG     ",
    " Gggggg    ",
    "GgggggggG  ",
    "GggggggggG ",
    "GgGsssssgG ",
    " GSssoooes ",
    " GSsssssss ",
    "  Ssssssss ",
    "   Sssss   ",
]
L_HEAD_BLINK = list(L_HEAD)
L_HEAD_BLINK[5] = " GSssoooSs "
L_HEAD_UP = list(L_HEAD)                # pushing the spectacles up: hand at the face
L_HEAD_TALK = list(L_HEAD)
L_HEAD_TALK[7] = "  Ssssssms "
L_BODY = [
    "  wwwwww    ",
    " NnwwwwnnN  ",
    " Nnnnonnnv  ",
    "NNnnnnnnnv  ",
    "NNnnnnnnnv  ",
    "NNnnnnnnnv  ",
    "NNnnnnnnnnv ",
    "NNnnnnnnnnv ",
    "NNnnnnnnnnv ",
    "NNNnnnnnnnnv",
    "NNNnnnnnnnnv",
    "NNNnnnnnnnnv",
    "NNNnnnnnnnnv",
    "NNNNnnnnnnnv",
    "NNNNnnnnnnnv",
    "NNNNnnnnnnnv",
    "NNNNnnnnnnnv",
    "NNNNnnnnnnnnv",
    "NNNNnnnnnnnnv",
    "NNNNnnnnnnnnv",
    "NNNNNnnnnnnnv",
    "NNNNNnnnnnnnv",
    "NNNNNnnnnnnnv",
    "NNNNnnnnnnnnv",
    "NNNNNnnnnnnnv",
    "NNNNNNnnnnnnv",
    "NNNNNNNNnnnnv",
    "vvvvvvvvvvvvv",
]
L_FEET = [" fff  fff"]
L_BOOK = [
    "WwwwW",
    "wwWww",
    "ttttt",
    "  q  ",
    "  q  ",
]
L_BOOK_TURN = [
    "WwwWw",
    "wwWww",
    "ttttt",
    "  q  ",
    "  q  ",
]
L_BOOK_SHUT = [
    "ttttT",
    "ttttT",
    "TTTTT",
    "  q  ",
    "  q  ",
]
L_ARMS = [
    "nnn  ",
    "nnnn ",
    "Nnnns",
    " Nnss",
]


def librarian_frame(bob=0, blink=False, turn=False, push=False, talk=False):
    X, TOP = 17, 11
    y = TOP + bob
    parts = [
        (L_FEET, X + 1, 47),
        (L_BODY, X, y + 8 - bob),
        (L_HEAD_TALK if talk else (L_HEAD_BLINK if blink else L_HEAD), X + 2, y),
    ]
    book = L_BOOK_SHUT if talk else (L_BOOK_TURN if turn else L_BOOK)
    parts.append((book, X + 9, y + 16))
    parts.append((L_ARMS, X + 6, y + 15))
    if push:
        parts.append((["s", "s", "n"], X + 10, y + 6))
    if talk:
        parts.append((["s ", "ss", "nn", "nn"], X + 13, y + 10))
    return npc_frame(parts, LIBRARIAN)


def make_librarian():
    idle = [librarian_frame(bob=1 if i in (2, 3) else 0, turn=i in (1, 2), push=i == 4, blink=i == 5) for i in range(6)]
    strip(idle, "npc_librarian_idle")
    talk = [librarian_frame(talk=True, bob=0) for _ in range(6)]
    for i in (1, 3, 5):
        talk[i] = librarian_frame(talk=False, turn=False)
        talk[i] = librarian_frame(talk=True)
    strip(talk, "npc_librarian_talk")


# ---------------------------------------------------------------- Scholar
SCHOLAR = dict(SKIN, **{
    "k": "#2a2030", "K": "#1a1420",                     # messy dark hair
    "o": "#c8963c", "O": "#ffd87a", "i": "#9ec8d8",     # brass goggles
    "c": "#845834", "C": "#5a3a24",                     # field coat
    "t": "#3e8c7a", "T": "#2a6456",                     # teal waistcoat
    "w": "#f2ebda",
    "j": "#6be3a0", "J": "#bff7d8", "g": "#d8eef0",     # jar
    "u": "#4a3a30", "f": "#3e2618",
    "l": "#9ec8d8", "L": "#5a3a24",                     # magnifier
})
SC_HEAD = [
    " k kkk k   ",
    "kKkkkkkkk  ",
    "KkkoOOOokk ",
    "KkkoiOioks ",
    "Kkksssssss ",
    "KkSsssesss ",
    " kSssssssS ",
    "  Sssssss  ",
    "   Ssss    ",
]
SC_HEAD_BLINK = list(SC_HEAD)
SC_HEAD_BLINK[5] = "KkSsssSsss "
SC_HEAD_TALK = list(SC_HEAD)
SC_HEAD_TALK[7] = "  Ssssmss  "
SC_BODY = [
    "  cwwwc    ",
    " cCwtwtcc  ",
    " cCwttttc  ",
    "cCCtttttc  ",
    "cCCtCtttcc ",
    "cCCttCttcc ",
    "cCCtttCtcc ",
    "cCCuuuuucc ",
    "cCCcuuuucc ",
    "cCCcuuuucc ",
    "cCCcuuuuccc",
    "cCCc uuuccc",
    "cCCc uuu cc",
    "CCC  uuu  c",
]
SC_LEGS = [
    "   uuu uuu ",
    "   uuu uuu ",
    "   uuu uuu ",
    "   uuu uuu ",
    "   uuu uuu ",
    "   uuu uuu ",
    "   uuu uuu ",
    "   uuu uuu ",
    "   uuu uuu ",
    "   uuu uuu ",
    "   uuu uuu ",
    "  ffff ffff",
    "  ffff ffff",
]
SC_ARM_JAR = [       # front arm raised holding the jar
    " gg ",
    "gjjg",
    "gJjg",
    "gjjg",
    " ss ",
    " cc ",
    " cc ",
    "cc  ",
]
SC_ARM_JAR_UP = [
    " gg ",
    "gjjg",
    "gJJg",
    "gjJg",
    "gjjg",
    " ss ",
    " cc ",
    "cc  ",
]
SC_ARM_GLASS = [     # back arm with the magnifying glass
    " LL ",
    "LllL",
    "LllL",
    " LL ",
    "  L ",
    " ss ",
    "cc  ",
]


def scholar_frame(bob=0, blink=False, lift=0, glow=False, talk=False, hair=0):
    X, TOP = 17, 13
    y = TOP + bob
    parts = [
        (SC_LEGS, X, 34),
        (SC_ARM_GLASS, X + 9, y + 10 - lift),
        (SC_BODY, X, y + 8 - bob + 0),
        (SC_HEAD_TALK if talk else (SC_HEAD_BLINK if blink else SC_HEAD), X + 1, y - hair),
        ((SC_ARM_JAR_UP if glow else SC_ARM_JAR), X + 7, y + 12 - lift * 2),
    ]
    return npc_frame(parts, SCHOLAR)


def make_scholar():
    idle = [scholar_frame(bob=1 if i in (4, 5) else 0, lift=[0, 1, 2, 2, 1, 0][i], glow=i in (2, 3), blink=i == 5) for i in range(6)]
    strip(idle, "npc_scholar_idle")
    talk = [scholar_frame(talk=i % 2 == 0, lift=2 if i % 2 == 0 else 3, hair=1 if i % 3 == 0 else 0) for i in range(6)]
    strip(talk, "npc_scholar_talk")


if __name__ == "__main__":
    make_summoner()
    make_builder()
    make_librarian()
    make_scholar()
    print("ok")
