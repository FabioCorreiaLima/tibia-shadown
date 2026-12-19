"""Pixel-art pieces for the six stages that used to share the sand arena:
Floresta Sombria, Pântano Venenoso, Cavernas de Gelo, Ruínas Antigas,
Cripta Esquecida and Inferno do Lich.

Drawn here from simple shapes in the same style as wild_art.py and
church_art.py, so the art belongs to the project.  build_tileset.py paints
the floors and build_theme_stages.py places the props.
"""
import math
import random

from PIL import ImageDraw

from church_art import darker, glow, jitter, lighter, outline
from wild_art import _img, _shadow, paint_noise, paint_water, rock

T = 16


# ------------------------------------------------------------------ floors
def paint_forest_floor(img, rect, rng):
    """Dark soil under a forest canopy, with fallen leaves and twigs."""
    paint_noise(img, rect, [(40, 52, 34), (46, 58, 38), (36, 46, 30), (52, 60, 40)], rng, 4, 4)
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    for _ in range(4):
        x, y = rng.randint(x0, x1 - 3), rng.randint(y0, y1 - 3)
        col = rng.choice([(110, 78, 40), (128, 92, 44), (86, 104, 50), (140, 70, 36)])
        d.rectangle((x, y, x + 1, y), fill=col + (255,))
    if rng.random() < 0.4:
        x, y = rng.randint(x0 + 1, x1 - 7), rng.randint(y0 + 2, y1 - 2)
        d.line((x, y, x + rng.randint(3, 6), y + rng.choice((-1, 0, 1))), fill=(78, 58, 38, 255))


def paint_puddle(img, rect, rng, floor_painter, water=(52, 70, 84)):
    """The floor with a shallow rain puddle in the middle."""
    floor_painter(img, rect, rng)
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    ox, oy = rng.randint(-1, 1), rng.randint(-1, 1)
    d.ellipse((x0 + 2 + ox, y0 + 4 + oy, x1 - 3 + ox, y1 - 4 + oy), fill=darker(water + (255,), 0.8))
    d.ellipse((x0 + 3 + ox, y0 + 5 + oy, x1 - 4 + ox, y1 - 5 + oy), fill=water + (255,))
    d.line((x0 + 5 + ox, y0 + 6 + oy, x0 + 9 + ox, y0 + 6 + oy), fill=lighter(water + (255,), 1.6))


def paint_bog(img, rect, rng):
    """Soft olive mud with green scum."""
    paint_noise(img, rect, [(64, 70, 40), (58, 64, 36), (70, 76, 44), (54, 60, 34)], rng, 4, 4)
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    for _ in range(3):
        x, y = rng.randint(x0, x1 - 2), rng.randint(y0, y1 - 2)
        d.point((x, y), fill=(110, 140, 52, 255))
    if rng.random() < 0.35:
        x, y = rng.randint(x0 + 2, x1 - 6), rng.randint(y0 + 2, y1 - 4)
        d.ellipse((x, y, x + 3, y + 2), fill=(40, 44, 26, 255))


def paint_swamp_water(img, rect, rng):
    paint_water(img, rect, rng, (46, 78, 44), (110, 160, 70))
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    if rng.random() < 0.45:
        x, y = rng.randint(x0 + 2, x1 - 5), rng.randint(y0 + 2, y1 - 5)
        d.ellipse((x, y, x + 3, y + 3), outline=(160, 220, 90, 255))
    if rng.random() < 0.3:
        x, y = rng.randint(x0 + 1, x1 - 7), rng.randint(y0 + 1, y1 - 5)
        d.ellipse((x, y, x + 6, y + 4), fill=(60, 120, 50, 255))
        d.line((x + 3, y + 2, x + 6, y + 2), fill=(46, 78, 44, 255))


def paint_snow(img, rect, rng):
    paint_noise(img, rect, [(226, 234, 244), (234, 240, 250), (218, 228, 240), (240, 246, 252)], rng, 4, 3)
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    for _ in range(2):
        d.point((rng.randint(x0, x1 - 1), rng.randint(y0, y1 - 1)), fill=(180, 198, 222, 255))
    if rng.random() < 0.5:
        d.point((rng.randint(x0, x1 - 1), rng.randint(y0, y1 - 1)), fill=(255, 255, 255, 255))


