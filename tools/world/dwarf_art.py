"""Pixel-art pieces for the dwarf fortress: carved halls, forges, treasure
and feast.  Drawn here from simple shapes, like wild_art.py; the terrains go
through build_tileset.py and the objects through build_wild_stages.py.
"""
import random

from PIL import Image, ImageDraw

from church_art import darker, glow, jitter, lighter, outline

STONE, STONE_D, STONE_L = (112, 114, 128, 255), (74, 76, 92, 255), (156, 160, 176, 255)
SHADE = (46, 46, 60, 255)
GOLD, GOLD_D, GOLD_L = (222, 172, 62, 255), (150, 104, 34, 255), (255, 224, 128, 255)
WOOD, WOOD_D, WOOD_L = (124, 82, 48, 255), (80, 52, 32, 255), (162, 114, 70, 255)
STEEL, STEEL_D, STEEL_L = (150, 156, 172, 255), (96, 100, 118, 255), (216, 222, 234, 255)
RED, RED_D = (156, 40, 38, 255), (104, 24, 30, 255)
RUNE = (110, 210, 255, 255)


def _img(w, h, shadow=None):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if shadow:
        d.ellipse((w // 2 - shadow, h - 7, w // 2 + shadow, h - 1), fill=(0, 0, 0, 70))
    return img, d


def _block(d, box, colour=STONE):
    """A cut stone: light on the top and left, dark on the bottom and right."""
    x0, y0, x1, y1 = box
    d.rectangle(box, fill=colour)
    d.line((x0, y0, x1, y0), fill=lighter(colour, 1.35))
    d.line((x0, y0, x0, y1), fill=lighter(colour, 1.18))
    d.line((x0, y1, x1, y1), fill=darker(colour, 0.62))
    d.line((x1, y0, x1, y1), fill=darker(colour, 0.72))


def _rune(d, x, y, kind, colour=GOLD):
    """An angular letter, 5 wide and 7 high."""
    strokes = (((0, 0, 0, 6), (0, 0, 4, 3), (4, 3, 0, 6)), ((2, 0, 2, 6), (0, 2, 2, 0), (4, 2, 2, 0)),
               ((0, 0, 4, 6), (4, 0, 0, 6)), ((0, 0, 0, 6), (4, 0, 4, 6), (0, 2, 4, 4)))
    for x0, y0, x1, y1 in strokes[kind % len(strokes)]:
        d.line((x + x0, y + y0, x + x1, y + y1), fill=colour)


# ------------------------------------------------------------------ terrains, one 16 px tile
def paint_hall(img, rect, rng):
    """Big cut slabs with chamfered corners."""
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    d.rectangle((x0, y0, x1 - 1, y1 - 1), fill=(56, 57, 70, 255))
    c = jitter(rng.choice([(88, 90, 104), (94, 96, 110), (83, 85, 99)]), rng, 3)
    d.polygon([(x0 + 3, y0 + 1), (x1 - 3, y0 + 1), (x1 - 1, y0 + 3), (x1 - 1, y1 - 3), (x1 - 3, y1 - 1),
               (x0 + 3, y1 - 1), (x0 + 1, y1 - 3), (x0 + 1, y0 + 3)], fill=c)
    d.line((x0 + 3, y0 + 1, x1 - 3, y0 + 1), fill=lighter(c, 1.14))
    d.line((x0 + 3, y1 - 1, x1 - 3, y1 - 1), fill=darker(c, 0.82))
    if rng.random() < 0.35:
        x, y = x0 + rng.randint(4, 9), y0 + rng.randint(5, 9)
        d.line((x, y, x + 2, y + 2, x + 1, y + 4), fill=darker(c, 0.78))


def paint_road(img, rect, rng):
    """The way of the kings: dark slabs with a golden diamond."""
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    d.rectangle((x0, y0, x1 - 1, y1 - 1), fill=(40, 40, 54, 255))
    c = jitter((62, 62, 80), rng, 3)
    d.rectangle((x0 + 1, y0 + 1, x1 - 1, y1 - 1), fill=c)
    d.line((x0 + 1, y0 + 1, x1 - 1, y0 + 1), fill=lighter(c, 1.2))
    d.polygon([(x0 + 8, y0 + 4), (x0 + 12, y0 + 8), (x0 + 8, y0 + 12), (x0 + 4, y0 + 8)], outline=(158, 116, 48, 255))
    d.point((x0 + 8, y0 + 8), fill=(206, 160, 70, 255))


def paint_rampart(img, rect, rng):
    """The top of the walls: long dark blocks."""
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    d.rectangle((x0, y0, x1 - 1, y1 - 1), fill=(24, 24, 34, 255))
    for row in range(2):
        c = jitter((44, 45, 60), rng, 3)
        top = y0 + row * 8
        cut = x0 + (4 if row else 12)
        d.rectangle((x0, top + 1, x1 - 1, top + 7), fill=c)
        d.line((x0, top + 1, x1 - 1, top + 1), fill=lighter(c, 1.18))
        d.line((cut, top + 1, cut, top + 7), fill=(24, 24, 34, 255))


def paint_frieze(img, rect, rng):
    """The side of a wall that shows: stone with a golden band."""
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    c = jitter((98, 100, 116), rng, 3)
    d.rectangle((x0, y0, x1 - 1, y1 - 1), fill=c)
    d.line((x0, y0, x1 - 1, y0), fill=lighter(c, 1.35))
    d.rectangle((x0, y0 + 3, x1 - 1, y0 + 9), fill=(58, 58, 74, 255))
    for x in range(x0, x1, 8):
        d.line((x, y0 + 8, x + 3, y0 + 4), fill=(206, 158, 62, 255))
        d.line((x + 4, y0 + 4, x + 7, y0 + 8), fill=(206, 158, 62, 255))
    d.line((x0, y1 - 4, x1 - 1, y1 - 4), fill=darker(c, 0.75))
    d.rectangle((x0, y1 - 2, x1 - 1, y1 - 1), fill=(30, 30, 42, 255))


# ------------------------------------------------------------------ the halls
def column():
    img, d = _img(40, 92, 18)
    _block(d, (3, 76, 36, 88), STONE_D)
    _block(d, (6, 70, 33, 77))
    _block(d, (10, 18, 29, 70))
    d.rectangle((22, 19, 28, 69), fill=darker(STONE, 0.82))
    for y in (24, 62):
        d.rectangle((9, y, 30, y + 4), fill=GOLD)
        d.line((9, y, 30, y), fill=GOLD_L)
        d.line((9, y + 4, 30, y + 4), fill=GOLD_D)
    for k, y in enumerate((33, 43, 53)):
        _rune(d, 15, y, k)
    _block(d, (6, 10, 33, 18))
    _block(d, (3, 3, 36, 11), STONE_L)
    return outline(img)


def king_statue():
    """An old king leaning on his hammer."""
    img, d = _img(58, 100, 27)
    _block(d, (3, 80, 54, 96), STONE_D)
    _block(d, (7, 74, 50, 81))
    for k in range(4):
        _rune(d, 12 + k * 9, 85, k)
    # legs, body, arms
    d.rectangle((17, 62, 26, 74), fill=STONE_D)
    d.rectangle((31, 62, 40, 74), fill=STONE_D)
    d.polygon([(14, 36), (43, 36), (46, 64), (11, 64)], fill=STONE)
    d.polygon([(30, 36), (43, 36), (46, 64), (30, 64)], fill=darker(STONE, 0.84))
    d.rectangle((12, 55, 45, 59), fill=STONE_D)
    d.rectangle((26, 54, 32, 60), fill=GOLD)
    d.ellipse((7, 32, 20, 46), fill=STONE_L)
    d.ellipse((37, 32, 50, 46), fill=STONE)
    d.polygon([(9, 42), (17, 44), (27, 54), (22, 57)], fill=STONE)
    d.polygon([(48, 42), (40, 44), (30, 54), (35, 57)], fill=darker(STONE, 0.84))
    # head, crown and beard
    d.rectangle((21, 18, 36, 32), fill=STONE_L)
    d.point((25, 25), fill=SHADE)
    d.point((32, 25), fill=SHADE)
    d.line((23, 23, 27, 24), fill=STONE_D)
    d.line((30, 24, 34, 23), fill=STONE_D)
    d.polygon([(19, 27), (38, 27), (36, 44), (29, 53), (21, 44)], fill=STONE_L)
    for x in (24, 28, 33):
        d.line((x, 31, x + (28 - x) // 3, 46), fill=STONE)
    d.polygon([(19, 19), (19, 9), (23, 14), (28, 6), (33, 14), (38, 9), (38, 19)], fill=GOLD)
    d.line((19, 18, 38, 18), fill=GOLD_D)
    d.point((28, 14), fill=RED)
    # hammer in front
    d.rectangle((27, 56, 30, 74), fill=STONE_D)
    _block(d, (19, 66, 38, 75), STONE_L)
    return outline(img)


def throne():
    img, d = _img(60, 84, 28)
    _block(d, (2, 72, 57, 80), STONE_D)
    _block(d, (6, 64, 53, 73))
    d.polygon([(12, 64), (12, 14), (20, 6), (29, 0), (39, 6), (47, 14), (47, 64)], fill=STONE)
    d.polygon([(30, 1), (39, 6), (47, 14), (47, 64), (30, 64)], fill=darker(STONE, 0.86))
    d.polygon([(17, 60), (17, 18), (29, 8), (42, 18), (42, 60)], fill=RED)
    d.polygon([(30, 9), (42, 18), (42, 60), (30, 60)], fill=RED_D)
    d.line((17, 60, 17, 18, 29, 8, 42, 18, 42, 60), fill=GOLD, width=2)
    d.polygon([(29, 20), (34, 26), (29, 32), (24, 26)], fill=GOLD_L, outline=GOLD_D)
    for x in (8, 43):
        _block(d, (x, 42, x + 8, 64), STONE_L)
        d.ellipse((x, 36, x + 8, 44), fill=GOLD)
        d.point((x + 3, 38), fill=GOLD_L)
    _block(d, (17, 52, 42, 60), (176, 54, 48, 255))
    return outline(img)


def banner():
    img, d = _img(26, 70, 8)
    d.rectangle((12, 4, 14, 66), fill=WOOD)
    d.line((12, 4, 12, 66), fill=WOOD_L)
    d.rectangle((3, 7, 23, 9), fill=GOLD)
    d.polygon([(4, 10), (22, 10), (22, 46), (13, 52), (4, 46)], fill=RED)
    d.polygon([(14, 10), (22, 10), (22, 46), (14, 51)], fill=RED_D)
    d.line((4, 46, 13, 52, 22, 46), fill=GOLD)
    d.rectangle((12, 22, 14, 38), fill=GOLD)     # a hammer
    d.rectangle((8, 18, 18, 24), fill=GOLD_L)
    d.line((8, 24, 18, 24), fill=GOLD_D)
    return outline(img)


def stone_brazier():
    img, d = _img(30, 48, 13)
    _block(d, (6, 36, 23, 44), STONE_D)
    _block(d, (10, 28, 19, 37))
    d.polygon([(3, 20), (26, 20), (21, 30), (8, 30)], fill=STONE)
    d.line((3, 20, 26, 20), fill=GOLD_L)
    d.line((3, 21, 26, 21), fill=GOLD)
    d.polygon([(5, 20), (8, 8), (12, 14), (15, 2), (18, 13), (22, 7), (24, 20)], fill=(240, 104, 34, 255))
    d.polygon([(9, 20), (12, 13), (15, 8), (18, 14), (20, 20)], fill=(255, 214, 110, 255))
    img = outline(img)
    glow(img, (15, 12), 14, (255, 150, 60, 120))
    return img


def rune_stone():
    img, d = _img(30, 54, 13)
    d.polygon([(5, 50), (4, 14), (11, 4), (20, 3), (25, 13), (25, 50)], fill=STONE)
    d.polygon([(17, 4), (20, 3), (25, 13), (25, 50), (18, 50)], fill=darker(STONE, 0.8))
    d.line((4, 14, 11, 4, 20, 3), fill=STONE_L)
    for k, y in enumerate((11, 22, 33)):
        _rune(d, 12, y, k + 1, RUNE)
    d.rectangle((3, 45, 26, 50), fill=STONE_D)
    img = outline(img)
    glow(img, (14, 25), 15, (110, 210, 255, 110))
    return img


# ------------------------------------------------------------------ the forges
def furnace():
    img, d = _img(68, 84, 32)
    _block(d, (24, 2, 43, 24), STONE_D)          # the chimney
    d.rectangle((22, 6, 45, 10), fill=GOLD)
    d.line((22, 6, 45, 6), fill=GOLD_L)
    d.polygon([(12, 24), (55, 24), (63, 42), (4, 42)], fill=STONE)
    d.line((12, 24, 55, 24), fill=STONE_L)
    for row in range(5):
        for x in range(4 - (row % 2) * 6, 62, 12):
            _block(d, (max(4, x), 42 + row * 7, min(63, x + 11), 48 + row * 7), STONE if (row + x) % 3 else STONE_D)
    d.pieslice((16, 40, 51, 90), 180, 360, fill=SHADE)
    d.pieslice((20, 45, 47, 88), 180, 360, fill=(212, 70, 24, 255))
    d.polygon([(22, 77), (26, 58), (30, 66), (34, 50), (38, 65), (42, 57), (45, 77)], fill=(250, 150, 44, 255))
    d.polygon([(27, 77), (31, 67), (34, 60), (38, 68), (41, 77)], fill=(255, 232, 150, 255))
    d.rectangle((14, 77, 53, 80), fill=STONE_D)
    for x in (22, 29, 36, 43):
        d.line((x, 66, x, 77), fill=(60, 44, 44, 255))
    img = outline(img)
    glow(img, (34, 64), 22, (255, 140, 50, 120))
    return img


def weapon_rack():
    img, d = _img(50, 46, 22)
    for x in (4, 42):
        d.rectangle((x, 8, x + 3, 42), fill=WOOD)
        d.line((x, 8, x, 42), fill=WOOD_L)
    for y in (16, 32):
        d.rectangle((3, y, 46, y + 3), fill=WOOD)
        d.line((3, y + 3, 46, y + 3), fill=WOOD_D)
    for x in (12, 36):                            # axes
        d.rectangle((x, 6, x + 1, 40), fill=WOOD_D)
        d.polygon([(x + 1, 6), (x + 7, 3), (x + 7, 16), (x + 1, 13)], fill=STEEL)
        d.polygon([(x, 6), (x - 5, 4), (x - 5, 15), (x, 13)], fill=STEEL_D)
        d.line((x + 7, 3, x + 7, 16), fill=STEEL_L)
    d.rectangle((24, 8, 26, 40), fill=WOOD_D)     # a hammer
    _block(d, (19, 3, 31, 11), STEEL)
    return outline(img)


# ------------------------------------------------------------------ treasure and feast
def gold_pile(seed=91, gems=False):
    rng = random.Random(seed)
    img, d = _img(48, 32, 22)
    d.polygon([(3, 27), (12, 16), (22, 7), (28, 6), (38, 15), (45, 27)], fill=GOLD_D)
    for _ in range(90):
        x = rng.randint(4, 42)
        top = 7 + abs(x - 25) * 0.9
        y = rng.randint(int(min(top, 25)), 26)
        d.ellipse((x, y, x + 3, y + 2), fill=rng.choice([GOLD, GOLD, GOLD_L, (236, 190, 84, 255)]))
        d.point((x + 3, y + 2), fill=GOLD_D)
    if gems:
        for x, y, c in ((14, 17, (232, 62, 76)), (26, 10, (84, 190, 255)), (34, 19, (96, 222, 130)), (22, 21, (190, 110, 255))):
            c += (255,)
            d.polygon([(x, y - 3), (x + 3, y), (x, y + 4), (x - 3, y)], fill=c)
            d.line((x, y - 3, x - 3, y), fill=lighter(c, 1.5))
    else:
        d.polygon([(20, 8), (31, 8), (29, 14), (22, 14)], fill=GOLD_L)  # a cup
        d.rectangle((25, 14, 26, 17), fill=GOLD_D)
    return outline(img)


def _keg(d, x, y, r=9):
    d.ellipse((x - r, y - r, x + r, y + r), fill=WOOD_D)
    d.ellipse((x - r + 2, y - r + 2, x + r - 2, y + r - 2), fill=WOOD)
    for k in (-3, 0, 3):
        d.line((x + k, y - r + 3, x + k, y + r - 3), fill=WOOD_D)
    d.arc((x - r, y - r, x + r, y + r), 0, 360, fill=STEEL_D, width=2)
    d.rectangle((x - 1, y + 3, x + 1, y + 5), fill=GOLD)


def ale_kegs():
    img, d = _img(56, 46, 26)
    for x, y in ((14, 32), (41, 32), (28, 14)):
        _keg(d, x, y, 11)
    d.rectangle((2, 41, 54, 43), fill=WOOD_D)
    return outline(img)


def feast_table():
    img, d = _img(76, 40, 34)
    for x in (8, 63):
        d.rectangle((x, 24, x + 4, 36), fill=WOOD_D)
    d.rectangle((3, 10, 72, 25), fill=WOOD)
    for y in (14, 19):
        d.line((3, y, 72, y), fill=WOOD_D)
    d.line((3, 10, 72, 10), fill=WOOD_L)
    d.rectangle((3, 25, 72, 28), fill=WOOD_D)
    for x in (12, 40, 60):                        # mugs with foam
        d.rectangle((x, 9, x + 5, 16), fill=STEEL_D)
        d.rectangle((x, 7, x + 5, 9), fill=(250, 244, 224, 255))
        d.line((x + 7, 10, x + 7, 14), fill=STEEL_D)
    d.ellipse((22, 11, 35, 19), fill=STEEL_L)     # a roast
    d.ellipse((24, 7, 33, 16), fill=(170, 96, 48, 255))
    d.line((26, 9, 29, 8), fill=(220, 150, 90, 255))
    d.rectangle((50, 13, 55, 18), fill=(224, 184, 92, 255))
    d.point((52, 15), fill=(160, 120, 50, 255))
    return outline(img)
