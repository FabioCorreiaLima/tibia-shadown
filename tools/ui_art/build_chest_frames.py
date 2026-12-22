#!/usr/bin/env python3
"""Draws the six chests of the banker, from closed to open.

Writes world/town/chests_window/art/chest_<kind>.png, a row of 4 frames
(closed, ajar, half open, open), and ui/art/icons/chest_<kind>.png, the closed
chest alone, for the cards.

Usage: python3 tools/ui_art/build_chest_frames.py
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
WIDTH, HEIGHT = 48, 48
FRAMES = 4
OUTLINE = (24, 16, 22)
INSIDE = (38, 22, 26)
GOLD_COINS = ((255, 222, 98), (232, 164, 44), (158, 96, 26))

# kind: (body light, body dark), (metal light, metal middle, metal dark), treasure
CHESTS = {
    "wood": (((158, 104, 60), (116, 72, 42)), ((206, 164, 112), (164, 120, 74), (108, 74, 44)), GOLD_COINS),
    "iron": (((112, 84, 70), (80, 58, 50)), ((186, 194, 204), (132, 142, 154), (82, 90, 104)), GOLD_COINS),
    "bronze": (((132, 66, 44), (96, 46, 36)), ((255, 170, 104), (214, 112, 58), (138, 64, 34)), GOLD_COINS),
    "silver": (((74, 98, 152), (52, 70, 116)), ((240, 246, 255), (174, 194, 224), (108, 126, 164)), ((255, 255, 255), (196, 210, 232), (120, 138, 172))),
    "gold": (((150, 40, 48), (108, 26, 40)), ((255, 232, 112), (246, 180, 40), (168, 104, 24)), GOLD_COINS),
    "platinum": (((34, 96, 112), (24, 68, 86)), ((226, 255, 248), (104, 226, 208), (42, 142, 142)), ((220, 255, 250), (98, 232, 216), (36, 140, 150))),
}

LEFT, RIGHT, FLOOR = 4, 43, 45
RIM = 28  # first row of the chest's front, under the lid
BANDS = (10, 34)  # where the two metal bands start; each is 4 wide


def rect(img, x0, y0, x1, y1, color):
    for y in range(max(y0, 0), min(y1, HEIGHT - 1) + 1):
        for x in range(x0, x1 + 1):
            img.putpixel((x, y), (*color, 255))


def plate(img, x0, y0, x1, y1, metal):
    """A metal piece lit from the upper left, with an outline around it."""
    rect(img, x0 - 1, y0, x1 + 1, y1, OUTLINE)
    rect(img, x0, y0, x1, y1, metal[1])
    rect(img, x0, y0, x0, y1, metal[0])
    rect(img, x1, y0, x1, y1, metal[2])


def draw_front(img, body, metal):
    rect(img, LEFT - 1, RIM, RIGHT + 1, FLOOR + 1, OUTLINE)
    rect(img, LEFT, RIM + 1, RIGHT, FLOOR, body[0])
    for y in (RIM + 8, RIM + 13):
        rect(img, LEFT, y, RIGHT, y, body[1])
    rect(img, LEFT, FLOOR - 1, RIGHT, FLOOR, body[1])
    for x in BANDS:
        plate(img, x, RIM + 1, x + 3, FLOOR, metal)
    for x in (LEFT, RIGHT - 2):
        plate(img, x, RIM + 1, x + 2, FLOOR, metal)
    rect(img, LEFT, RIM + 1, RIGHT, RIM + 1, metal[0])
    rect(img, LEFT, RIM + 2, RIGHT, RIM + 3, metal[1])
    rect(img, LEFT, RIM + 4, RIGHT, RIM + 4, metal[2])
    for x in BANDS:
        for y in (RIM + 7, FLOOR - 3):
            rect(img, x + 1, y, x + 2, y, metal[0])


def draw_lock(img, metal, top):
    rect(img, 19, top, 28, top + 9, OUTLINE)
    rect(img, 20, top + 1, 27, top + 8, metal[1])
    rect(img, 20, top + 1, 27, top + 1, metal[0])
    rect(img, 20, top + 1, 20, top + 8, metal[0])
    rect(img, 27, top + 2, 27, top + 8, metal[2])
    rect(img, 23, top + 3, 24, top + 6, OUTLINE)


def inset(row):
    """How far the round top of the lid steps in on its first rows."""
    return (5, 3, 2, 1, 1)[row] if row < 5 else 0


def draw_lid(img, body, metal, top, bottom):
    """The lid seen from the front; fewer rows when it leans back."""
    for y in range(top - 1, bottom + 1):
        step = inset(max(y - top, 0))
        rect(img, LEFT - 1 + step, y, RIGHT + 1 - step, y, OUTLINE)
    for y in range(top, bottom):
        step = inset(y - top)
        plank = body[1] if (y - top) % 5 == 4 else body[0]
        rect(img, LEFT + step, y, RIGHT - step, y, plank)
        for x in BANDS:
            rect(img, x - 1, y, x + 4, y, OUTLINE)
            rect(img, x, y, x + 3, y, metal[1])
            rect(img, x, y, x, y, metal[0])
            rect(img, x + 3, y, x + 3, y, metal[2])
        rect(img, LEFT + step, y, LEFT + 2 + step, y, metal[1])
        rect(img, LEFT + step, y, LEFT + step, y, metal[0])
        rect(img, RIGHT - 2 - step, y, RIGHT - step, y, metal[1])
        rect(img, RIGHT - step, y, RIGHT - step, y, metal[2])
    rect(img, LEFT + 5, top, RIGHT - 5, top, metal[0])
    rect(img, LEFT, bottom - 3, RIGHT, bottom - 3, metal[0])
    rect(img, LEFT, bottom - 2, RIGHT, bottom - 2, metal[1])
    rect(img, LEFT, bottom - 1, RIGHT, bottom - 1, metal[2])


def draw_open_lid(img, body, metal, top):
    """The inside of the lid, once it has leaned all the way back."""
    for y in range(top - 1, RIM):
        step = inset(max(y - top, 0))
        rect(img, LEFT - 1 + step, y, RIGHT + 1 - step, y, OUTLINE)
        if y < top:
            continue
        rect(img, LEFT + step, y, RIGHT - step, y, metal[1])
        rect(img, LEFT + step, y, LEFT + step, y, metal[0])
        rect(img, RIGHT - step, y, RIGHT - step, y, metal[2])
        if y > top + 2:
            deep = inset(max(y - top - 3, 0))
            rect(img, LEFT + 3 + deep, y, RIGHT - 3 - deep, y, INSIDE if y < top + 5 else body[1])
            for x in BANDS:
                rect(img, x, y, x + 3, y, metal[2])
    rect(img, LEFT + 5, top, RIGHT - 5, top, metal[0])


def draw_coin(img, x, y, coins):
    """A 6 by 5 coin lying on the heap, with a dark edge that parts it from the others."""
    light, middle, dark = coins
    rows = (" dddd ", "dllmmd", "dlmmmd", "dmmmdd", " dddd ")
    for dy, row in enumerate(rows):
        for dx, spot in enumerate(row):
            if spot != " " and LEFT + 2 < x + dx < RIGHT - 2 and y + dy <= RIM:
                img.putpixel((x + dx, y + dy), (*{"l": light, "m": middle, "d": dark}[spot], 255))


def draw_treasure(img, coins, top):
    """A heap of coins that shows over the front of the chest."""
    for row, y in enumerate(range(top, RIM, 2)):
        half = (4, 8, 12, 15)[min(row, 3)]
        for x in range(21 - half + row % 2 * 2, 22 + half, 5):
            draw_coin(img, x, y + (x + row) % 2, coins)


def draw_frame(kind, frame):
    body, metal, coins = CHESTS[kind]
    img = Image.new("RGBA", (WIDTH, HEIGHT))
    if frame == 3:
        draw_open_lid(img, body, metal, 5)
        draw_treasure(img, coins, 17)
    elif frame > 0:
        top, bottom = ((9, 24), (5, 16))[frame - 1]
        rect(img, LEFT - 1, bottom, RIGHT + 1, RIM, OUTLINE)
        rect(img, LEFT, bottom, RIGHT, RIM, INSIDE)
        if frame == 2:
            draw_treasure(img, coins, 21)
        draw_lid(img, body, metal, top, bottom)
    else:
        draw_lid(img, body, metal, 12, RIM)
    draw_front(img, body, metal)
    draw_lock(img, metal, RIM - 3 if frame == 0 else RIM + 1)
    return img


def main():
    for kind in CHESTS:
        sheet = Image.new("RGBA", (WIDTH * FRAMES, HEIGHT))
        for frame in range(FRAMES):
            sheet.paste(draw_frame(kind, frame), (WIDTH * frame, 0))
        sheet.save(ROOT / f"world/town/chests_window/art/chest_{kind}.png", optimize=True)
        closed = draw_frame(kind, 0)
        closed.crop(closed.getbbox()).save(ROOT / f"ui/art/icons/chest_{kind}.png", optimize=True)


if __name__ == "__main__":
    main()
