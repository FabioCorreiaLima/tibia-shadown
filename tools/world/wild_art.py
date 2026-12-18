"""Pixel-art pieces for the wild stages: desert, port, volcano, mushroom
grove and sky citadel.

Everything is drawn here from simple shapes, so the art belongs to the
project.  build_wild_stages.py uses these to paint each stage.
"""
import math
import random

from PIL import Image, ImageDraw

from church_art import darker, glow, jitter, lighter, outline

T = 16


def _img(w, h):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def _shadow(d, cx, cy, rx, ry=3):
    d.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=(0, 0, 0, 70))


# ------------------------------------------------------------------ floors
def paint_noise(img, rect, colours, rng, cell=4, amount=4):
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    for ty in range(y0, y1, cell):
        for tx in range(x0, x1, cell):
            d.rectangle((tx, ty, min(x1, tx + cell) - 1, min(y1, ty + cell) - 1), fill=jitter(rng.choice(colours), rng, amount))


def paint_sand(img, rect, rng):
    sand = [(226, 196, 132), (232, 204, 140), (218, 188, 124), (236, 210, 150)]
    paint_noise(img, rect, sand, rng, 4, 3)
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    if (x1 - x0) * (y1 - y0) < 900 and rng.random() < 0.5:  # a single tile
        y = rng.randint(y0 + 4, y1 - 4)
        d.line((x0, y, x1 - 1, y + rng.choice((-1, 0, 1))), fill=(204, 172, 112, 255))
    # wind ripples
    for _ in range((x1 - x0) * (y1 - y0) // 900):
        x, y = rng.randint(x0, x1 - 30), rng.randint(y0 + 4, y1 - 4)
        n = rng.randint(14, 30)
        pts = [(x + i, y + 2 * math.sin(i / 4.0)) for i in range(n)]
        d.line(pts, fill=(196, 164, 104, 255))
        d.line([(px, py - 1) for px, py in pts], fill=(244, 222, 168, 255))
    for _ in range((x1 - x0) * (y1 - y0) // 400):
        d.point((rng.randint(x0, x1 - 1), rng.randint(y0, y1 - 1)), fill=(170, 140, 96, 255))


def paint_water(img, rect, rng, deep=(36, 96, 168), light=(70, 140, 210)):
    paint_noise(img, rect, [deep, darker(deep + (255,), 0.92)[:3], lighter(deep + (255,), 1.06)[:3]], rng, 4, 3)
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    for _ in range(max(1, (x1 - x0) * (y1 - y0) // 500)):
        x, y = rng.randint(x0, max(x0, x1 - 10)), rng.randint(y0, y1 - 1)
        d.line((x, y, x + rng.randint(4, 9), y), fill=light + (255,))
        if rng.random() < 0.3:
            d.point((x + 2, y - 1), fill=(200, 232, 255, 255))


def paint_shore(img, rect, rng, colour=(196, 170, 112)):
    """A band of wet sand or stone around water."""
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    for ty in range(y0, y1, 3):
        for tx in range(x0, x1, 3):
            d.rectangle((tx, ty, tx + 2, ty + 2), fill=jitter(colour, rng, 6))


def paint_planks(img, rect, rng, horizontal=True):
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    woods = [(150, 104, 62), (140, 96, 56), (160, 112, 68), (132, 90, 52)]
    gap = (70, 46, 28, 255)
    d.rectangle((x0, y0, x1 - 1, y1 - 1), fill=gap)
    if horizontal:
        for y in range(y0, y1, 10):
            x = x0 - rng.randint(0, 40)
            while x < x1:
                w = rng.randint(40, 80)
                c = jitter(rng.choice(woods), rng, 5)
                a, b, e, f = max(x0, x + 1), y + 1, min(x1 - 1, x + w - 1), min(y1 - 1, y + 8)
                if e > a and f > b:
                    d.rectangle((a, b, e, f), fill=c)
                    d.line((a, b, e, b), fill=lighter(c, 1.12))
                    for nx in (a + 3, e - 3):
                        if e - a > 10:
                            d.point((nx, b + 4), fill=(60, 50, 44, 255))
                    if rng.random() < 0.3:
                        gx = rng.randint(a, max(a, e - 8))
                        d.line((gx, b + 3, gx + 6, b + 4), fill=darker(c, 0.85))
                x += w
    else:
        for x in range(x0, x1, 10):
            y = y0 - rng.randint(0, 40)
            while y < y1:
                h = rng.randint(40, 80)
                c = jitter(rng.choice(woods), rng, 5)
                a, b, e, f = x + 1, max(y0, y + 1), min(x1 - 1, x + 8), min(y1 - 1, y + h - 1)
                if e > a and f > b:
                    d.rectangle((a, b, e, f), fill=c)
                    d.line((a, b, a, f), fill=lighter(c, 1.12))
                    if f - b > 10:
                        d.point((a + 4, b + 3), fill=(60, 50, 44, 255))
                        d.point((a + 4, f - 3), fill=(60, 50, 44, 255))
                y += h


def paint_basalt(img, rect, rng):
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    rock = [(58, 50, 54), (64, 56, 60), (52, 44, 50), (70, 60, 62)]
    d.rectangle((x0, y0, x1 - 1, y1 - 1), fill=(34, 28, 32, 255))
    for ty in range(y0, y1, 14):
        off = rng.randint(0, 10)
        for tx in range(x0 - off, x1, 18):
            c = jitter(rng.choice(rock), rng, 4)
            a, b = max(x0, tx + 1), ty + 1
            e, f = min(x1 - 1, tx + 16 + rng.randint(-2, 2)), min(y1 - 1, ty + 12)
            if e > a and f > b:
                d.polygon([(a + 2, b), (e - 1, b + 1), (e, f - 2), (e - 3, f), (a, f - 1), (a, b + 3)], fill=c)
                d.line((a + 2, b, e - 1, b + 1), fill=lighter(c, 1.2))
    for _ in range((x1 - x0) * (y1 - y0) // 2500):
        x, y = rng.randint(x0, x1 - 1), rng.randint(y0, y1 - 1)
        d.point((x, y), fill=(255, 120, 40, 255))


def paint_lava(img, rect, rng):
    x0, y0, x1, y1 = rect
    paint_noise(img, rect, [(236, 92, 24), (248, 128, 32), (222, 70, 20)], rng, 4, 6)
    d = ImageDraw.Draw(img)
    for _ in range(max(2, (x1 - x0) * (y1 - y0) // 260)):
        x, y = rng.randint(x0, max(x0, x1 - 6)), rng.randint(y0, max(y0, y1 - 4))
        r = rng.randint(2, 5)
        d.ellipse((x, y, x + r * 2, y + r), fill=(255, 214, 90, 255))
    for _ in range(max(1, (x1 - x0) * (y1 - y0) // 700)):
        x, y = rng.randint(x0, max(x0, x1 - 12)), rng.randint(y0, max(y0, y1 - 6))
        d.polygon([(x, y), (x + rng.randint(6, 12), y + 1), (x + 8, y + 5), (x + 1, y + 4)], fill=(90, 34, 26, 255))
    # dark crust along the edges
    d.rectangle((x0, y0, x1 - 1, y0 + 1), fill=(60, 26, 22, 255))
    d.rectangle((x0, y1 - 2, x1 - 1, y1 - 1), fill=(60, 26, 22, 255))
    d.rectangle((x0, y0, x0 + 1, y1 - 1), fill=(60, 26, 22, 255))
    d.rectangle((x1 - 2, y0, x1 - 1, y1 - 1), fill=(60, 26, 22, 255))


def paint_moss(img, rect, rng):
    moss = [(46, 84, 58), (52, 92, 62), (40, 76, 52), (58, 98, 66)]
    paint_noise(img, rect, moss, rng, 4, 4)
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    for _ in range((x1 - x0) * (y1 - y0) // 120):
        x, y = rng.randint(x0, x1 - 2), rng.randint(y0, y1 - 2)
        d.point((x, y), fill=(82, 130, 82, 255))
    for _ in range((x1 - x0) * (y1 - y0) // 1800):
        x, y = rng.randint(x0, x1 - 2), rng.randint(y0, y1 - 2)
        col = rng.choice([(150, 230, 255), (220, 150, 255), (170, 255, 170)])
        d.point((x, y), fill=col + (255,))


def paint_path(img, rect, rng, colours=((112, 92, 70), (100, 82, 62), (122, 100, 76))):
    paint_noise(img, rect, list(colours), rng, 3, 5)


def paint_clouds(img, rect, rng):
    x0, y0, x1, y1 = rect
    paint_noise(img, rect, [(138, 182, 236), (146, 190, 240), (130, 174, 230)], rng, 6, 3)
    d = ImageDraw.Draw(img)
    for _ in range(max(4, (x1 - x0) * (y1 - y0) // 5000)):
        cx, cy = rng.randint(x0, x1), rng.randint(y0, y1)
        for k in range(rng.randint(3, 6)):
            r = rng.randint(10, 26)
            ox, oy = cx + rng.randint(-30, 30), cy + rng.randint(-8, 8)
            d.ellipse((ox - r, oy - r // 2, ox + r, oy + r // 2), fill=(236, 244, 255, 255))
            d.ellipse((ox - r + 4, oy, ox + r - 4, oy + r // 2), fill=(206, 222, 246, 255))


def paint_sky_stone(img, rect, rng, rim=True):
    """Pale stone tiles for floating platforms, with a dark rim underneath."""
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    tiles = [(214, 210, 196), (204, 200, 186), (222, 218, 206), (196, 192, 180)]
    for ty in range(y0, y1, 16):
        off = 8 if ((ty - y0) // 16) % 2 else 0
        for tx in range(x0 - off, x1, 16):
            c = jitter(rng.choice(tiles), rng, 4)
            a, b, e, f = max(x0, tx), ty, min(x1, tx + 16) - 1, min(y1, ty + 16) - 1
            if e > a and f > b:
                d.rectangle((a, b, e, f), fill=c)
                d.line((a, b, e, b), fill=(160, 156, 146, 255))
                d.line((a, b, a, f), fill=(160, 156, 146, 255))
    if not rim:
        return
    # rim and the rock that hangs below
    d.rectangle((x0, y1 - 4, x1 - 1, y1 - 1), fill=(150, 140, 120, 255))
    d.rectangle((x0, y0, x1 - 1, y0 + 1), fill=(236, 232, 220, 255))


def paint_rock_underside(img, rect, rng):
    """Rocky underside drawn below a platform edge (over the clouds)."""
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    for x in range(x0, x1, 6):
        h = rng.randint(6, y1 - y0)
        d.polygon([(x, y0), (x + 6, y0), (x + 3, y0 + h)], fill=jitter((116, 100, 84), rng, 8))


# ------------------------------------------------------------------ props
def palm(seed=1):
    img, d = _img(64, 92)
    rng = random.Random(seed)
    _shadow(d, 34, 88, 14)
    trunk, trunk_d = (166, 118, 70, 255), (120, 82, 46, 255)
    pts = [(30 + 6 * math.sin(i / 10.0), 86 - i) for i in range(0, 58, 4)]
    for i, (x, y) in enumerate(pts):
        d.ellipse((x - 4, y - 4, x + 4, y + 2), fill=trunk if i % 2 else trunk_d)
    tx, ty = pts[-1]
    leaf, leaf_d = (70, 156, 64, 255), (40, 110, 46, 255)
    for k in range(7):
        a = -math.pi + k * math.pi / 6 + rng.uniform(-0.1, 0.1)
        ex, ey = tx + 30 * math.cos(a), ty + 16 * math.sin(a) + 12
        mx, my = tx + 16 * math.cos(a), ty + 10 * math.sin(a) - 4
        d.polygon([(tx, ty), (mx, my - 3), (ex, ey), (mx, my + 3)], fill=leaf if k % 2 else leaf_d)
        d.line((tx, ty, mx, my, ex, ey), fill=(120, 196, 90, 255))
    for cx in (-3, 3):
        d.ellipse((tx + cx - 3, ty + 2, tx + cx + 3, ty + 8), fill=(110, 70, 40, 255))
    return outline(img, (30, 36, 20, 255))


def cactus(seed=2):
    img, d = _img(32, 46)
    rng = random.Random(seed)
    _shadow(d, 16, 43, 9)
    g, gd, gl = (82, 150, 78, 255), (54, 112, 58, 255), (130, 194, 110, 255)
    d.rounded_rectangle((12, 6, 20, 44), 4, fill=g)
    d.line((18, 8, 18, 42), fill=gd)
    d.line((14, 8, 14, 42), fill=gl)
    if rng.random() < 0.8:
        d.rounded_rectangle((4, 16, 10, 30), 3, fill=g)
        d.rectangle((8, 26, 14, 30), fill=g)
    d.rounded_rectangle((22, 12, 28, 26), 3, fill=g)
    d.rectangle((18, 22, 24, 26), fill=g)
    for _ in range(10):
        x, y = rng.randint(5, 27), rng.randint(8, 40)
        if img.getpixel((x, y))[3]:
            d.point((x, y), fill=(240, 236, 200, 255))
    if rng.random() < 0.5:
        d.ellipse((13, 3, 19, 8), fill=(240, 100, 140, 255))
    return outline(img, (24, 44, 24, 255))


def rock(colour=(150, 132, 108), w=34, h=24, seed=3):
    img, d = _img(w, h)
    rng = random.Random(seed)
    base = colour + (255,)
    d.ellipse((2, h - 6, w - 2, h - 1), fill=(0, 0, 0, 70))
    pts = [(2, h - 4), (4, h // 2), (w // 3, 3), (2 * w // 3, 2), (w - 3, h // 2 - 2), (w - 2, h - 4)]
    d.polygon(pts, fill=base)
    d.polygon([(w // 2, 3), (2 * w // 3, 2), (w - 3, h // 2 - 2), (w - 2, h - 4), (w // 2, h - 4)], fill=darker(base, 0.8))
    d.line((5, h // 2, w // 3, 4), fill=lighter(base, 1.2))
    for _ in range(4):
        x, y = rng.randint(6, w - 8), rng.randint(6, h - 6)
        d.point((x, y), fill=darker(base, 0.65))
    return outline(img)


def bones():
    img, d = _img(30, 14)
    bone = (236, 230, 210, 255)
    d.line((3, 10, 22, 5), fill=bone, width=2)
    for x, y in ((3, 10), (22, 5)):
        d.ellipse((x - 2, y - 2, x + 2, y + 2), fill=bone)
    d.ellipse((18, 6, 28, 13), fill=bone)
    d.point((21, 9), fill=(40, 30, 30, 255))
    d.point((25, 9), fill=(40, 30, 30, 255))
    return outline(img, (90, 76, 60, 255))


def tent(colour=(196, 82, 64)):
    img, d = _img(72, 56)
    c = colour + (255,)
    _shadow(d, 36, 52, 32, 4)
    d.polygon([(4, 50), (36, 8), (68, 50)], fill=c)
    d.polygon([(36, 8), (68, 50), (36, 50)], fill=darker(c, 0.8))
    for k in range(3):
        y = 22 + k * 10
        d.line((36 - (y - 8) * 0.76, y, 36 + (y - 8) * 0.76, y), fill=(240, 220, 170, 255), width=2)
    d.polygon([(28, 50), (36, 30), (44, 50)], fill=(48, 30, 26, 255))
    d.line((36, 2, 36, 10), fill=(110, 80, 50, 255), width=2)
    d.polygon([(37, 2), (46, 5), (37, 8)], fill=(250, 220, 90, 255))
    return outline(img)


def crate():
    img, d = _img(28, 30)
    _shadow(d, 14, 27, 12)
    wood, wood_d, wood_l = (170, 120, 70, 255), (120, 82, 46, 255), (206, 156, 96, 255)
    d.rectangle((2, 4, 25, 27), fill=wood)
    d.rectangle((2, 4, 25, 6), fill=wood_l)
    d.rectangle((2, 4, 4, 27), fill=wood_d)
    d.rectangle((23, 4, 25, 27), fill=wood_d)
    d.rectangle((2, 25, 25, 27), fill=wood_d)
    d.line((4, 7, 23, 25), fill=wood_d, width=2)
    d.line((4, 25, 23, 7), fill=wood_d, width=2)
    return outline(img)


def barrel():
    img, d = _img(22, 28)
    _shadow(d, 11, 25, 9)
    wood, wood_d = (150, 98, 56, 255), (104, 66, 36, 255)
    d.rounded_rectangle((2, 3, 19, 25), 5, fill=wood)
    d.rectangle((11, 4, 18, 24), fill=wood_d)
    for y in (7, 20):
        d.rectangle((2, y, 19, y + 1), fill=(90, 90, 100, 255))
    d.ellipse((3, 1, 18, 6), fill=(176, 120, 72, 255))
    return outline(img)


def dock_post(lamp=False):
    img, d = _img(14, 40 if lamp else 26)
    h = img.height
    _shadow(d, 7, h - 3, 5)
    post = (112, 76, 44, 255)
    d.rectangle((4, 6 if lamp else 4, 9, h - 3), fill=post)
    d.line((5, 6, 5, h - 4), fill=(150, 104, 62, 255))
    d.rectangle((3, h - 14, 10, h - 12), fill=(196, 170, 120, 255))
    if lamp:
        d.rectangle((2, 0, 11, 8), fill=(60, 62, 72, 255))
        d.rectangle((4, 2, 9, 6), fill=(255, 210, 120, 255))
    img = outline(img)
    if lamp:
        glow(img, (7, 4), 7, (255, 210, 120, 120))
    return img


def anchor():
    img, d = _img(34, 38)
    iron, iron_l = (84, 88, 100, 255), (140, 146, 160, 255)
    _shadow(d, 17, 35, 13)
    d.ellipse((13, 1, 21, 9), outline=iron, width=2)
    d.rectangle((15, 8, 19, 30), fill=iron)
    d.rectangle((8, 11, 26, 13), fill=iron)
    d.arc((3, 14, 31, 36), 20, 160, fill=iron, width=4)
    d.polygon([(3, 22), (1, 30), (8, 27)], fill=iron)
    d.polygon([(31, 22), (33, 30), (26, 27)], fill=iron)
    d.line((16, 9, 16, 29), fill=iron_l)
    return outline(img)


def broken_mast():
    img, d = _img(50, 74)
    _shadow(d, 24, 70, 18)
    wood, wood_d = (132, 92, 54, 255), (92, 62, 36, 255)
    d.polygon([(20, 70), (20, 10), (24, 4), (27, 12), (28, 70)], fill=wood)
    d.line((26, 12, 26, 70), fill=wood_d, width=2)
    d.rectangle((6, 26, 44, 29), fill=wood_d)
    cloth = (226, 216, 190, 255)
    d.polygon([(8, 30), (42, 30), (36, 52), (20, 46), (12, 58)], fill=cloth)
    d.polygon([(26, 30), (42, 30), (36, 52), (26, 48)], fill=darker(cloth, 0.86))
    d.line((24, 4, 8, 30), fill=(70, 60, 50, 255))
    d.line((24, 4, 44, 28), fill=(70, 60, 50, 255))
    return outline(img)


def net_pile():
    img, d = _img(36, 18)
    rope = (196, 170, 120, 255)
    d.ellipse((1, 4, 35, 17), fill=(150, 126, 86, 255))
    for x in range(4, 34, 5):
        d.line((x, 5, x + 3, 16), fill=rope)
        d.line((x + 3, 5, x, 16), fill=rope)
    d.ellipse((24, 2, 32, 9), fill=(220, 80, 60, 255))
    return outline(img)


def anvil():
    img, d = _img(36, 28)
    _shadow(d, 18, 25, 15)
    iron, iron_d, iron_l = (78, 80, 92, 255), (48, 50, 60, 255), (140, 144, 160, 255)
    d.rectangle((10, 18, 26, 24), fill=(90, 60, 40, 255))
    d.polygon([(4, 6), (30, 6), (34, 9), (26, 12), (22, 18), (14, 18), (10, 12), (4, 10)], fill=iron)
    d.line((5, 6, 30, 6), fill=iron_l)
    d.polygon([(22, 12), (26, 12), (22, 18)], fill=iron_d)
    d.line((14, 4, 26, 0), fill=(120, 90, 60, 255), width=2)
    d.rectangle((24, 0, 30, 4), fill=iron_d)
    return outline(img)


def brazier(colour=(255, 150, 50)):
    img, d = _img(22, 38)
    _shadow(d, 11, 35, 8)
    iron = (70, 64, 70, 255)
    d.line((5, 34, 11, 20), fill=iron, width=2)
    d.line((17, 34, 11, 20), fill=iron, width=2)
    d.chord((2, 10, 20, 24), 0, 180, fill=iron)
    d.rectangle((2, 15, 20, 17), fill=(110, 100, 104, 255))
    fl = colour + (255,)
    d.polygon([(5, 16), (8, 6), (11, 11), (13, 2), (16, 10), (17, 16)], fill=fl)
    d.polygon([(8, 16), (11, 9), (14, 16)], fill=(255, 236, 160, 255))
    img = outline(img)
    glow(img, (11, 10), 10, colour + (130,))
    return img


def obsidian(seed=5):
    img, d = _img(30, 46)
    rng = random.Random(seed)
    _shadow(d, 15, 43, 12)
    dark, mid, sheen = (34, 26, 44, 255), (56, 44, 72, 255), (130, 110, 170, 255)
    for k in range(3):
        cx = 8 + k * 7 + rng.randint(-2, 2)
        top = rng.randint(2, 18)
        d.polygon([(cx - 6, 44), (cx, top), (cx + 6, 44)], fill=mid if k % 2 else dark)
        d.line((cx, top + 2, cx - 3, 40), fill=sheen)
    d.point((15, 30), fill=(255, 120, 60, 255))
    return outline(img, (16, 10, 20, 255))


def lava_vent():
    img, d = _img(30, 20)
    d.ellipse((1, 6, 29, 19), fill=(54, 44, 48, 255))
    d.ellipse((7, 9, 23, 16), fill=(240, 110, 30, 255))
    d.ellipse((11, 10, 19, 14), fill=(255, 220, 100, 255))
    img = outline(img)
    glow(img, (15, 12), 10, (255, 140, 40, 110))
    return img


def mushroom_giant(cap=(200, 70, 90), spots=(250, 236, 220), seed=7):
    img, d = _img(60, 78)
    rng = random.Random(seed)
    _shadow(d, 30, 74, 18, 4)
    stem, stem_d = (226, 216, 196, 255), (184, 170, 150, 255)
    d.polygon([(22, 74), (25, 34), (35, 34), (38, 74)], fill=stem)
    d.polygon([(31, 34), (35, 34), (38, 74), (31, 74)], fill=stem_d)
    c = cap + (255,)
    d.pieslice((2, 6, 58, 58), 180, 360, fill=c)
    d.chord((2, 24, 58, 42), 0, 180, fill=darker(c, 0.75))
    d.line((8, 26, 22, 12), fill=lighter(c, 1.2), width=2)
    for _ in range(7):
        x, y = rng.randint(8, 50), rng.randint(10, 28)
        if img.getpixel((x, y))[3]:
            r = rng.randint(2, 4)
            d.ellipse((x - r, y - r, x + r, y + r), fill=spots + (255,))
    for x in range(10, 52, 5):
        d.line((x, 34, x + 1, 38), fill=darker(c, 0.6))
    img = outline(img, (30, 20, 30, 255))
    glow(img, (30, 22), 22, spots + (50,))
    return img


def mushroom_cluster(cap=(110, 200, 255), seed=8):
    img, d = _img(30, 22)
    rng = random.Random(seed)
    for k in range(4):
        x = 4 + k * 7 + rng.randint(-1, 1)
        h = rng.randint(6, 12)
        d.rectangle((x + 2, 20 - h, x + 3, 20), fill=(230, 224, 210, 255))
        r = rng.randint(3, 5)
        d.pieslice((x + 2 - r, 20 - h - r, x + 3 + r, 20 - h + r), 180, 360, fill=cap + (255,))
    img = outline(img, (30, 20, 30, 255))
    glow(img, (15, 10), 12, cap + (90,))
    return img


def log():
    img, d = _img(62, 22)
    _shadow(d, 31, 19, 28)
    bark, bark_d = (110, 76, 46, 255), (74, 50, 30, 255)
    d.rounded_rectangle((4, 4, 56, 18), 6, fill=bark)
    d.line((8, 8, 50, 8), fill=bark_d)
    d.line((10, 13, 52, 13), fill=bark_d)
    d.ellipse((50, 4, 60, 18), fill=(196, 160, 110, 255))
    d.ellipse((53, 8, 57, 14), outline=(150, 112, 70, 255))
    d.ellipse((14, 0, 24, 6), fill=(86, 150, 80, 255))
    return outline(img)


def fern(seed=9):
    img, d = _img(32, 26)
    rng = random.Random(seed)
    for k in range(6):
        a = math.pi + (k + 0.5) * math.pi / 6
        ex, ey = 16 + 15 * math.cos(a), 24 + 20 * math.sin(a)
        col = rng.choice([(70, 150, 70), (54, 124, 60), (94, 172, 84)]) + (255,)
        d.line((16, 24, ex, ey), fill=col, width=2)
        for t in (0.4, 0.6, 0.8):
            px, py = 16 + (ex - 16) * t, 24 + (ey - 24) * t
            d.line((px, py, px + 3 * math.cos(a + 1.2), py + 3 * math.sin(a + 1.2)), fill=col)
    return outline(img, (20, 40, 22, 255))


def crystal(colour=(120, 220, 255), seed=10):
    img, d = _img(28, 44)
    rng = random.Random(seed)
    _shadow(d, 14, 41, 10)
    c = colour + (255,)
    shards = [(14, 4, 6), (7, 16, 4), (21, 14, 4)]
    for cx, top, w in shards:
        top += rng.randint(-2, 2)
        d.polygon([(cx - w, 40), (cx - w, top + w), (cx, top), (cx + w, top + w), (cx + w, 40)], fill=c)
        d.polygon([(cx, top), (cx + w, top + w), (cx + w, 40), (cx, 40)], fill=darker(c, 0.75))
        d.line((cx - w + 1, top + w, cx - w + 1, 38), fill=lighter(c, 1.3))
    d.rectangle((3, 38, 25, 41), fill=(110, 104, 96, 255))
    img = outline(img, (30, 34, 60, 255))
    glow(img, (14, 20), 16, colour + (110,))
    return img


def obelisk():
    img, d = _img(26, 62)
    _shadow(d, 13, 59, 10)
    stone, stone_d = (222, 218, 204, 255), (170, 166, 152, 255)
    d.rectangle((2, 50, 23, 58), fill=stone_d)
    d.polygon([(6, 50), (8, 10), (13, 2), (18, 10), (20, 50)], fill=stone)
    d.polygon([(13, 2), (18, 10), (20, 50), (13, 50)], fill=stone_d)
    for y in (20, 30, 40):
        d.line((10, y, 16, y), fill=(90, 160, 230, 255))
    d.ellipse((10, 12, 16, 18), fill=(110, 200, 255, 255))
    img = outline(img)
    glow(img, (13, 15), 8, (130, 210, 255, 120))
    return img


def sky_banner(colour=(236, 196, 60)):
    img, d = _img(20, 62)
    _shadow(d, 10, 59, 6)
    d.rectangle((9, 2, 11, 59), fill=(200, 196, 186, 255))
    c = colour + (255,)
    d.polygon([(11, 6), (19, 8), (19, 34), (15, 30), (11, 36)], fill=c)
    d.polygon([(11, 6), (15, 7), (15, 30), (11, 36)], fill=lighter(c, 1.1))
    d.line((13, 14, 17, 22), fill=(255, 255, 255, 255))
    d.line((17, 14, 13, 22), fill=(255, 255, 255, 255))
    d.ellipse((8, 0, 12, 4), fill=(236, 196, 60, 255))
    return outline(img)


def wind_shrine():
    img, d = _img(40, 40)
    _shadow(d, 20, 37, 16)
    stone, stone_d = (210, 206, 192, 255), (160, 156, 142, 255)
    d.rectangle((4, 28, 36, 36), fill=stone_d)
    d.rectangle((6, 24, 34, 30), fill=stone)
    for x in (8, 28):
        d.rectangle((x, 6, x + 4, 26), fill=stone)
        d.line((x + 3, 6, x + 3, 26), fill=stone_d)
    d.rectangle((4, 2, 36, 7), fill=stone)
    d.ellipse((15, 10, 25, 20), fill=(150, 230, 255, 255))
    img = outline(img)
    glow(img, (20, 15), 12, (160, 230, 255, 120))
    return img


# ------------------------------------------------------------------ mine, crystal cave and ash fields
def minecart(full=True):
    img, d = _img(36, 30)
    _shadow(d, 18, 27, 15)
    iron, iron_d, iron_l = (92, 88, 96, 255), (56, 52, 60, 255), (150, 146, 156, 255)
    if full:
        for x, y, c in ((10, 8, (230, 190, 70)), (18, 5, (200, 160, 60)), (25, 8, (120, 110, 104)), (14, 4, (250, 214, 100))):
            d.ellipse((x - 5, y - 3, x + 5, y + 5), fill=c + (255,))
    d.polygon([(3, 9), (33, 9), (30, 23), (6, 23)], fill=iron)
    d.line((3, 9, 33, 9), fill=iron_l, width=2)
    d.polygon([(18, 9), (33, 9), (30, 23), (18, 23)], fill=iron_d)
    for x in (10, 18, 26):
        d.line((x, 11, x, 22), fill=darker(iron, 0.7))
    for x in (10, 26):
        d.ellipse((x - 4, 21, x + 4, 29), fill=(40, 38, 44, 255))
        d.ellipse((x - 1, 24, x + 1, 26), fill=iron_l)
    return outline(img)


def ore_vein(colour=(240, 196, 70), seed=31):
    img = rock((96, 84, 80), 38, 28, seed)
    d = ImageDraw.Draw(img)
    rng = random.Random(seed)
    c = colour + (255,)
    for _ in range(6):
        x, y = rng.randint(8, 28), rng.randint(8, 20)
        d.polygon([(x, y), (x + 3, y - 2), (x + 4, y + 1), (x + 1, y + 3)], fill=c)
        d.point((x + 1, y), fill=lighter(c, 1.3))
    return img


def support_beam():
    img, d = _img(40, 48)
    _shadow(d, 20, 45, 18)
    wood, wood_d, wood_l = (128, 88, 52, 255), (86, 58, 34, 255), (164, 120, 76, 255)
    for x in (4, 31):
        d.rectangle((x, 8, x + 5, 45), fill=wood)
        d.line((x, 8, x, 45), fill=wood_l)
        d.line((x + 5, 8, x + 5, 45), fill=wood_d)
    d.rectangle((1, 4, 39, 10), fill=wood)
    d.line((1, 4, 39, 4), fill=wood_l)
    d.line((1, 10, 39, 10), fill=wood_d)
    for x in (6, 33):
        d.point((x, 7), fill=(60, 60, 66, 255))
    return outline(img)


def mine_lantern():
    img, d = _img(16, 40)
    _shadow(d, 8, 37, 6)
    d.rectangle((7, 12, 9, 37), fill=(110, 76, 46, 255))
    d.line((8, 10, 14, 10), fill=(70, 64, 70, 255), width=2)
    d.rectangle((10, 12, 15, 20), fill=(60, 56, 62, 255))
    d.rectangle((11, 13, 14, 19), fill=(255, 210, 110, 255))
    img = outline(img)
    glow(img, (12, 16), 9, (255, 200, 100, 130))
    return img


def stalagmite(seed=41, colour=(96, 100, 120)):
    img, d = _img(26, 48)
    rng = random.Random(seed)
    _shadow(d, 13, 45, 11)
    c = colour + (255,)
    tip = rng.randint(2, 10)
    d.polygon([(2, 45), (9, 20), (13, tip), (17, 18), (24, 45)], fill=c)
    d.polygon([(13, tip), (17, 18), (24, 45), (13, 45)], fill=darker(c, 0.75))
    for y in range(tip + 8, 42, 7):
        d.line((7, y, 19, y + 1), fill=darker(c, 0.85))
    d.line((10, 22, 12, tip + 3), fill=lighter(c, 1.25))
    return outline(img, (30, 32, 44, 255))


def crystal_cluster(colour=(190, 130, 255), seed=43):
    img, d = _img(48, 60)
    rng = random.Random(seed)
    _shadow(d, 24, 56, 20)
    c = colour + (255,)
    shards = [(24, 4, 8), (12, 18, 6), (36, 16, 6), (6, 32, 4), (42, 30, 4), (28, 26, 5)]
    for cx, top, w in shards:
        top += rng.randint(-2, 2)
        d.polygon([(cx - w, 55), (cx - w, top + w), (cx, top), (cx + w, top + w), (cx + w, 55)], fill=c)
        d.polygon([(cx, top), (cx + w, top + w), (cx + w, 55), (cx, 55)], fill=darker(c, 0.72))
        d.line((cx - w + 1, top + w, cx - w + 1, 52), fill=lighter(c, 1.35))
    d.rectangle((4, 52, 44, 56), fill=(84, 88, 108, 255))
    img = outline(img, (36, 24, 60, 255))
    glow(img, (24, 26), 22, colour + (120,))
    return img


def charred_tree(seed=51):
    img, d = _img(44, 64)
    rng = random.Random(seed)
    _shadow(d, 22, 61, 12)
    bark, bark_d = (46, 38, 36, 255), (26, 20, 20, 255)
    d.polygon([(17, 61), (19, 24), (25, 24), (27, 61)], fill=bark)
    d.line((25, 26, 26, 60), fill=bark_d, width=2)
    for side, y in ((-1, 30), (1, 22), (-1, 16), (1, 36)):
        x1 = 22 + side * rng.randint(12, 18)
        y1 = y - rng.randint(8, 14)
        d.line((22, y, x1, y1), fill=bark, width=3)
        d.line((x1, y1, x1 + side * 4, y1 - 5), fill=bark, width=2)
    for _ in range(4):
        x, y = rng.randint(18, 26), rng.randint(30, 58)
        d.point((x, y), fill=(255, 120, 40, 255))
    img = outline(img, (14, 10, 10, 255))
    glow(img, (22, 56), 8, (255, 110, 40, 90))
    return img


def ember_rock(seed=53):
    img = rock((70, 60, 60), 34, 24, seed)
    d = ImageDraw.Draw(img)
    rng = random.Random(seed)
    for _ in range(3):
        x, y = rng.randint(8, 24), rng.randint(8, 16)
        d.line((x, y, x + rng.randint(3, 6), y + rng.randint(-2, 2)), fill=(255, 130, 40, 255))
    glow(img, (17, 13), 12, (255, 120, 40, 100))
    return img


def fire_pillar():
    img, d = _img(24, 44)
    _shadow(d, 12, 41, 9)
    d.ellipse((3, 34, 21, 42), fill=(40, 26, 22, 255))
    d.polygon([(5, 38), (8, 20), (11, 28), (13, 8), (16, 24), (19, 38)], fill=(240, 100, 30, 255))
    d.polygon([(8, 38), (11, 22), (13, 30), (16, 38)], fill=(255, 200, 80, 255))
    img = outline(img, (60, 20, 10, 255))
    glow(img, (12, 26), 14, (255, 130, 40, 140))
    return img