def paint_ice(img, rect, rng):
    paint_noise(img, rect, [(168, 214, 236), (176, 220, 240), (160, 206, 230)], rng, 4, 3)
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    x, y = rng.randint(x0, x1 - 6), rng.randint(y0, y1 - 6)
    d.line((x, y, x + rng.randint(3, 7), y + rng.randint(2, 6)), fill=(230, 248, 255, 255))
    if rng.random() < 0.5:
        x, y = rng.randint(x0 + 2, x1 - 6), rng.randint(y0 + 2, y1 - 3)
        d.line((x, y, x + 4, y + 1), fill=(120, 168, 200, 255))


def paint_frozen_water(img, rect, rng):
    paint_water(img, rect, rng, (40, 84, 134), (120, 180, 226))
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    if rng.random() < 0.6:
        x, y = rng.randint(x0, x1 - 8), rng.randint(y0, y1 - 6)
        d.line((x, y, x + 3, y + 3, x + 7, y + 2), fill=(210, 236, 255, 255))


def paint_ice_wall(img, rect, rng):
    x0, y0, x1, y1 = rect
    d = ImageDraw.Draw(img)
    d.rectangle((x0, y0, x1 - 1, y1 - 1), fill=(70, 104, 140, 255))
    c = jitter(rng.choice([(120, 164, 204), (132, 176, 214), (112, 154, 196)]), rng, 6)
    d.polygon([(x0 + 1, y1 - 1), (x0 + 3, y0 + 3), (x0 + 9, y0 + 1), (x1 - 2, y0 + 5), (x1 - 1, y1 - 1)], fill=c)
    d.line((x0 + 3, y0 + 3, x0 + 9, y0 + 1), fill=lighter(c, 1.4))
    d.line((x0 + 9, y0 + 2, x0 + 7, y1 - 2), fill=darker(c, 0.78))


def paint_ruin_floor(img, rect, rng):
    """Big worn sandstone slabs with cracks and moss in the joints."""
    x0, y0, x1, y1 = rect
    d = ImageDraw.Draw(img)
    d.rectangle((x0, y0, x1 - 1, y1 - 1), fill=(92, 110, 70, 255))
    c = jitter(rng.choice([(186, 170, 134), (176, 160, 126), (196, 178, 140), (168, 154, 120)]), rng, 6)
    d.rectangle((x0 + 1, y0 + 1, x1 - 2, y1 - 2), fill=c)
    d.line((x0 + 1, y0 + 1, x1 - 2, y0 + 1), fill=lighter(c, 1.12))
    d.line((x0 + 1, y1 - 2, x1 - 2, y1 - 2), fill=darker(c, 0.84))
    if rng.random() < 0.45:
        x = rng.randint(x0 + 3, x1 - 6)
        d.line((x, y0 + 2, x + 2, y0 + 7, x + 1, y1 - 3), fill=darker(c, 0.66))
    for _ in range(2):
        if rng.random() < 0.5:
            d.point((rng.randint(x0 + 1, x1 - 2), rng.choice((y0 + 1, y1 - 2))), fill=(96, 140, 70, 255))


def paint_ruin_wall(img, rect, rng):
    x0, y0, x1, y1 = rect
    d = ImageDraw.Draw(img)
    d.rectangle((x0, y0, x1 - 1, y1 - 1), fill=(84, 72, 56, 255))
    for k, (a, b) in enumerate(((0, 7), (8, 15))):
        shift = 4 if k else 0
        for bx in range(-8 + shift, 16, 8):
            if bx + 6 < 0:
                continue
            c = jitter(rng.choice([(158, 140, 104), (148, 130, 96), (168, 150, 112)]), rng, 6)
            d.rectangle((x0 + max(0, bx), y0 + a, x0 + min(15, bx + 6), y0 + b - 1), fill=c)
            d.line((x0 + max(0, bx), y0 + a, x0 + min(15, bx + 6), y0 + a), fill=lighter(c, 1.15))
    if rng.random() < 0.5:
        x = rng.randint(x0 + 1, x1 - 4)
        d.line((x, y0, x + 1, y0 + 5, x, y0 + 9), fill=(70, 120, 60, 255), width=2)


