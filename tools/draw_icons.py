"""Hand-drawn 16x16 icons, final (Chronicle approved 2026-12-18). Endesga 32 colors, 1 px dark outline.
python tools/draw_icons.py -> Sprites/UI/icons16/<name>.png and 2x copies in Sprites/UI/icons/"""
import os
from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..", "Sprites", "UI")
PAL = {
    "o": (24, 20, 37), "w": (255, 255, 255), "p": (234, 212, 170), "P": (228, 166, 114),
    "b": (184, 111, 80), "B": (115, 62, 57), "r": (162, 38, 51), "R": (228, 59, 68),
    "g": (62, 137, 72), "G": (99, 199, 77), "y": (254, 174, 52), "Y": (254, 231, 97),
    "u": (18, 78, 137), "U": (0, 153, 219), "s": (139, 155, 180),
    "v": (104, 56, 108), "V": (181, 80, 136), "m": (212, 140, 230), "k": (90, 105, 136), "K": (192, 203, 220),
    "e": (247, 118, 34), "c": (44, 232, 245),
}
ICONS = {
    # open journal: two parchment pages, red bookmark ribbon, brown cover
    "passive": [
        "................",
        "................",
        "..ooo......ooo..",
        ".opppoo..oopppo.",
        ".opBBppoopBBBpo.",
        ".opppppoopppppo.",
        ".opBBBpoopBBppo.",
        ".opppppoopppppo.",
        ".opBBppoopBBBpo.",
        ".opppppoorppppo.",
        ".oPPPPPoorPPPPo.",
        "obbbbbbbRbbbbbbo",
        ".oooooobrboooooo",
        "........oro.....",
        "................",
        "................",
    ],
    # team banner: pole with gold finial and a red swallow-tail flag with a gold crest
    "team_passive": [
        "..oo............",
        ".oYYo...........",
        ".oyyo...........",
        "..ob.oooooooo...",
        "..obooRRRRRRRo..",
        "..obooRRYYRRRo..",
        "..obooRYwwYRRo..",
        "..obooRRYYRRRo..",
        "..obooRRRRRRRo..",
        "..obooRRRRRRRo..",
        "..oboorrRrrrro..",
        "..obo.orro.rro..",
        "..obo..oo...oo..",
        "..obo...........",
        "..obo...........",
        "..ooo...........",
    ],
    # mutation item: corked vial with a purple swirl
    "twist_serum": [
        "................",
        "......oooo......",
        ".....obbbbo.....",
        "......oBBo......",
        "......owwo......",
        ".....ow..wo.....",
        "....ow....wo....",
        "...owmmVVmmwo...",
        "..owmVVmmVVmmo..",
        "..omVmmVVmmVmo..",
        "..oVmVVmmVVmVo..",
        "..omVmmVVmmVmo..",
        "..ovVVvvVVvvVo..",
        "...ovvvvvvvvo...",
        "....oooooooo....",
        "................",
    ],
    # mutation item: grey stone with a glowing purple rune crack
    "graft_stone": [
        "................",
        "................",
        ".....ooooo......",
        "....oKKKKkoo....",
        "...oKKkkmkkkoo..",
        "..oKkkkmmkkkkko.",
        "..oKkkmVkkkkkko.",
        ".oKkkkkmmkkkkko.",
        ".oKkkkkkVmkkkko.",
        ".okkkkkkmVkkkso.",
        ".okkkkkmmkkksso.",
        "..okkkkVkkksso..",
        "..ossskkkssso...",
        "...oooosssoo....",
        "......oooo......",
        "................",
    ],
    # healing: round red potion flask
    "potion": [
        "................",
        "......oooo......",
        ".....obbbbo.....",
        "......oBBo......",
        "......owwo......",
        ".....ow..wo.....",
        "....ow.w..wo....",
        "...ow.w....wo...",
        "...oRRRRRRRRo...",
        "..oRwRRRRRRRro..",
        "..oRwRRRRRRRro..",
        "..oRRRRRRRRrro..",
        "...oRRRRRRrro...",
        "....orrrrrro....",
        ".....oooooo.....",
        "................",
    ],
    # healing: jar with green mist puffing out
    "mending_mist": [
        "....oo...oo.....",
        "...oGGo.oGGo....",
        "..oGwGGoGGgo....",
        "...oGGgGGgo.....",
        "....ogGGgo......",
        ".....oooooo.....",
        ".....obbbbo.....",
        "....oooooooo....",
        "...owgGGGGGgo...",
        "...owGGGGGGgo...",
        "...oGGGGGGGgo...",
        "...oGGGGGGggo...",
        "...ogGGGGgggo...",
        "....oggggggo....",
        ".....oooooo.....",
        "................",
    ],
    # healing: revive ember, a flame with a bright core
    "revive_ember": [
        ".......o........",
        "......oeo.......",
        "......oeo...o...",
        ".....oeyeo.oeo..",
        "..o..oeyeo.oeo..",
        ".oeo.oeYyeoeyeo.",
        ".oeyooeYYyeeyeo.",
        ".oeyyeyYwYyyyeo.",
        ".oeyyyYwwYyyyeo.",
        ".oeyyYwwwwYyyeo.",
        "..oeyYwwwwYyeo..",
        "..oeyyYwwYyyeo..",
        "...oeyyYYyyeo...",
        "....oeeeeeeo....",
        ".....oooooo.....",
        "................",
    ],
}
for name, rows in ICONS.items():
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            if c != ".":
                im.putpixel((x, y), PAL[c] + (255,))
    im.save(os.path.join(ROOT, "icons16", name + ".png"))
    im.resize((32, 32), Image.NEAREST).save(os.path.join(ROOT, "icons", name + ".png"))
print("ok")
