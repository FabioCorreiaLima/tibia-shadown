"""Pixel-art pieces for the orc camp: palisades, hide tents, fires and trophies.

Drawn here from simple shapes, like dwarf_art.py; the terrains go through
build_tileset.py and the objects through build_wild_stages.py.
"""
from PIL import Image, ImageDraw

from church_art import darker, glow, jitter, lighter, outline

WOOD, WOOD_D, WOOD_L = (126, 84, 50, 255), (82, 52, 34, 255), (166, 118, 74, 255)
HIDE, HIDE_D, HIDE_L = (158, 116, 76, 255), (112, 78, 52, 255), (194, 152, 104, 255)
BONE, BONE_D = (232, 222, 194, 255), (176, 160, 128, 255)
RED, RED_D = (168, 44, 36, 255), (112, 26, 28, 255)
IRON, IRON_D, IRON_L = (104, 108, 118, 255), (66, 68, 80, 255), (158, 162, 174, 255)
ROPE = (204, 172, 112, 255)
HOLLOW = (34, 24, 24, 255)
FLAME, FLAME_L = (240, 104, 34, 255), (255, 216, 112, 255)


def _img(w, h, shadow):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse((w // 2 - shadow, h - 7, w // 2 + shadow, h - 1), fill=(0, 0, 0, 70))
    return img, d


def _pole(d, x, y0, y1, width=3):
    d.rectangle((x, y0, x + width - 1, y1), fill=WOOD)
    d.line((x, y0, x, y1), fill=WOOD_L)
    d.line((x + width - 1, y0, x + width - 1, y1), fill=WOOD_D)


def _skull(d, x, y):
    """A skull 9 wide and 9 high, with tusks."""
    d.ellipse((x, y, x + 8, y + 6), fill=BONE)
    d.rectangle((x + 2, y + 5, x + 6, y + 8), fill=BONE_D)
    for eye in (x + 2, x + 5):
        d.rectangle((eye, y + 3, eye + 1, y + 4), fill=HOLLOW)
    d.point((x + 4, y + 6), fill=HOLLOW)
    d.line((x + 1, y + 8, x + 1, y + 6), fill=BONE)
    d.line((x + 7, y + 8, x + 7, y + 6), fill=BONE)


def _flames(d, x, base, width, height):
    """A fire whose foot is centred on (x, base)."""
    half = width // 2
    d.polygon([(x - half, base), (x - half + 1, base - height * 0.5), (x - half * 0.4, base - height * 0.4), (x, base - height),
               (x + half * 0.45, base - height * 0.45), (x + half - 1, base - height * 0.65), (x + half, base)], fill=FLAME)
    d.polygon([(x - half * 0.5, base), (x - half * 0.2, base - height * 0.3), (x + 1, base - height * 0.6),
               (x + half * 0.5, base)], fill=FLAME_L)


# ------------------------------------------------------------------ terrains, one 16 px tile
def paint_camp_dirt(img, rect, rng):
    """Earth trodden by many feet."""
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    for y in range(y0, y1, 4):
        for x in range(x0, x1, 4):
            d.rectangle((x, y, x + 3, y + 3), fill=jitter(rng.choice([(122, 94, 66), (116, 89, 62), (128, 99, 70)]), rng, 3))
    for _ in range(3):
        d.point((rng.randint(x0, x1 - 1), rng.randint(y0, y1 - 1)), fill=(92, 70, 50, 255))
    roll = rng.random()
    x, y = x0 + rng.randint(3, 10), y0 + rng.randint(4, 11)
    if roll < 0.3:      # a footprint
        d.ellipse((x, y, x + 3, y + 2), fill=(100, 76, 54, 255))
    elif roll < 0.5:    # a tuft of grass that survived
        d.line((x, y, x + 1, y - 2), fill=(108, 122, 62, 255))
        d.line((x + 2, y, x + 3, y - 3), fill=(124, 138, 70, 255))


def paint_worn_grass(img, rect, rng):
    """Grass that the camp has almost trodden away."""
    d = ImageDraw.Draw(img)
    paint_camp_dirt(img, rect, rng)
    x0, y0, x1, y1 = rect
    for _ in range(20):
        x, y = rng.randint(x0, x1 - 4), rng.randint(y0 + 1, y1 - 3)
        c = jitter(rng.choice([(92, 106, 54), (84, 98, 50), (102, 114, 60)]), rng, 4)
        d.rectangle((x, y, x + rng.randint(2, 4), y + 2), fill=c)
        d.point((x + 1, y - 1), fill=lighter(c, 1.2))


def paint_palisade_top(img, rect, rng):
    """The sharpened ends of the logs, seen from above."""
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    d.rectangle((x0, y0, x1 - 1, y1 - 1), fill=HOLLOW)
    for y in (y0, y0 + 8):
        for x in (x0, x0 + 8):
            c = jitter(WOOD, rng, 6)
            d.polygon([(x + 1, y + 7), (x + 1, y + 3), (x + 3, y), (x + 6, y + 3), (x + 6, y + 7)], fill=c)
            d.line((x + 1, y + 3, x + 3, y), fill=lighter(c, 1.45))
            d.line((x + 6, y + 3, x + 6, y + 7), fill=darker(c, 0.65))


def paint_palisade(img, rect, rng):
    """The side of the palisade: logs tied with rope."""
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    d.rectangle((x0, y0, x1 - 1, y1 - 1), fill=HOLLOW)
    for x in (x0, x0 + 8):
        c = jitter(WOOD, rng, 6)
        d.rectangle((x + 1, y0, x + 6, y1 - 3), fill=c)
        d.line((x + 2, y0, x + 2, y1 - 3), fill=lighter(c, 1.3))
        d.line((x + 6, y0, x + 6, y1 - 3), fill=darker(c, 0.65))
        y = y0 + rng.randint(9, 11)
        d.point((x + 4, y), fill=darker(c, 0.55))
        d.line((x, y0 + 4, x + 7, y0 + 5), fill=ROPE)
        d.line((x, y0 + 6, x + 7, y0 + 6), fill=darker(ROPE, 0.6))


def paint_thicket(img, rect, rng):
    """The closed wood around the camp."""
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    d.rectangle((x0, y0, x1 - 1, y1 - 1), fill=(22, 36, 28, 255))
    for _ in range(9):
        x, y = rng.randint(x0 - 2, x1 - 5), rng.randint(y0 - 2, y1 - 4)
        c = jitter(rng.choice([(38, 62, 40), (46, 74, 46), (32, 52, 36)]), rng, 4)
        d.ellipse((x, y, x + 6, y + 5), fill=c)
        d.line((x + 2, y + 1, x + 4, y + 1), fill=lighter(c, 1.35))


# ------------------------------------------------------------------ where they live
def tent():
    img, d = _img(70, 62, 33)
    d.line((30, 0, 40, 12), fill=WOOD, width=2)
    d.line((40, 0, 30, 12), fill=WOOD_L, width=2)
    d.polygon([(35, 7), (66, 56), (4, 56)], fill=HIDE)
    d.polygon([(35, 7), (66, 56), (44, 56)], fill=HIDE_D)
    d.line((35, 7, 4, 56), fill=HIDE_L)
    d.polygon([(33, 24), (46, 56), (20, 56)], fill=HOLLOW)
    d.polygon([(33, 24), (20, 56), (15, 56)], fill=HIDE_L)
    d.rectangle((49, 38, 56, 45), fill=(134, 94, 62, 255))    # patches
    d.rectangle((49, 38, 56, 45), outline=ROPE)
    d.polygon([(17, 40), (21, 34), (22, 42)], fill=RED)
    _skull(d, 29, 14)
    return outline(img)


def chief_tent():
    img, d = _img(118, 98, 56)
    for x in (24, 59, 92):
        d.line((x - 5, 2 if x == 59 else 18, x + 3, 30), fill=WOOD, width=3)
        d.line((x + 6, 2 if x == 59 else 18, x - 2, 30), fill=WOOD_L, width=2)
    d.polygon([(59, 12), (88, 26), (98, 30), (112, 90), (5, 90), (20, 30), (30, 26)], fill=HIDE)
    d.polygon([(59, 12), (88, 26), (98, 30), (112, 90), (78, 90)], fill=HIDE_D)
    d.line((5, 90, 20, 30, 30, 26, 59, 12), fill=HIDE_L, width=2)
    d.polygon([(14, 54), (104, 54), (107, 66), (11, 66)], fill=RED)
    d.polygon([(74, 54), (104, 54), (107, 66), (76, 66)], fill=RED_D)
    for x in range(16, 102, 12):
        d.polygon([(x, 56), (x + 6, 56), (x + 3, 63)], fill=BONE)
    d.polygon([(58, 36), (80, 90), (37, 90)], fill=HOLLOW)
    d.polygon([(58, 36), (37, 90), (29, 90)], fill=HIDE_L)
    d.polygon([(58, 36), (80, 90), (87, 90)], fill=HIDE)
    for side in (-1, 1):                                       # great tusks at the door
        d.line([(58 + side * 30, 92), (58 + side * 34, 74), (58 + side * 28, 58), (58 + side * 18, 50)], fill=BONE_D, width=6)
        d.line([(58 + side * 30, 90), (58 + side * 33, 74), (58 + side * 27, 59), (58 + side * 18, 51)], fill=BONE, width=3)
    _skull(d, 54, 26)
    return outline(img)


def watchtower():
    img, d = _img(56, 108, 25)
    for x in (8, 44):
        _pole(d, x, 40, 102, 4)
    d.line((11, 98, 45, 58), fill=WOOD_D, width=2)
    d.line((45, 98, 11, 58), fill=WOOD, width=2)
    _pole(d, 25, 52, 102, 2)
    _pole(d, 32, 52, 102, 2)
    for y in range(56, 102, 7):
        d.line((25, y, 33, y), fill=WOOD_L)
    d.rectangle((3, 40, 52, 52), fill=WOOD)
    for x in range(3, 53, 7):
        d.polygon([(x, 40), (x + 3, 34), (x + 6, 40)], fill=WOOD)
        d.line((x, 40, x, 52), fill=WOOD_D)
    d.line((3, 41, 52, 41), fill=WOOD_L)
    d.line((3, 52, 52, 52), fill=WOOD_D)
    for x in (7, 46):
        _pole(d, x, 18, 40)
    d.polygon([(28, 2), (55, 22), (1, 22)], fill=HIDE)
    d.polygon([(28, 2), (55, 22), (34, 22)], fill=HIDE_D)
    d.line((28, 2, 1, 22), fill=HIDE_L)
    _skull(d, 24, 42)
    return outline(img)


def banner():
    img, d = _img(30, 74, 8)
    _pole(d, 14, 4, 70)
    d.line((3, 13, 27, 13), fill=WOOD_D, width=2)
    d.polygon([(4, 14), (26, 14), (25, 46), (21, 41), (18, 52), (14, 44), (10, 50), (7, 42), (4, 46)], fill=RED)
    d.polygon([(16, 14), (26, 14), (25, 46), (21, 41), (18, 52), (16, 47)], fill=RED_D)
    _skull(d, 11, 21)
    d.line((9, 38, 20, 32), fill=BONE, width=1)
    d.line((9, 32, 20, 38), fill=BONE, width=1)
    d.polygon([(12, 5), (15, 0), (18, 5)], fill=IRON_L)
    return outline(img)


# ------------------------------------------------------------------ fire and food
def campfire():
    img, d = _img(40, 36, 18)
    for x, y in ((3, 25), (9, 29), (17, 31), (25, 30), (32, 25), (30, 20), (5, 20)):
        d.ellipse((x, y - 3, x + 6, y + 2), fill=IRON)
        d.line((x + 1, y - 3, x + 4, y - 3), fill=IRON_L)
    d.line((9, 26, 30, 21), fill=WOOD, width=4)
    d.line((10, 21, 31, 27), fill=WOOD_D, width=4)
    _flames(d, 20, 25, 20, 22)
    img = outline(img)
    glow(img, (20, 17), 17, (255, 150, 60, 120))
    return img


def meat_spit():
    img, d = _img(56, 46, 25)
    for x in (6, 47):
        _pole(d, x, 16, 40)
        d.line((x - 2, 11, x + 1, 17), fill=WOOD_L, width=2)
        d.line((x + 4, 11, x + 1, 17), fill=WOOD, width=2)
    d.line((3, 16, 53, 16), fill=IRON_L, width=2)
    d.ellipse((14, 8, 41, 26), fill=(150, 80, 44, 255))
    d.ellipse((17, 9, 34, 17), fill=(192, 114, 62, 255))
    for x in (22, 28, 34):
        d.line((x, 10, x - 2, 24), fill=(110, 54, 34, 255))
    d.line((17, 40, 38, 36), fill=WOOD_D, width=3)
    d.line((18, 36, 39, 40), fill=WOOD, width=3)
    _flames(d, 28, 39, 20, 13)
    img = outline(img)
    glow(img, (28, 33), 15, (255, 150, 60, 110))
    return img


# ------------------------------------------------------------------ war
def barricade():
    img, d = _img(62, 38, 29)
    d.line((3, 26, 58, 26), fill=WOOD_D, width=5)
    d.line((3, 25, 58, 25), fill=WOOD, width=3)
    for k, x in enumerate(range(6, 56, 10)):
        tip = (x + 7, 3) if k % 2 else (x - 3, 5)
        d.line((x + (2 if k % 2 else 4), 34, *tip), fill=WOOD if k % 2 else WOOD_L, width=4)
        d.line((*tip, tip[0], tip[1] + 3), fill=ROPE, width=2)
        d.rectangle((x, 23, x + 5, 28), fill=ROPE)
    return outline(img)


def totem():
    img, d = _img(38, 86, 15)
    d.rectangle((10, 12, 27, 80), fill=WOOD)
    d.rectangle((22, 12, 27, 80), fill=WOOD_D)
    d.line((10, 12, 10, 80), fill=WOOD_L)
    for side, tip in ((10, 1), (27, 36)):                      # horns
        d.line([(side, 18), (tip, 13), (tip, 3)], fill=BONE, width=3)
    for y, paint in ((16, RED), (39, (70, 120, 70, 255)), (62, RED)):
        d.rectangle((10, y - 3, 27, y - 2), fill=paint)
        d.rectangle((12, y + 2, 16, y + 5), fill=FLAME_L)
        d.rectangle((21, y + 2, 25, y + 5), fill=FLAME_L)
        d.point((14, y + 4), fill=HOLLOW)
        d.point((23, y + 4), fill=HOLLOW)
        d.rectangle((13, y + 9, 24, y + 14), fill=HOLLOW)
        for x in (13, 22):
            d.polygon([(x, y + 14), (x + 1, y + 8), (x + 2, y + 14)], fill=BONE)
    return outline(img)


def skull_pike():
    img, d = _img(18, 50, 6)
    _pole(d, 8, 8, 46)
    _skull(d, 5, 5)
    d.line((5, 18, 13, 20), fill=ROPE)
    d.polygon([(12, 20), (17, 22), (12, 29)], fill=RED)
    return outline(img)


def war_drum():
    img, d = _img(44, 44, 20)
    d.polygon([(4, 12), (39, 12), (34, 38), (9, 38)], fill=RED)
    d.polygon([(24, 12), (39, 12), (34, 38), (24, 38)], fill=RED_D)
    for x in range(7, 32, 7):
        d.line((x, 16, x + 4, 36), fill=ROPE)
        d.line((x + 7, 16, x + 4, 36), fill=ROPE)
    d.ellipse((3, 4, 40, 19), fill=WOOD_D)
    d.ellipse((5, 5, 38, 17), fill=HIDE_L)
    d.ellipse((13, 8, 26, 13), fill=HIDE)
    d.line((22, 10, 36, 1), fill=WOOD_L, width=2)
    d.ellipse((17, 7, 23, 12), fill=BONE)
    return outline(img)


def cage():
    img, d = _img(52, 54, 24)
    d.rectangle((4, 42, 47, 48), fill=WOOD_D)
    d.rectangle((6, 12, 45, 42), fill=(40, 30, 28, 255))
    d.line((14, 40, 26, 37, 34, 40), fill=BONE_D, width=2)
    _skull(d, 28, 31)
    for x in range(5, 46, 8):
        _pole(d, x, 10, 44)
    d.rectangle((3, 7, 48, 12), fill=WOOD)
    d.line((3, 7, 48, 7), fill=WOOD_L)
    d.line((3, 42, 48, 42), fill=WOOD_L)
    d.rectangle((23, 24, 30, 31), fill=IRON)
    d.point((26, 28), fill=HOLLOW)
    return outline(img)


def throne():
    """The seat of the chief: a stump under a fur, with tusks and skulls."""
    img, d = _img(64, 74, 29)
    for side in (-1, 1):
        d.line([(32 + side * 18, 48), (32 + side * 27, 30), (32 + side * 24, 10), (32 + side * 15, 2)], fill=BONE_D, width=5)
        d.line([(32 + side * 18, 46), (32 + side * 26, 30), (32 + side * 23, 11), (32 + side * 15, 3)], fill=BONE, width=2)
    d.polygon([(17, 60), (15, 18), (24, 10), (40, 10), (49, 18), (47, 60)], fill=WOOD)
    d.polygon([(34, 10), (40, 10), (49, 18), (47, 60), (34, 60)], fill=WOOD_D)
    d.polygon([(20, 54), (20, 22), (26, 16), (38, 16), (44, 22), (44, 54)], fill=RED)
    d.polygon([(33, 16), (38, 16), (44, 22), (44, 54), (33, 54)], fill=RED_D)
    d.rectangle((9, 52, 54, 68), fill=WOOD)
    d.rectangle((38, 52, 54, 68), fill=WOOD_D)
    d.line((9, 52, 54, 52), fill=WOOD_L)
    d.polygon([(13, 50), (51, 50), (52, 57), (46, 62), (40, 57), (32, 63), (24, 57), (18, 62), (12, 57)], fill=HIDE_L)
    _skull(d, 28, 5)
    _skull(d, 5, 46)
    _skull(d, 50, 46)
    return outline(img)