def paint_crypt_floor(img, rect, rng):
    """Cold grey-violet slabs with old bone chips."""
    x0, y0, x1, y1 = rect
    d = ImageDraw.Draw(img)
    d.rectangle((x0, y0, x1 - 1, y1 - 1), fill=(30, 28, 38, 255))
    for (a, b) in ((0, 7), (8, 15)):
        for (l, r) in ((0, 7), (8, 15)):
            c = jitter(rng.choice([(70, 66, 82), (64, 60, 76), (76, 72, 88), (58, 56, 70)]), rng, 4)
            d.rectangle((x0 + l, y0 + a, x0 + r - 1, y0 + b - 1), fill=c)
            d.line((x0 + l, y0 + a, x0 + r - 1, y0 + a), fill=lighter(c, 1.12))
    if rng.random() < 0.3:
        x, y = rng.randint(x0 + 2, x1 - 5), rng.randint(y0 + 2, y1 - 3)
        d.line((x, y, x + 3, y), fill=(206, 198, 176, 255))
    if rng.random() < 0.3:
        x = rng.randint(x0 + 2, x1 - 4)
        d.line((x, y0 + 2, x + 2, y0 + 8), fill=(24, 22, 30, 255))


def paint_necro_floor(img, rect, rng):
    """Black-violet stone with faint green runes, for the lich's hall."""
    paint_noise(img, rect, [(38, 26, 46), (44, 30, 54), (34, 22, 40), (48, 34, 58)], rng, 4, 3)
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    d.line((x0, y1 - 1, x1 - 1, y1 - 1), fill=(24, 16, 30, 255))
    d.line((x1 - 1, y0, x1 - 1, y1 - 1), fill=(24, 16, 30, 255))
    if rng.random() < 0.35:
        cx, cy = rng.randint(x0 + 4, x1 - 5), rng.randint(y0 + 4, y1 - 5)
        col = (90, 220, 150, 255)
        shape = rng.randint(0, 2)
        if shape == 0:
            d.line((cx - 2, cy, cx + 2, cy), fill=col)
            d.line((cx, cy - 2, cx, cy + 2), fill=col)
        elif shape == 1:
            d.polygon([(cx, cy - 2), (cx + 2, cy + 2), (cx - 2, cy + 2)], outline=col)
        else:
            d.ellipse((cx - 2, cy - 2, cx + 2, cy + 2), outline=col)


def paint_soul_fire(img, rect, rng):
    """A crack of ghostly green fire."""
    paint_noise(img, rect, [(20, 30, 30), (24, 36, 34), (18, 26, 28)], rng, 4, 3)
    d = ImageDraw.Draw(img)
    for _ in range(3):
        x, y = rng.randint(0, 12), rng.randint(0, 12)
        h = rng.randint(3, 6)
        d.line((x, y + h, x + 1, y, x + 3, y + h - 1), fill=(70, 220 + rng.randint(0, 35), 150, 255), width=1)
        d.point((x + 1, y + 1), fill=(210, 255, 230, 255))


