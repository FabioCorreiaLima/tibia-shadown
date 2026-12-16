"""Pixel-art pieces for the church stages: floors, walls and props.

Everything is drawn here from simple shapes, so the art belongs to the
project.  build_church_stages.py uses these to paint each stage.
"""
import math
import random

from PIL import Image, ImageDraw

T = 16  # one tile in pixels
OUTLINE = (24, 22, 30, 255)

# ------------------------------------------------------------------ palettes
DAY = {
    "cobble": [(156, 164, 178), (142, 150, 166), (168, 176, 188), (134, 142, 158)],
    "mortar": (96, 100, 116),
    "grass": [(78, 152, 58), (88, 164, 64), (70, 140, 52), (98, 172, 70)],
    "grass_dark": (52, 112, 42),
    "floor": [(122, 126, 134), (132, 136, 144), (114, 118, 126), (140, 144, 150)],
    "floor_line": (82, 84, 94),
    "wall": [(104, 108, 120), (94, 98, 110), (114, 118, 130)],
    "wall_dark": (60, 62, 74),
    "carpet": (38, 62, 172),
    "carpet_dark": (28, 44, 130),
    "carpet_mark": (226, 180, 60),
    "gold": (230, 180, 46),
    "gold_light": (252, 222, 110),
    "gold_dark": (164, 118, 26),
    "candle": (255, 214, 120),
    "shade": 1.0,
}
NIGHT = dict(DAY)
NIGHT.update({
    "floor": [(84, 80, 96), (92, 88, 104), (76, 72, 88), (98, 92, 110)],
    "floor_line": (50, 46, 60),
    "wall": [(70, 64, 82), (62, 56, 74), (80, 72, 92)],
    "wall_dark": (36, 32, 46),
    "carpet": (104, 30, 92),
    "carpet_dark": (70, 18, 62),
    "carpet_mark": (170, 230, 120),
    "candle": (150, 255, 140),
})


def jitter(c, rng, amount=6):
    return tuple(max(0, min(255, v + rng.randint(-amount, amount))) for v in c[:3]) + (255,)


def darker(c, f=0.72):
    return tuple(int(v * f) for v in c[:3]) + (255,)


def lighter(c, f=1.25):
    return tuple(min(255, int(v * f)) for v in c[:3]) + (255,)


def outline(img, colour=OUTLINE):
    """One-pixel dark outline around what was drawn, like hand-made sprites."""
    from PIL import ImageChops, ImageFilter
    alpha = img.split()[3].point(lambda a: 255 if a > 40 else 0)
    grown = alpha.filter(ImageFilter.MaxFilter(3))
    ring = ImageChops.subtract(grown, alpha)
    out = Image.new("RGBA", img.size, colour)
    out.putalpha(ring)
    out.alpha_composite(img)
    return out


def glow(img, centre, radius, colour):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    cx, cy = centre
    for i in range(radius, 0, -1):
        a = int(colour[3] * (1 - i / radius) ** 1.5)
        d.ellipse((cx - i, cy - i, cx + i, cy + i), fill=colour[:3] + (a,))
    img.alpha_composite(layer)


# ------------------------------------------------------------------ floors
def paint_cobble(img, rect, pal, rng):
    """Irregular stones in staggered rows, like a town square."""
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    d.rectangle((x0, y0, x1 - 1, y1 - 1), fill=pal["mortar"] + (255,))
    row = 0
    y = y0
    while y < y1:
        h = rng.choice((9, 10, 11, 12))
        x = x0 - (rng.randint(0, 8) if row % 2 else 0)
        while x < x1:
            w = rng.choice((11, 12, 14, 16))
            c = jitter(rng.choice(pal["cobble"]), rng, 5)
            bx0, by0 = max(x0, x + 1), max(y0, y + 1)
            bx1, by1 = min(x1 - 1, x + w - 1), min(y1 - 1, y + h - 1)
            if bx1 > bx0 and by1 > by0:
                d.rounded_rectangle((bx0, by0, bx1, by1), 3, fill=c)
                d.line((bx0 + 2, by0 + 1, bx1 - 3, by0 + 1), fill=lighter(c, 1.12))
                d.line((bx0 + 2, by1, bx1 - 2, by1), fill=darker(c, 0.84))
                d.line((bx1, by0 + 2, bx1, by1 - 2), fill=darker(c, 0.9))
            x += w
        y += h
        row += 1


