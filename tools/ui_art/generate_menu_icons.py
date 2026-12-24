#!/usr/bin/env python3
"""Draws the pictures of the town's menu that have no icon of their own:
ui/art/icons/bar_<name>.png, 16x16 pixels doubled, with a dark outline like the
other bar_* icons.

    python3 tools/ui_art/generate_menu_icons.py
"""
import os

from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "../../ui/art/icons")
INK = (38, 26, 20, 255)
COLORS = {
    "g": (150, 158, 170, 255), "G": (205, 212, 222, 255),   # steel
    "y": (233, 196, 106, 255), "b": (76, 134, 201, 255),    # gold, blue
    "p": (244, 228, 200, 255), "P": (201, 176, 134, 255),   # paper
    "r": (184, 62, 56, 255), "R": (224, 104, 92, 255),      # red
}
ICONS = {
    "menu": """
..............
.pppppppppppp.
.PPPPPPPPPPPP.
..............
..............
.pppppppppppp.
.PPPPPPPPPPPP.
..............
..............
.pppppppppppp.
.PPPPPPPPPPPP.
..............
..............
..............""",
    "gear": """
......GG......
.GG...GG...gg.
.GGG.GGGG.ggg.
..GGGGGGGggg..
...GGG..ggg...
..GGG....ggg..
GGGG......gggg
GGGG......gggg
..GGG....ggg..
...GGG..ggg...
..GGGggggggg..
.GGG.gggg.ggg.
.GG...gg...gg.
......gg......""",
    "swap": """
..............
.........y....
.........yy...
.yyyyyyyyyyy..
.yyyyyyyyyyyy.
.........yyy..
.........y....
....b.........
..bbb.........
.bbbbbbbbbbbb.
..bbbbbbbbbbb.
...bb.........
....b.........
..............""",
    "letter": """
..............
..............
pppppppppppppp
pPppppppppppPp
ppPppppppppPpp
pppPppppppPppp
ppppPppppPpppp
pppppPPPPppppp
pppppppppppppp
ppppPppppPpppp
pppPppppppPppp
PPPPPPPPPPPPPP
..............
..............""",
    "ban": """
.....RRRR.....
...RRRRRRRR...
..RRR....rrr..
.RRRR.....rrr.
.RRRRR.....rr.
RRR.RRR....rrr
RR...RRR....rr
RR....RRR...rr
RRR....RRR.rrr
.RR.....RRRrr.
.RRR.....rrrr.
..RRR....rrr..
...rrrrrrrr...
.....rrrr.....""",
}


def draw(rows: list[str]) -> Image.Image:
    image = Image.new("RGBA", (16, 16))
    filled = {(x + 1, y + 1): COLORS[c] for y, row in enumerate(rows) for x, c in enumerate(row) if c != "."}
    for (x, y) in filled:
        for beside in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if beside not in filled:
                image.putpixel(beside, INK)
    for place, color in filled.items():
        image.putpixel(place, color)
    return image.resize((32, 32), Image.NEAREST)


for name, art in ICONS.items():
    draw(art.strip("\n").split("\n")).save(os.path.join(OUT, f"bar_{name}.png"))