# ------------------------------------------------------------------ props
def dark_tree(seed=61, leaves=((34, 70, 44), (28, 60, 38), (42, 82, 52))):
    """A tall, dense forest tree with a dark crown."""
    img, d = _img(56, 84)
    rng = random.Random(seed)
    _shadow(d, 28, 81, 16, 4)
    bark = (70, 50, 36, 255)
    d.polygon([(23, 81), (25, 46), (31, 46), (33, 81)], fill=bark)
    d.line((31, 48, 32, 80), fill=darker(bark, 0.7), width=2)
    d.line((23, 80, 18, 82), fill=bark, width=2)
    d.line((33, 80, 38, 82), fill=bark, width=2)
    blobs = [(28, 22, 20), (16, 34, 14), (40, 34, 14), (28, 40, 16), (20, 16, 11), (37, 16, 11)]
    for cx, cy, r in blobs:
        r += rng.randint(-1, 1)
        c = rng.choice(leaves) + (255,)
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=c)
    for _ in range(18):
        x, y = rng.randint(10, 46), rng.randint(6, 48)
        if img.getpixel((x, y))[3]:
            d.point((x, y), fill=lighter(leaves[2] + (255,), 1.35))
    for _ in range(10):
        x, y = rng.randint(10, 46), rng.randint(20, 52)
        if img.getpixel((x, y))[3]:
            d.point((x, y), fill=darker(leaves[1] + (255,), 0.7))
    return outline(img, (14, 24, 16, 255))


def bush(seed=63):
    img, d = _img(32, 22)
    rng = random.Random(seed)
    _shadow(d, 16, 20, 12, 2)
    for cx, cy, r in ((10, 13, 7), (21, 12, 8), (16, 8, 7)):
        c = rng.choice([(40, 84, 48), (34, 74, 42), (48, 96, 54)]) + (255,)
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=c)
    for _ in range(5):
        x, y = rng.randint(6, 26), rng.randint(4, 17)
        if img.getpixel((x, y))[3]:
            d.point((x, y), fill=(200, 60, 70, 255) if rng.random() < 0.4 else (90, 150, 80, 255))
    return outline(img, (14, 28, 16, 255))


def swamp_tree(seed=65):
    """A drowned grey tree with hanging moss."""
    img, d = _img(50, 70)
    rng = random.Random(seed)
    _shadow(d, 25, 67, 14)
    bark = (88, 92, 80, 255)
    d.polygon([(20, 67), (22, 30), (28, 30), (30, 67)], fill=bark)
    d.line((28, 32, 29, 66), fill=darker(bark, 0.7), width=2)
    for side, y in ((-1, 34), (1, 28), (-1, 22), (1, 40)):
        x1 = 25 + side * rng.randint(13, 19)
        y1 = y - rng.randint(8, 14)
        d.line((25, y, x1, y1), fill=bark, width=3)
        d.line((x1, y1, x1 + side * 5, y1 - 3), fill=bark, width=2)
        for k in range(3):
            mx = 25 + (x1 - 25) * (0.4 + 0.25 * k)
            my = y + (y1 - y) * (0.4 + 0.25 * k)
            d.line((mx, my, mx + rng.randint(-1, 1), my + rng.randint(6, 12)), fill=(96, 130, 70, 255))
    return outline(img, (30, 34, 28, 255))


def reeds(seed=67):
    img, d = _img(26, 30)
    rng = random.Random(seed)
    for k in range(7):
        x = 4 + k * 3 + rng.randint(-1, 1)
        top = rng.randint(4, 14)
        lean = rng.randint(-3, 3)
        d.line((x, 29, x + lean, top), fill=rng.choice([(96, 130, 60), (80, 116, 52), (112, 140, 66)]) + (255,))
        if rng.random() < 0.5:
            d.ellipse((x + lean - 1, top, x + lean + 1, top + 5), fill=(110, 76, 44, 255))
    return outline(img, (30, 40, 20, 255))


def toxic_bubbles(seed=69):
    img, d = _img(28, 14)
    rng = random.Random(seed)
    d.ellipse((1, 6, 27, 13), fill=(70, 110, 40, 255))
    d.ellipse((3, 7, 25, 12), fill=(110, 170, 50, 255))
    for _ in range(5):
        x, y, r = rng.randint(5, 21), rng.randint(3, 9), rng.randint(1, 3)
        d.ellipse((x - r, y - r, x + r, y + r), fill=(170, 240, 90, 255), outline=(220, 255, 160, 255))
    img = outline(img, (36, 52, 22, 255))
    glow(img, (14, 8), 10, (150, 255, 90, 90))
    return img