def paint_grass(img, rect, pal, rng):
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    for ty in range(y0, y1, 4):
        for tx in range(x0, x1, 4):
            d.rectangle((tx, ty, min(x1, tx + 4) - 1, min(y1, ty + 4) - 1), fill=jitter(rng.choice(pal["grass"]), rng, 4))
    for _ in range((x1 - x0) * (y1 - y0) // 60):
        gx, gy = rng.randint(x0, x1 - 3), rng.randint(y0 + 2, y1 - 1)
        d.line((gx, gy, gx + 1, gy - 2), fill=pal["grass_dark"] + (255,))
        d.point((gx + 2, gy - 1), fill=pal["grass_dark"] + (255,))


def paint_floor(img, rect, pal, rng, size=16):
    """Square flagstones for church interiors."""
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    for ty in range(y0, y1, size):
        off = (size // 2) if ((ty - y0) // size) % 2 else 0
        for tx in range(x0 - off, x1, size):
            c = jitter(rng.choice(pal["floor"]), rng, 4)
            a, b = max(x0, tx), max(y0, ty)
            e, f = min(x1, tx + size) - 1, min(y1, ty + size) - 1
            if e <= a or f <= b:
                continue
            d.rectangle((a, b, e, f), fill=c)
            d.line((a, b, e, b), fill=pal["floor_line"] + (255,))
            d.line((a, b, a, f), fill=pal["floor_line"] + (255,))
            d.line((a + 1, b + 1, e, b + 1), fill=lighter(c, 1.08))
            if rng.random() < 0.08:  # small crack
                cx, cy = rng.randint(a + 2, max(a + 2, e - 4)), rng.randint(b + 3, max(b + 3, f - 2))
                d.line((cx, cy, cx + 3, cy + 1, cx + 4, cy + 3), fill=darker(c, 0.75))


def paint_wall(img, rect, pal, rng, trim=True):
    """Stone bricks for the walls that close an interior."""
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    d.rectangle((x0, y0, x1 - 1, y1 - 1), fill=pal["wall_dark"] + (255,))
    for i, ty in enumerate(range(y0, y1, 8)):
        off = 8 if i % 2 else 0
        for tx in range(x0 - off, x1, 16):
            c = jitter(rng.choice(pal["wall"]), rng, 5)
            a, b = max(x0, tx + 1), ty + 1
            e, f = min(x1 - 1, tx + 15), min(y1 - 1, ty + 7)
            if e > a and f > b:
                d.rectangle((a, b, e, f), fill=c)
                d.line((a, b, e, b), fill=lighter(c, 1.15))
    if trim:
        d.rectangle((x0, y1 - 3, x1 - 1, y1 - 2), fill=pal["gold"] + (255,))
        d.line((x0, y1 - 3, x1 - 1, y1 - 3), fill=pal["gold_light"] + (255,))
        d.line((x0, y1 - 1, x1 - 1, y1 - 1), fill=pal["gold_dark"] + (255,))


def paint_carpet(img, rect, pal, vertical=True, mark_every=40):
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = rect
    d.rectangle((x0, y0, x1 - 1, y1 - 1), fill=pal["carpet"] + (255,))
    g, gl = pal["gold"] + (255,), pal["gold_light"] + (255,)
    if vertical:
        for x in (x0 + 2, x1 - 4):
            d.rectangle((x, y0, x + 1, y1 - 1), fill=g)
        d.rectangle((x0, y0, x0, y1 - 1), fill=pal["carpet_dark"] + (255,))
        d.rectangle((x1 - 1, y0, x1 - 1, y1 - 1), fill=pal["carpet_dark"] + (255,))
        cx = (x0 + x1) // 2
        for cy in range(y0 + mark_every // 2, y1 - 6, mark_every):
            mark(d, cx, cy, pal)
        # little zigzag inside the border
        for y in range(y0, y1, 4):
            d.point((x0 + 5, y), fill=gl)
            d.point((x1 - 7, y + 2), fill=gl)
    else:
        for y in (y0 + 2, y1 - 4):
            d.rectangle((x0, y, x1 - 1, y + 1), fill=g)
        cy = (y0 + y1) // 2
        for cx in range(x0 + mark_every // 2, x1 - 6, mark_every):
            mark(d, cx, cy, pal)


def mark(d, cx, cy, pal):
    """A small golden cross-flower, the carpet's pattern."""
    g, gl, gd = pal["carpet_mark"] + (255,), lighter(pal["carpet_mark"], 1.12), darker(pal["carpet_mark"], 0.7)
    d.rectangle((cx - 1, cy - 6, cx + 1, cy + 6), fill=g)
    d.rectangle((cx - 6, cy - 1, cx + 6, cy + 1), fill=g)
    for dx, dy in ((-4, -4), (4, -4), (-4, 4), (4, 4)):
        d.point((cx + dx, cy + dy), fill=gd)
    d.rectangle((cx - 2, cy - 2, cx + 2, cy + 2), fill=gl)
    d.point((cx, cy), fill=gd)


def paint_rune(img, centre, radius, colour):
    """A glowing magic circle painted on the floor."""
    cx, cy = centre
    glow(img, centre, radius + 6, colour[:3] + (110,))
    d = ImageDraw.Draw(img)
    c = colour[:3] + (255,)
    cl = lighter(colour, 1.35)
    d.ellipse((cx - radius, cy - radius, cx + radius, cy + radius), outline=c, width=2)
    d.ellipse((cx - radius + 5, cy - radius + 5, cx + radius - 5, cy + radius - 5), outline=cl, width=1)
    pts = [(cx + (radius - 5) * math.cos(a), cy + (radius - 5) * math.sin(a)) for a in [i * math.tau / 4 + math.pi / 4 for i in range(4)]]
    d.polygon(pts, outline=c)
    for i in range(8):
        a = i * math.tau / 8
        d.point((cx + (radius - 2) * math.cos(a), cy + (radius - 2) * math.sin(a)), fill=cl)
    d.rectangle((cx - 1, cy - 4, cx + 1, cy + 4), fill=cl)
    d.rectangle((cx - 4, cy - 1, cx + 4, cy + 1), fill=cl)


def paint_crack(img, start, rng, length=26, colour=(30, 26, 38, 255)):
    d = ImageDraw.Draw(img)
    x, y = start
    pts = [(x, y)]
    ang = rng.uniform(0, math.tau)
    for _ in range(length // 3):
        ang += rng.uniform(-0.7, 0.7)
        x += 3 * math.cos(ang)
        y += 3 * math.sin(ang)
        pts.append((x, y))
    d.line(pts, fill=colour, width=1)


# ------------------------------------------------------------------ props
def church_facade(pal=DAY):
    """The town church: white stone, blue roof, gold trim and stained glass."""
    W, H = 304, 232
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rng = random.Random(7)
    stone, stone_d, stone_l = (214, 218, 228, 255), (166, 170, 186, 255), (240, 242, 248, 255)
    roof, roof_d, roof_l = (44, 74, 206, 255), (26, 44, 144, 255), (92, 128, 236, 255)
    gold, gold_l, gold_d = pal["gold"] + (255,), pal["gold_light"] + (255,), pal["gold_dark"] + (255,)

    def roof_tiles(poly_box):
        """Scalloped tiles, drawn only where the roof already is."""
        x0, y0, x1, y1 = poly_box
        layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        for i, ry in enumerate(range(y0, y1, 6)):
            off = 4 if i % 2 else 0
            for rx in range(x0 - off, x1, 8):
                ld.arc((rx, ry - 2, rx + 8, ry + 6), 0, 180, fill=roof_d)
                ld.point((rx + 3, ry), fill=roof_l)
        px = img.load()
        lp = layer.load()
        for yy in range(max(0, y0 - 2), min(img.height, y1 + 6)):
            for xx in range(max(0, x0 - 8), min(img.width, x1 + 8)):
                if lp[xx, yy][3] and px[xx, yy][:3] in (roof[:3], roof_d[:3], roof_l[:3]):
                    px[xx, yy] = lp[xx, yy]

    def stone_blocks(x0, y0, x1, y1):
        d.rectangle((x0, y0, x1, y1), fill=stone)
        for i, by in enumerate(range(y0, y1, 8)):
            off = 6 if i % 2 else 0
            for bx in range(x0 - off, x1, 12):
                d.line((max(x0, bx), by, min(x1, bx + 11), by), fill=stone_d)
                d.line((max(x0, bx), by, max(x0, bx), min(y1, by + 7)), fill=stone_d)
                d.point((max(x0, bx) + 1, by + 1), fill=stone_l)

    def window(cx, top, w, h, cross=True):
        d.rectangle((cx - w // 2 - 2, top + w // 2 - 2, cx + w // 2 + 2, top + h + 2), fill=gold_d)
        d.pieslice((cx - w // 2 - 2, top - 2, cx + w // 2 + 2, top + w + 2), 180, 360, fill=gold_d)
        d.rectangle((cx - w // 2, top + w // 2, cx + w // 2, top + h), fill=(40, 84, 210, 255))
        d.pieslice((cx - w // 2, top, cx + w // 2, top + w), 180, 360, fill=(40, 84, 210, 255))
        # red and blue panes
        for k, py in enumerate(range(top + 4, top + h, 6)):
            for px in range(cx - w // 2 + 1, cx + w // 2, 4):
                if (k + px // 4) % 3 == 0:
                    d.rectangle((px, py, px + 2, py + 3), fill=(206, 46, 58, 255))
        if cross:
            d.rectangle((cx - 1, top + 4, cx + 1, top + h - 3), fill=gold_l)
            d.rectangle((cx - w // 2 + 3, top + h // 2 - 3, cx + w // 2 - 3, top + h // 2 - 1), fill=gold_l)

    def spire_cross(cx, top):
        d.rectangle((cx - 1, top, cx + 1, top + 16), fill=gold)
        d.rectangle((cx - 5, top + 4, cx + 5, top + 6), fill=gold)
        d.point((cx, top), fill=gold_l)

    # side towers
    for tx in (18, W - 58):
        stone_blocks(tx, 120, tx + 40, 214)
        d.polygon([(tx - 4, 122), (tx + 20, 70), (tx + 44, 122)], fill=roof)
        d.polygon([(tx + 20, 70), (tx + 44, 122), (tx + 20, 122)], fill=roof_d)
        roof_tiles((tx, 80, tx + 40, 120))
        d.line((tx - 4, 122, tx + 44, 122), fill=gold, width=2)
        spire_cross(tx + 20, 52)
        window(tx + 20, 140, 14, 40)
        d.rectangle((tx, 206, tx + 40, 214), fill=stone_d)
    # main roof behind the nave
    d.polygon([(48, 120), (W // 2, 26), (W - 48, 120)], fill=roof)
    d.polygon([(W // 2, 26), (W - 48, 120), (W // 2, 120)], fill=roof_d)
    roof_tiles((60, 40, W - 60, 120))
    d.line((48, 120, W // 2, 26), fill=roof_l, width=2)
    # nave front
    stone_blocks(58, 110, W - 58, 214)
    d.polygon([(70, 116), (W // 2, 54), (W - 70, 116)], fill=stone)
    d.line((70, 116, W // 2, 54), fill=gold, width=3)
    d.line((W // 2, 54, W - 70, 116), fill=gold, width=3)
    window(W // 2, 70, 30, 40)
    spire_cross(W // 2, 6)
    d.rectangle((W // 2 - 3, 22, W // 2 + 3, 30), fill=stone_d)
    # side windows on the nave
    window(92, 140, 18, 44)
    window(W - 92, 140, 18, 44)
    # columns with gold capitals
    for cx in (64, 116, W - 116, W - 64):
        d.rectangle((cx - 4, 122, cx + 4, 212), fill=stone_l)
        d.line((cx + 3, 122, cx + 3, 212), fill=stone_d)
        d.rectangle((cx - 6, 120, cx + 6, 124), fill=gold)
        d.rectangle((cx - 6, 208, cx + 6, 212), fill=gold_d)
    # doorway with gold arch
    dx0, dx1 = W // 2 - 24, W // 2 + 24
    d.rectangle((dx0 - 4, 164, dx1 + 4, 214), fill=gold_d)
    d.pieslice((dx0 - 4, 136, dx1 + 4, 192), 180, 360, fill=gold)
    d.rectangle((dx0, 164, dx1, 214), fill=(28, 24, 30, 255))
    d.pieslice((dx0, 140, dx1, 188), 180, 360, fill=(28, 24, 30, 255))
    d.rectangle((dx0 + 4, 198, dx1 - 4, 214), fill=(90, 70, 58, 255))  # warm floor inside
    # steps
    for i, sy in enumerate((214, 220, 226)):
        d.rectangle((dx0 - 12 - i * 6, sy, dx1 + 12 + i * 6, sy + 5), fill=stone if i % 2 == 0 else stone_d)
        d.line((dx0 - 12 - i * 6, sy, dx1 + 12 + i * 6, sy), fill=stone_l)
    img = outline(img)
    return img


def tree():
    img = Image.new("RGBA", (72, 88), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rng = random.Random(3)
    d.ellipse((16, 78, 56, 87), fill=(0, 0, 0, 70))
    bark, bark_d = (124, 86, 52, 255), (82, 54, 34, 255)
    d.polygon([(30, 52), (42, 52), (46, 84), (26, 84)], fill=bark)
    d.polygon([(36, 52), (42, 52), (46, 84), (36, 84)], fill=bark_d)
    d.line((28, 82, 20, 86), fill=bark_d, width=2)
    d.line((44, 82, 52, 86), fill=bark_d, width=2)
    leaf, leaf_d, leaf_l = (64, 146, 56, 255), (38, 104, 42, 255), (110, 186, 78, 255)
    blobs = [(36, 30, 26), (18, 38, 15), (54, 38, 15), (26, 18, 14), (46, 16, 14), (36, 44, 16)]
    for cx, cy, r in blobs:
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=leaf)
    for cx, cy, r in blobs:
        d.chord((cx - r, cy - r * 0.2, cx + r, cy + r), 0, 180, fill=leaf_d)
    for _ in range(70):
        x, y = rng.randint(8, 64), rng.randint(4, 56)
        if img.getpixel((x, y))[3] > 0:
            d.point((x, y), fill=leaf_l if y < 30 else leaf_d)
    return outline(img, (20, 40, 20, 255))


def lamp_post(pal=DAY):
    img = Image.new("RGBA", (18, 56), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse((3, 51, 15, 55), fill=(0, 0, 0, 70))
    iron, iron_l = (60, 62, 72, 255), (110, 112, 126, 255)
    d.rectangle((7, 14, 10, 53), fill=iron)
    d.line((8, 14, 8, 52), fill=iron_l)
    d.rectangle((5, 50, 12, 54), fill=iron)
    d.rectangle((3, 4, 14, 14), fill=iron)
    d.rectangle((5, 6, 12, 12), fill=pal["candle"] + (255,))
    d.polygon([(2, 4), (9, 0), (15, 4)], fill=iron)
    img = outline(img)
    glow(img, (9, 9), 9, pal["candle"] + (120,))
    return img


def banner_pole(pal=DAY, colour=(40, 72, 196)):
    img = Image.new("RGBA", (24, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse((5, 59, 19, 63), fill=(0, 0, 0, 70))
    d.rectangle((11, 2, 13, 61), fill=(120, 124, 136, 255))
    d.rectangle((3, 6, 21, 8), fill=pal["gold"] + (255,))
    c = colour + (255,)
    d.polygon([(4, 9), (20, 9), (20, 36), (12, 42), (4, 36)], fill=c)
    d.polygon([(12, 9), (20, 9), (20, 36), (12, 42)], fill=darker(c, 0.8))
    d.polygon([(12, 17), (16, 24), (12, 31), (8, 24)], fill=pal["gold"] + (255,))
    d.point((12, 24), fill=pal["gold_light"] + (255,))
    d.ellipse((10, 0, 14, 4), fill=pal["gold"] + (255,))
    return outline(img)


def wall_banner(pal=DAY, colour=(40, 72, 196)):
    img = Image.new("RGBA", (16, 40), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = colour + (255,)
    d.rectangle((0, 0, 15, 2), fill=pal["gold"] + (255,))
    d.polygon([(1, 3), (14, 3), (14, 32), (8, 38), (1, 32)], fill=c)
    d.rectangle((3, 3, 4, 31), fill=pal["gold"] + (255,))
    d.rectangle((11, 3, 12, 31), fill=pal["gold"] + (255,))
    mark(d, 8, 17, dict(pal, carpet_mark=pal["gold"]))
    return outline(img)


def fountain():
    img = Image.new("RGBA", (72, 52), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    stone, stone_d, stone_l = (196, 200, 212, 255), (140, 144, 160, 255), (230, 232, 240, 255)
    water, water_l = (70, 140, 230, 255), (170, 220, 255, 255)
    d.ellipse((4, 22, 68, 50), fill=stone_d)
    d.ellipse((4, 18, 68, 46), fill=stone)
    d.ellipse((10, 22, 62, 42), fill=water)
    for x in range(16, 58, 7):
        d.line((x, 31, x + 3, 31), fill=water_l)
    d.rectangle((32, 8, 40, 32), fill=stone)
    d.line((38, 8, 38, 32), fill=stone_d)
    d.ellipse((24, 4, 48, 14), fill=stone_l)
    d.ellipse((28, 6, 44, 12), fill=water)
    d.line((36, 0, 36, 6), fill=water_l, width=2)
    img = outline(img)
    glow(img, (36, 32), 14, (120, 200, 255, 60))
    return img


def flower_bed():
    img = Image.new("RGBA", (40, 22), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rng = random.Random(11)
    d.rounded_rectangle((0, 6, 39, 21), 4, fill=(118, 84, 56, 255))
    d.rounded_rectangle((2, 4, 37, 16), 5, fill=(58, 130, 52, 255))
    for _ in range(14):
        x, y = rng.randint(4, 35), rng.randint(5, 14)
        col = rng.choice([(236, 70, 80), (250, 220, 80), (240, 240, 250), (170, 110, 230)])
        d.rectangle((x, y, x + 1, y + 1), fill=col + (255,))
    return outline(img)


def hedge(w=48):
    img = Image.new("RGBA", (w, 26), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rng = random.Random(w)
    d.rounded_rectangle((0, 4, w - 1, 25), 6, fill=(46, 110, 44, 255))
    d.rounded_rectangle((0, 2, w - 1, 18), 6, fill=(66, 140, 56, 255))
    for _ in range(w):
        x, y = rng.randint(2, w - 3), rng.randint(3, 16)
        d.point((x, y), fill=(104, 180, 76, 255))
    return outline(img, (18, 40, 20, 255))


def pew(pal=DAY, broken=False):
    img = Image.new("RGBA", (72, 30), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    wood, wood_d, wood_l = (150, 82, 40, 255), (96, 50, 24, 255), (190, 116, 60, 255)
    if broken:
        wood, wood_d, wood_l = (110, 70, 44, 255), (70, 44, 28, 255), (140, 96, 60, 255)
    gold = pal["gold"] + (255,)
    d.rectangle((2, 4, 69, 15), fill=wood)  # back
    d.line((2, 4, 69, 4), fill=wood_l)
    d.rectangle((2, 16, 69, 23), fill=wood_d)  # seat
    for x in (2, 66):
        d.rectangle((x, 2, x + 3, 27), fill=wood_d)
        d.rectangle((x, 1, x + 3, 3), fill=gold)
    for x in range(10, 64, 8):
        d.line((x, 6, x, 14), fill=wood_d)
    d.rectangle((33, 6, 38, 13), fill=gold)
    d.rectangle((35, 5, 36, 14), fill=pal["gold_light"] + (255,))
    if broken:
        d.polygon([(44, 0), (56, 0), (52, 30), (40, 30)], fill=(0, 0, 0, 0))
        d.line((44, 6, 40, 16), fill=wood_d, width=2)
    img = outline(img)
    return img


def statue(kind, pal=DAY):
    """A grey statue of a hero on a pedestal; kind picks what it holds."""
    img = Image.new("RGBA", (36, 60), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    st, st_d, st_l = (178, 182, 194, 255), (122, 126, 140, 255), (214, 218, 228, 255)
    # pedestal
    d.rectangle((4, 44, 31, 58), fill=st_d)
    d.rectangle((4, 44, 31, 47), fill=st)
    d.rectangle((8, 50, 27, 54), fill=pal["gold_dark"] + (255,))
    # body
    d.polygon([(11, 22), (25, 22), (27, 44), (9, 44)], fill=st)
    d.polygon([(18, 22), (25, 22), (27, 44), (18, 44)], fill=st_d)
    d.ellipse((12, 8, 24, 22), fill=st)
    d.chord((12, 14, 24, 22), 0, 180, fill=st_d)
    d.point((15, 14), fill=st_d)
    d.point((20, 14), fill=st_d)
    if kind == "sword":
        d.rectangle((27, 6, 28, 36), fill=st_l)
        d.rectangle((24, 30, 31, 31), fill=st_d)
        d.line((25, 26, 27, 30), fill=st, width=3)
    elif kind == "axe":
        d.rectangle((27, 10, 28, 40), fill=st_d)
        d.polygon([(28, 10), (34, 8), (34, 20), (28, 18)], fill=st_l)
    elif kind == "bow":
        d.arc((22, 8, 34, 40), 270, 90, fill=st_l, width=2)
        d.line((28, 9, 28, 39), fill=st_d)
    elif kind == "staff":
        d.rectangle((27, 4, 28, 42), fill=st_d)
        d.ellipse((24, 0, 31, 7), fill=(120, 180, 255, 255))
    elif kind == "shield":
        d.polygon([(2, 24), (12, 24), (12, 36), (7, 41), (2, 36)], fill=st_l)
        d.line((7, 26, 7, 38), fill=st_d)
    elif kind == "book":
        d.rectangle((13, 28, 23, 34), fill=st_l)
        d.line((18, 28, 18, 34), fill=st_d)
    img = outline(img)
    if kind == "staff":
        glow(img, (27, 3), 7, (120, 180, 255, 120))
    return img


def candelabra(pal=DAY):
    img = Image.new("RGBA", (22, 38), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    g, gd, gl = pal["gold"] + (255,), pal["gold_dark"] + (255,), pal["gold_light"] + (255,)
    d.ellipse((5, 34, 17, 37), fill=(0, 0, 0, 70))
    d.rectangle((10, 14, 11, 34), fill=g)
    d.rectangle((6, 32, 15, 35), fill=gd)
    d.arc((3, 6, 18, 20), 0, 180, fill=g, width=2)
    for x in (3, 10, 17):
        d.rectangle((x, 8, x + 1, 13), fill=(236, 230, 210, 255))
        d.rectangle((x - 1, 12, x + 2, 13), fill=gd)
        d.point((x, 6), fill=pal["candle"] + (255,))
        d.point((x, 5), fill=gl)
    img = outline(img)
    for x in (3, 10, 17):
        glow(img, (x, 5), 7, pal["candle"] + (150,))
    return img


def potted_plant():
    img = Image.new("RGBA", (26, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon([(6, 20), (20, 20), (18, 31), (8, 31)], fill=(200, 160, 70, 255))
    d.rectangle((5, 19, 21, 22), fill=(230, 186, 80, 255))
    leaf, leaf_d = (66, 150, 64, 255), (40, 104, 46, 255)
    for ang in range(-80, 260, 40):
        a = math.radians(ang)
        d.line((13, 19, 13 + 11 * math.cos(a), 12 - 9 * math.sin(a)), fill=leaf, width=3)
    d.ellipse((8, 6, 18, 18), fill=leaf_d)
    d.ellipse((9, 6, 16, 13), fill=leaf)
    return outline(img, (18, 40, 20, 255))


def altar_basin(pal=DAY):
    """Stone stand with a glowing blue basin and a golden cross, like the altar's sides."""
    img = Image.new("RGBA", (44, 52), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    st, st_d = (176, 180, 194, 255), (118, 122, 138, 255)
    g = pal["gold"] + (255,)
    d.rectangle((4, 22, 39, 49), fill=st)
    d.rectangle((24, 22, 39, 49), fill=st_d)
    d.rectangle((4, 22, 39, 25), fill=g)
    d.rectangle((10, 28, 33, 44), fill=(28, 70, 180, 255))
    paint_rune(img, (22, 36), 8, (90, 200, 255, 255))
    d = ImageDraw.Draw(img)
    d.rectangle((20, 0, 23, 20), fill=g)
    d.rectangle((14, 6, 29, 9), fill=g)
    d.point((21, 0), fill=pal["gold_light"] + (255,))
    img = outline(img)
    glow(img, (22, 36), 16, (90, 200, 255, 90))
    return img


def column(pal=DAY):
    img = Image.new("RGBA", (24, 70), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    st, st_d, st_l = (196, 200, 210, 255), (138, 142, 156, 255), (232, 234, 242, 255)
    d.ellipse((2, 64, 22, 69), fill=(0, 0, 0, 70))
    d.rectangle((2, 58, 21, 66), fill=st_d)
    d.rectangle((5, 10, 18, 58), fill=st)
    for x in (8, 12, 16):
        d.line((x, 12, x, 56), fill=st_d)
    d.line((6, 10, 6, 58), fill=st_l)
    d.rectangle((1, 2, 22, 10), fill=st)
    d.rectangle((1, 8, 22, 10), fill=pal["gold"] + (255,))
    return outline(img)


def rubble():
    img = Image.new("RGBA", (34, 20), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rng = random.Random(5)
    for _ in range(9):
        x, y, r = rng.randint(4, 28), rng.randint(6, 15), rng.randint(3, 6)
        c = jitter((96, 90, 108), rng, 12)
        d.polygon([(x - r, y + r // 2), (x - r // 2, y - r), (x + r, y - r // 3), (x + r // 2, y + r)], fill=c)
    return outline(img)


def coffin_tomb(pal=NIGHT):
    img = Image.new("RGBA", (40, 28), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    st, st_d = (110, 104, 124, 255), (72, 66, 86, 255)
    d.rectangle((2, 6, 37, 26), fill=st_d)
    d.rectangle((2, 4, 37, 18), fill=st)
    d.rectangle((18, 6, 21, 16), fill=pal["carpet_mark"] + (255,))
    d.rectangle((13, 9, 26, 11), fill=pal["carpet_mark"] + (255,))
    return outline(img)


def broken_statue(pal=NIGHT):
    img = statue("sword", pal)
    d = ImageDraw.Draw(img)
    d.polygon([(10, 0), (36, 0), (36, 24), (20, 18), (8, 22)], fill=(0, 0, 0, 0))
    return img