def snow_pine(seed=71):
    img, d = _img(44, 70)
    rng = random.Random(seed)
    _shadow(d, 22, 67, 12)
    d.rectangle((19, 56, 25, 67), fill=(84, 60, 44, 255))
    green, snow = (40, 86, 70, 255), (236, 244, 252, 255)
    for k, (w, y) in enumerate(((20, 58), (16, 44), (12, 31), (8, 19))):
        top = y - 16
        d.polygon([(22 - w, y), (22, top), (22 + w, y)], fill=green)
        d.polygon([(22 - w + 3, y - 2), (22, top + 2), (22 + w - 3, y - 2), (22 + w - 6, y - 5), (22, top + 6), (22 - w + 6, y - 5)], fill=snow)
        d.line((22, top, 22 + w, y), fill=darker(green, 0.7))
    for _ in range(6):
        d.point((rng.randint(8, 36), rng.randint(10, 56)), fill=(255, 255, 255, 255))
    return outline(img, (20, 40, 40, 255))


def ice_block(seed=73):
    img, d = _img(34, 34)
    _shadow(d, 17, 31, 14)
    c = (170, 220, 246, 255)
    d.polygon([(3, 30), (3, 10), (14, 4), (31, 8), (31, 28), (20, 32)], fill=c)
    d.polygon([(20, 12), (31, 8), (31, 28), (20, 32)], fill=darker(c, 0.8))
    d.polygon([(3, 10), (14, 4), (31, 8), (20, 12)], fill=lighter(c, 1.12))
    d.line((6, 13, 9, 24), fill=(250, 254, 255, 255))
    d.line((24, 14, 26, 18), fill=(250, 254, 255, 255))
    img = outline(img, (40, 70, 100, 255))
    glow(img, (17, 18), 13, (170, 230, 255, 70))
    return img


def snow_rock(seed=75):
    img = rock((112, 118, 132), 36, 26, seed)
    d = ImageDraw.Draw(img)
    d.polygon([(6, 12), (12, 5), (22, 3), (30, 9), (28, 12), (18, 9), (10, 13)], fill=(240, 246, 252, 255))
    return outline(img, (40, 46, 60, 255))


def ruin_column(seed=77, height=56):
    """A broken sandstone column wrapped in vines."""
    img, d = _img(30, height + 12)
    rng = random.Random(seed)
    base_y = height + 10
    _shadow(d, 15, base_y, 12)
    stone = (190, 174, 136, 255)
    d.rectangle((3, base_y - 7, 26, base_y - 1), fill=darker(stone, 0.9))
    top = rng.randint(8, 22)
    d.rectangle((7, top, 22, base_y - 7), fill=stone)
    d.polygon([(7, top), (10, top - 4), (14, top + 1), (18, top - 5), (22, top)], fill=stone)
    for x in (10, 14, 18):
        d.line((x, top + 2, x, base_y - 8), fill=darker(stone, 0.82))
    d.line((7, top, 7, base_y - 7), fill=lighter(stone, 1.12))
    for k in range(3):
        y = top + 6 + k * 12
        d.line((7, y, 22, y + 5), fill=(72, 128, 60, 255), width=2)
        d.point((11, y + 2), fill=(120, 180, 80, 255))
    return outline(img, (60, 50, 36, 255))


def gravestone(seed=79, cross=False):
    img, d = _img(22, 32)
    _shadow(d, 11, 30, 9)
    c = (120, 116, 132, 255)
    if cross:
        d.rectangle((9, 4, 13, 29), fill=c)
        d.rectangle((3, 10, 19, 14), fill=c)
        d.line((9, 4, 9, 29), fill=lighter(c, 1.2))
    else:
        d.rectangle((3, 12, 19, 29), fill=c)
        d.pieslice((3, 3, 19, 21), 180, 360, fill=c)
        d.line((6, 14, 16, 14), fill=darker(c, 0.7))
        d.line((6, 18, 14, 18), fill=darker(c, 0.7))
        d.line((4, 12, 4, 28), fill=lighter(c, 1.2))
    d.rectangle((1, 27, 21, 30), fill=(70, 80, 56, 255))
    return outline(img, (26, 24, 34, 255))


def skull_pile(seed=81):
    img, d = _img(30, 20)
    rng = random.Random(seed)
    _shadow(d, 15, 18, 12, 2)
    bone = (226, 218, 196, 255)
    for cx, cy in ((9, 13), (20, 13), (15, 7)):
        d.ellipse((cx - 5, cy - 5, cx + 5, cy + 4), fill=bone)
        d.point((cx - 2, cy - 1), fill=(40, 30, 30, 255))
        d.point((cx + 2, cy - 1), fill=(40, 30, 30, 255))
        d.line((cx - 1, cy + 2, cx + 1, cy + 2), fill=darker(bone, 0.6))
    for _ in range(3):
        x = rng.randint(3, 24)
        d.line((x, 17, x + 5, 15), fill=bone, width=2)
    return outline(img, (70, 60, 50, 255))


def candles(seed=83, flame=(255, 200, 90)):
    img, d = _img(22, 22)
    rng = random.Random(seed)
    d.ellipse((2, 16, 20, 21), fill=(200, 190, 170, 255))
    for x, h in ((5, 9), (10, 13), (15, 7), (18, 10)):
        h += rng.randint(-1, 1)
        d.rectangle((x - 1, 18 - h, x + 1, 18), fill=(236, 228, 206, 255))
        d.ellipse((x - 1, 18 - h - 4, x + 1, 18 - h - 1), fill=flame + (255,))
    img = outline(img, (60, 50, 40, 255))
    glow(img, (11, 6), 9, flame + (120,))
    return img


def soul_brazier():
    img, d = _img(24, 34)
    _shadow(d, 12, 32, 9)
    iron = (64, 60, 72, 255)
    d.polygon([(4, 16), (20, 16), (16, 24), (8, 24)], fill=iron)
    d.rectangle((10, 24, 14, 30), fill=iron)
    d.rectangle((6, 29, 18, 31), fill=iron)
    d.polygon([(6, 16), (9, 6), (12, 11), (14, 2), (17, 10), (18, 16)], fill=(80, 230, 160, 255))
    d.polygon([(9, 16), (12, 8), (15, 16)], fill=(200, 255, 230, 255))
    img = outline(img, (20, 30, 30, 255))
    glow(img, (12, 10), 12, (90, 255, 170, 140))
    return img


def necro_obelisk():
    img, d = _img(26, 66)
    _shadow(d, 13, 63, 10)
    c = (52, 36, 66, 255)
    d.rectangle((3, 56, 23, 63), fill=darker(c, 0.85))
    d.polygon([(6, 56), (8, 12), (13, 4), (18, 12), (20, 56)], fill=c)
    d.polygon([(13, 4), (18, 12), (20, 56), (13, 56)], fill=darker(c, 0.72))
    for y in (18, 30, 42):
        d.ellipse((11, y, 15, y + 4), fill=(110, 255, 170, 255))
    img = outline(img, (16, 10, 22, 255))
    glow(img, (13, 30), 14, (120, 255, 180, 110))
    return img


def bone_spikes(seed=85):
    img, d = _img(34, 30)
    rng = random.Random(seed)
    _shadow(d, 17, 28, 13)
    bone = (220, 212, 190, 255)
    for x in (6, 12, 18, 24, 29):
        top = rng.randint(3, 14)
        d.polygon([(x - 3, 28), (x, top), (x + 3, 28)], fill=bone)
        d.line((x, top, x + 3, 28), fill=darker(bone, 0.72))
    d.ellipse((2, 24, 32, 29), fill=(54, 40, 60, 255))
    return outline(img, (50, 40, 50, 255))


def vine_rock(seed=87):
    img = rock((132, 124, 100), 36, 26, seed)
    d = ImageDraw.Draw(img)
    rng = random.Random(seed)
    for _ in range(3):
        x = rng.randint(8, 26)
        d.line((x, 6, x + rng.randint(-3, 3), 20), fill=(70, 128, 58, 255), width=2)
    return outline(img, (40, 40, 30, 255))
