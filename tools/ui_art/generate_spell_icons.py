"""Draws the spell, level-up and permanent upgrade icons (64x64 pixel art).

Run from the project root:  python3 tools/ui_art/generate_spell_icons.py [--sheet out.png]
Writes abilities/spells/<class>/icons/<spell>.png (next to the spell's data),
abilities/icons/upgrades/<id>.png and
abilities/icons/meta/<id>.png. Everything is drawn here with shapes, so the art is
the project's own. Spells that last a while get an hourglass in the corner (TIMED).
"""
import math, os
from PIL import Image, ImageDraw, ImageFont

N = 32
import sys
ICON_ROOT = "abilities/icons"

INK = (16, 10, 14, 255)
WHITE = (255, 250, 236, 255)

# background palettes per element: (top, middle, bottom, glow)
PAL = {
    "physical": ((112, 92, 86), (82, 64, 62), (54, 40, 42), (150, 128, 112)),
    "fire":     ((168, 64, 30), (120, 38, 22), (74, 20, 16), (232, 132, 48)),
    "energy":   ((112, 62, 168), (78, 40, 128), (46, 22, 82), (176, 128, 240)),
    "ice":      ((58, 118, 170), (38, 82, 134), (22, 48, 88), (128, 196, 236)),
    "earth":    ((70, 120, 50), (46, 86, 36), (28, 54, 24), (140, 190, 82)),
    "holy":     ((176, 140, 56), (132, 100, 38), (86, 62, 24), (246, 214, 120)),
    "death":    ((86, 40, 70), (60, 24, 50), (34, 12, 30), (150, 70, 120)),
    "heal":     ((52, 132, 104), (34, 96, 76), (20, 60, 48), (130, 222, 170)),
    "buff":     ((140, 96, 40), (102, 66, 28), (64, 40, 18), (236, 180, 84)),
    "guard":    ((60, 84, 124), (42, 58, 92), (26, 36, 60), (140, 168, 214)),
}

STEEL = [(232, 236, 244), (180, 188, 204), (126, 134, 152), (78, 84, 100)]
GOLD = [(255, 236, 150), (236, 188, 80), (176, 124, 42), (110, 72, 24)]
WOOD = [(176, 116, 64), (132, 82, 42), (90, 54, 28)]
RED = [(255, 150, 140), (226, 58, 58), (150, 24, 34)]
GREEN = [(190, 240, 130), (110, 196, 70), (56, 128, 40)]
CYAN = [(236, 252, 255), (160, 226, 250), (80, 168, 220), (40, 104, 160)]
FIRE = [(255, 246, 170), (255, 196, 64), (240, 112, 32), (180, 44, 20)]
VIOLET = [(250, 236, 255), (214, 168, 255), (150, 92, 226), (90, 46, 160)]
BONE = [(248, 240, 220), (206, 194, 168), (140, 128, 108)]
ROCK = [(184, 160, 122), (138, 112, 82), (92, 72, 52)]



class ScaledDraw:
    """Draws in the 32-unit design space onto a larger canvas."""
    def __init__(self, im, k):
        self.d = ImageDraw.Draw(im); self.k = k; self.o = 0.0
    def _p(self, pts):
        k, o = self.k, self.o
        if isinstance(pts, (list, tuple)) and pts and isinstance(pts[0], (list, tuple)):
            return [((x + o) * k + k / 2, (y + o) * k + k / 2) for x, y in pts]
        x0, y0, x1, y1 = pts
        return [(x0 + o) * k, (y0 + o) * k, (x1 + o + 1) * k - 1, (y1 + o + 1) * k - 1]
    def line(self, pts, fill=None, width=1):
        self.d.line(self._p(list(pts)), fill=fill, width=max(1, int(width * self.k)), joint="curve")
    def polygon(self, pts, fill=None):
        self.d.polygon(self._p(list(pts)), fill=fill)
    def ellipse(self, box, fill=None, outline=None, width=1):
        self.d.ellipse(self._p(box), fill=fill, outline=outline, width=max(1, int(width * self.k)))
    def arc(self, box, a0, a1, fill=None, width=1):
        self.d.arc(self._p(box), a0, a1, fill=fill, width=max(1, int(width * self.k)))
    def rectangle(self, box, fill=None, outline=None):
        self.d.rectangle(self._p(box), fill=fill, outline=outline)
    def point(self, p, fill=None):
        x, y = p; k = self.k; x += self.o; y += self.o
        self.d.rectangle([x * k, y * k, (x + 1) * k - 1, (y + 1) * k - 1], fill=fill)


BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def tile(element, n):
    """Framed background at final size n (32 or 64), dithered radial light."""
    im = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    top, mid, bot, glow = PAL[element]
    u = n / 32.0
    cx, cy = n / 2, n * 0.46
    steps = [bot, mid, top, glow]
    p = im.load()
    for y in range(n):
        for x in range(n):
            dist = math.hypot(x + 0.5 - cx, (y + 0.5 - cy) * 1.05) / (n * 0.62)
            v = max(0.0, 1.0 - dist) * 3.0 + (1 - y / n) * 0.35
            i = int(v); f = v - i
            thr = (BAYER[y % 4][x % 4] + 0.5) / 16
            if f > thr: i += 1
            i = max(0, min(3, i))
            c = steps[i]
            if i == 3: c = lerp(top, glow, 0.55)
            p[x, y] = c + (255,)
    d = ImageDraw.Draw(im)
    b = max(1, int(u))
    # vignette edge inside frame
    d.rectangle([3 * b, 3 * b, n - 3 * b - 1, n - 3 * b - 1], outline=lerp(bot, (0, 0, 0), 0.35) + (255,), width=b)
    # frame layers
    dark = INK
    hi, mid_b, lo = (246, 214, 132), (198, 148, 70), (112, 70, 28)
    d.rectangle([0, 0, n - 1, n - 1], outline=dark, width=b)
    d.rectangle([b, b, n - b - 1, n - b - 1], outline=mid_b + (255,), width=b)
    d.line([(b, b), (n - b - 1, b)], fill=hi + (255,), width=b)
    d.line([(b, b), (b, n - b - 1)], fill=hi + (255,), width=b)
    d.line([(b, n - b - 1), (n - b - 1, n - b - 1)], fill=lo + (255,), width=b)
    d.line([(n - b - 1, b), (n - b - 1, n - b - 1)], fill=lo + (255,), width=b)
    d.rectangle([2 * b, 2 * b, n - 2 * b - 1, n - 2 * b - 1], outline=(52, 30, 14, 255), width=b)
    if n >= 64:
        # rivets in the corners
        for rx, ry in ((4, 4), (n - 6, 4), (4, n - 6), (n - 6, n - 6)):
            d.rectangle([rx, ry, rx + 1, ry + 1], fill=hi + (255,))
            d.point((rx + 1, ry + 1), fill=lo + (255,))
    for x, y in ((0, 0), (n - 1, 0), (0, n - 1), (n - 1, n - 1)):
        for dx in range(b):
            for dy in range(b):
                im.putpixel((min(n - 1, x + (dx if x == 0 else -dx)), min(n - 1, y + (dy if y == 0 else -dy))), (0, 0, 0, 0))
    return im


SS = 8  # supersampling: glyphs are drawn 8x larger than final


def glyph_layer(fn, n):
    k = n / 32.0 * SS
    big = Image.new("RGBA", (int(32 * k), int(32 * k)), (0, 0, 0, 0))
    fn(ScaledDraw(big, k))
    # downsample colour by box filter, then make alpha hard (pixel-art edges)
    small = big.resize((n, n), Image.BOX)
    r, g, b, a = small.split()
    # un-premultiply-ish: recolour semi-transparent pixels from nearest-neighbour sample
    nn = big.resize((n, n), Image.NEAREST)
    out = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    sp, np_, op = small.load(), nn.load(), out.load()
    for y in range(n):
        for x in range(n):
            al = sp[x, y][3]
            if al >= 110:
                c = np_[x, y] if np_[x, y][3] > 0 else sp[x, y]
                keep = 255 if c[3] >= 200 else c[3]
                op[x, y] = c[:3] + (keep,)
    return out


def shade(g, n):
    a = g.load()
    out = g.copy(); o = out.load()
    def solid(xx, yy): return 0 <= xx < n and 0 <= yy < n and a[xx, yy][3] >= 200
    ys = [y for y in range(n) for x in range(n) if a[x, y][3] >= 200]
    if not ys: return out
    ytop, ybot = min(ys), max(ys)
    for y in range(n):
        for x in range(n):
            c = a[x, y]
            if c[3] < 200: continue
            t = (y - ytop) / max(1, ybot - ytop)
            col = lerp(c, (255, 250, 236), 0.10 * (1 - t)) if t < 0.5 else lerp(c, (12, 8, 14), 0.14 * (t - 0.5) * 2)
            if not solid(x - 1, y) or not solid(x, y - 1):
                if not solid(x - 1, y - 1):
                    col = lerp(col, (255, 252, 240), 0.30)
            elif not solid(x + 1, y) or not solid(x, y + 1) or not solid(x + 1, y + 1):
                col = lerp(col, (10, 6, 12), 0.34)
            elif n >= 64 and (not solid(x + 2, y) or not solid(x, y + 2)):
                col = lerp(col, (10, 6, 12), 0.15)
            o[x, y] = col + (c[3],)
    return out


def compose(base, g, n):
    u = max(1, n // 32)
    inner = 3 * u
    mask = Image.new("L", (n, n), 0)
    ImageDraw.Draw(mask).rectangle([inner, inner, n - inner - 1, n - inner - 1], fill=255)
    alpha = g.split()[3]
    # drop shadow
    sh = Image.new("RGBA", (n, n), (8, 4, 10, 0))
    sh.putalpha(alpha.point(lambda v: 120 if v > 0 else 0))
    sh = sh.transform((n, n), Image.AFFINE, (1, 0, -u, 0, 1, -u))
    sh.putalpha(Image.composite(sh.split()[3], Image.new("L", (n, n), 0), mask))
    base.alpha_composite(sh)
    # outline
    ap = alpha.load()
    ol = Image.new("RGBA", (n, n), (0, 0, 0, 0)); o = ol.load()
    for y in range(n):
        for x in range(n):
            if ap[x, y]: continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                xx, yy = x + dx, y + dy
                if 0 <= xx < n and 0 <= yy < n and ap[xx, yy] > 150:
                    o[x, y] = INK; break
    ol.putalpha(Image.composite(ol.split()[3], Image.new("L", (n, n), 0), mask))
    base.alpha_composite(ol)
    g2 = shade(g, n)
    g2.putalpha(Image.composite(g2.split()[3], Image.new("L", (n, n), 0), mask))
    base.alpha_composite(g2)
    return base


def layer():
    raise RuntimeError("unused")


def outlined(base, g):
    raise RuntimeError("unused")


def poly(d, pts, c):
    d.polygon(pts, fill=c + (255,) if len(c) == 3 else c)


def px(d, pts, c):
    for p in pts:
        d.point(p, fill=c + (255,))


# ---------- glyph pieces ----------
def sword(d, x0, y0, x1, y1, w=1):
    """Diagonal sword from hilt (x0,y0) to tip (x1,y1)."""
    dx, dy = x1 - x0, y1 - y0
    L = math.hypot(dx, dy)
    ux, uy = dx / L, dy / L
    nx, ny = -uy, ux
    hx, hy = x0 + ux * 5, y0 + uy * 5           # guard position
    d.line([(hx, hy), (x1, y1)], fill=STEEL[1] + (255,), width=2 + w - 1)
    d.line([(hx + nx * 0.5, hy + ny * 0.5), (x1, y1)], fill=STEEL[0] + (255,), width=1)
    d.line([(hx - nx * 4, hy - ny * 4), (hx + nx * 4, hy + ny * 4)], fill=GOLD[1] + (255,), width=2)
    d.line([(x0, y0), (hx, hy)], fill=WOOD[1] + (255,), width=2)
    d.point((x0, y0), fill=GOLD[0] + (255,))


def arc(d, box, a0, a1, c, w=2):
    d.arc(box, a0, a1, fill=c + (255,), width=w)


def cross(d, cx, cy, s, c, hi):
    t = max(2, s // 2)
    d.rectangle([cx - t // 2, cy - s, cx + (t - 1) // 2 + 1, cy + s], fill=c + (255,))
    d.rectangle([cx - s, cy - t // 2, cx + s, cy + (t - 1) // 2 + 1], fill=c + (255,))
    d.line([(cx - t // 2, cy - s), (cx - t // 2, cy + s)], fill=hi + (255,))
    d.line([(cx - s, cy - t // 2), (cx + s, cy - t // 2)], fill=hi + (255,))


def heart(d, cx, cy, s, cols):
    r = s // 2
    d.ellipse([cx - s, cy - r - 1, cx, cy + r - 1], fill=cols[1] + (255,))
    d.ellipse([cx, cy - r - 1, cx + s, cy + r - 1], fill=cols[1] + (255,))
    poly(d, [(cx - s, cy), (cx + s, cy), (cx, cy + s + 1)], cols[1])
    d.ellipse([cx - s + 2, cy - r + 1, cx - s + 4, cy - r + 3], fill=cols[0] + (255,))
    poly(d, [(cx + 1, cy + s), (cx + s, cy + 1), (cx + s, cy + 3), (cx + 1, cy + s + 1)], cols[2])


def shield(d, cx, cy, w, h, face, rim):
    pts = [(cx - w, cy - h), (cx + w, cy - h), (cx + w, cy + 1), (cx, cy + h), (cx - w, cy + 1)]
    poly(d, pts, rim)
    pts2 = [(cx - w + 2, cy - h + 2), (cx + w - 2, cy - h + 2), (cx + w - 2, cy), (cx, cy + h - 3), (cx - w + 2, cy)]
    poly(d, pts2, face)
    d.line([(cx - w + 2, cy - h + 2), (cx - w + 2, cy)], fill=WHITE)


def arrow_up(d, cx, cy, c=GREEN):
    poly(d, [(cx, cy - 4), (cx + 4, cy), (cx + 1, cy), (cx + 1, cy + 4), (cx - 1, cy + 4), (cx - 1, cy), (cx - 4, cy)], c[1])
    d.line([(cx, cy - 3), (cx - 3, cy)], fill=c[0] + (255,))


def bolt(d, pts, c=VIOLET):
    poly(d, pts, c[1])
    d.line(pts[:2], fill=c[0] + (255,))


def flame(d, cx, by, h, w, cols=FIRE):
    poly(d, [(cx, by - h), (cx + w, by - h // 3), (cx + w - 1, by), (cx - w + 1, by), (cx - w, by - h // 3)], cols[2])
    poly(d, [(cx, by - h + 3), (cx + w - 2, by - h // 3), (cx + w - 3, by), (cx - w + 3, by), (cx - w + 2, by - h // 3)], cols[1])
    poly(d, [(cx, by - h // 2), (cx + 2, by - 2), (cx - 2, by - 2)], cols[0])


def skull(d, cx, cy, s=6):
    d.ellipse([cx - s, cy - s, cx + s, cy + s - 1], fill=BONE[1] + (255,))
    d.rectangle([cx - s + 2, cy + s - 3, cx + s - 2, cy + s + 2], fill=BONE[1] + (255,))
    d.ellipse([cx - s + 1, cy - s + 1, cx - 1, cy - s + 3], fill=BONE[0] + (255,))
    e = max(2, s // 3)
    d.rectangle([cx - e - 2, cy - 1, cx - 2, cy + e - 1], fill=INK)
    d.rectangle([cx + 2, cy - 1, cx + e + 2, cy + e - 1], fill=INK)
    d.point((cx, cy + e), fill=INK)
    for x in range(cx - s + 3, cx + s - 2, 2):
        d.line([(x, cy + s), (x, cy + s + 2)], fill=BONE[2] + (255,))


def snowflake(d, cx, cy, r):
    for k in range(3):
        a = k * math.pi / 3
        dx, dy = math.cos(a) * r, math.sin(a) * r
        d.line([(cx - dx, cy - dy), (cx + dx, cy + dy)], fill=CYAN[1] + (255,), width=2)
        for sgn in (1, -1):
            bx, by = cx + sgn * dx * 0.6, cy + sgn * dy * 0.6
            for t in (a + 0.7, a - 0.7):
                d.line([(bx, by), (bx + sgn * math.cos(t) * 3, by + sgn * math.sin(t) * 3)], fill=CYAN[0] + (255,))
    d.ellipse([cx - 2, cy - 2, cx + 2, cy + 2], fill=WHITE)


def shard(d, x, y, h, w, cols=CYAN):
    poly(d, [(x, y - h), (x + w, y), (x, y + 2), (x - w, y)], cols[2])
    poly(d, [(x, y - h), (x, y + 2), (x - w, y)], cols[1])
    d.line([(x, y - h + 1), (x, y)], fill=cols[0] + (255,))


def leaf(d, cx, cy, s, cols=GREEN, ang=-0.6):
    ca, sa = math.cos(ang), math.sin(ang)
    def rot(x, y): return (cx + x * ca - y * sa, cy + x * sa + y * ca)
    pts = [rot(-s, 0), rot(-s / 2, -s / 2.2), rot(s / 2, -s / 2.2), rot(s, 0), rot(s / 2, s / 2.2), rot(-s / 2, s / 2.2)]
    poly(d, pts, cols[1])
    poly(d, [rot(-s, 0), rot(-s / 2, -s / 2.2), rot(s / 2, -s / 2.2), rot(s, 0)], cols[0])
    d.line([rot(-s - 2, 0), rot(s, 0)], fill=cols[2] + (255,))


def rock(d, cx, cy, s):
    poly(d, [(cx - s, cy), (cx - s // 2, cy - s), (cx + s // 2, cy - s), (cx + s, cy - 1), (cx + s // 2, cy + s - 1), (cx - s // 2, cy + s - 1)], ROCK[1])
    poly(d, [(cx - s, cy), (cx - s // 2, cy - s), (cx + s // 2, cy - s), (cx, cy - 1)], ROCK[0])
    poly(d, [(cx + s // 2, cy + s - 1), (cx + s, cy - 1), (cx + 1, cy + 1)], ROCK[2])


def boot(d, cx, cy):
    poly(d, [(cx - 3, cy - 8), (cx + 3, cy - 8), (cx + 3, cy + 3), (cx + 9, cy + 4), (cx + 9, cy + 8), (cx - 4, cy + 8)], WOOD[1])
    d.line([(cx - 3, cy - 8), (cx - 3, cy + 7)], fill=WOOD[0] + (255,))
    d.rectangle([cx - 4, cy - 9, cx + 4, cy - 7], fill=GOLD[1] + (255,))
    d.line([(cx - 4, cy + 8), (cx + 9, cy + 8)], fill=WOOD[2] + (255,))
    # wing
    for i, L in enumerate((9, 7, 5)):
        y = cy - 5 + i * 3
        poly(d, [(cx - 4, y), (cx - 4 - L, y - 3), (cx - 4 - L + 2, y + 1), (cx - 4, y + 2)], WHITE[:3] if i == 0 else (220, 226, 236))


def axe_head(d, cx, cy, ang=0.0):
    ca, sa = math.cos(ang), math.sin(ang)
    def rot(x, y): return (cx + x * ca - y * sa, cy + x * sa + y * ca)
    d.line([rot(-9, 9), rot(5, -5)], fill=WOOD[1] + (255,), width=2)
    poly(d, [rot(1, -8), rot(8, -9), rot(10, -3), rot(8, 3), rot(4, 1)], STEEL[1])
    poly(d, [rot(8, -9), rot(10, -3), rot(8, 3), rot(9, -3)], STEEL[0])
    poly(d, [rot(1, -8), rot(4, 1), rot(2, -2)], STEEL[3])


def anvil(d, cx, cy):
    poly(d, [(cx - 11, cy - 5), (cx + 8, cy - 5), (cx + 11, cy - 3), (cx + 8, cy - 1), (cx - 6, cy - 1), (cx - 11, cy - 3)], STEEL[2])
    d.line([(cx - 10, cy - 5), (cx + 8, cy - 5)], fill=STEEL[0] + (255,))
    poly(d, [(cx - 4, cy - 1), (cx + 4, cy - 1), (cx + 3, cy + 4), (cx - 3, cy + 4)], STEEL[3])
    poly(d, [(cx - 7, cy + 4), (cx + 7, cy + 4), (cx + 8, cy + 8), (cx - 8, cy + 8)], STEEL[2])
    d.line([(cx - 7, cy + 4), (cx + 7, cy + 4)], fill=STEEL[1] + (255,))


def star(d, cx, cy, r, c=GOLD):
    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        rr = r if i % 2 == 0 else r * 0.45
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    poly(d, pts, c[1])
    poly(d, [pts[9], pts[0], pts[1], (cx, cy)], c[0])


def sparkle(d, x, y, c=WHITE):
    d.point((x, y), fill=c if len(c) == 4 else c + (255,))
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        d.point((x + dx, y + dy), fill=(c[:3]) + (170,))


def rings(d, cx, cy, radii, c, w=1):
    for r in radii:
        d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=c + (255,), width=w)


def bow(d):
    arc(d, [6, 4, 22, 28], 270, 90, WOOD[1], 2)
    d.line([(14, 5), (14, 27)], fill=(236, 230, 210, 255))



def hourglass(d):
    """Small hourglass badge in the bottom-right corner, for timed spells."""
    d.ellipse([18, 18, 29, 29], fill=(34, 22, 14, 255), outline=GOLD[1] + (255,), width=1)
    d.rectangle([20, 20, 27, 21], fill=GOLD[1] + (255,))
    d.rectangle([20, 26, 27, 27], fill=GOLD[1] + (255,))
    d.line([(20, 20), (27, 20)], fill=GOLD[0] + (255,), width=1)
    glass = (196, 232, 246, 255)
    poly(d, [(21, 22), (26, 22), (24, 24), (23, 24)], glass)
    poly(d, [(23, 24), (24, 24), (26, 26), (21, 26)], glass)
    poly(d, [(22, 22), (25, 22), (24, 23), (23, 23)], GOLD[1])      # sand left on top
    poly(d, [(22, 26), (25, 26), (24, 25), (23, 25)], GOLD[1])      # sand fallen
    d.line([(23.5, 23.5), (23.5, 25)], fill=GOLD[0] + (255,), width=0.5)


TIMED = {"utamo_tempo", "utito_tempo", "utori_con", "utori_hur", "exori_kor_tempo",
         "exori_moe_tempo", "utamo_vita", "utito_dru", "utura_sio"}

# ---------- the icons ----------
ICONS = []
def icon(key, name, group, element):
    def deco(fn):
        ICONS.append((key, name, group, element, fn)); return fn
    return deco

K, P, S, D, U, M = "Cavaleiro (Knight)", "Paladino (Paladin)", "Feiticeiro (Sorcerer)", "Druida (Druid)", "Tela de subir de nível", "Melhorias permanentes"

@icon("exori", "Exori", K, "physical")
def _(d):
    arc(d, [5, 5, 26, 26], 200, 340, STEEL[0], 2); arc(d, [5, 5, 26, 26], 20, 160, STEEL[1], 2)
    sword(d, 10, 22, 22, 9)

@icon("exori_gran", "Exori Gran", K, "physical")
def _(d):
    arc(d, [4, 4, 27, 27], 190, 350, STEEL[0], 2); arc(d, [4, 4, 27, 27], 10, 170, STEEL[0], 2)
    arc(d, [8, 8, 23, 23], 200, 340, STEEL[1], 1); arc(d, [8, 8, 23, 23], 20, 160, STEEL[1], 1)
    sword(d, 9, 23, 23, 8)
    px(d, [(5, 9), (26, 22), (25, 6)], WHITE[:3])

@icon("exori_mas", "Exori Mas", K, "physical")
def _(d):
    rings(d, 16, 16, (12,), STEEL[1], 1); rings(d, 16, 16, (9,), STEEL[0], 1); rings(d, 16, 16, (6,), RED[1], 1)
    sword(d, 16, 23, 16, 6)

@icon("exori_ico", "Exori Ico", K, "physical")
def _(d):
    sword(d, 7, 24, 24, 7)
    d.line([(11, 6), (26, 21)], fill=RED[1] + (255,), width=1)
    px(d, [(25, 21), (24, 22), (26, 20)], RED[0])

@icon("exura_ico", "Exura Ico", K, "heal")
def _(d):
    cross(d, 16, 16, 8, RED[1], RED[0])

@icon("exura_med_ico", "Exura Med Ico", K, "heal")
def _(d):
    cross(d, 16, 16, 9, RED[1], RED[0])
    for p in ((6, 7), (25, 8), (7, 25), (25, 24)): sparkle(d, *p)

@icon("exeta_res", "Exeta Res", K, "physical")
def _(d):
    for a in range(0, 360, 45):
        r = math.radians(a)
        d.line([(16 + math.cos(r) * 7, 16 + math.sin(r) * 7), (16 + math.cos(r) * 12, 16 + math.sin(r) * 12)], fill=RED[1] + (255,), width=1)
    d.rectangle([14, 8, 17, 19], fill=GOLD[1] + (255,)); d.line([(14, 8), (14, 19)], fill=GOLD[0] + (255,))
    d.rectangle([14, 22, 17, 24], fill=GOLD[1] + (255,))

@icon("utamo_tempo", "Utamo Tempo", K, "guard")
def _(d):
    shield(d, 16, 15, 9, 11, STEEL[1], GOLD[2])
    cross(d, 16, 13, 4, GOLD[1], GOLD[0])

@icon("utito_tempo", "Utito Tempo", K, "buff")
def _(d):
    sword(d, 7, 25, 22, 10); sword(d, 25, 25, 10, 10)
    arrow_up(d, 16, 8, RED)

@icon("exevo_mas_san", "Exevo Mas San", P, "holy")
def _(d):
    for a in range(0, 360, 30):
        r = math.radians(a); L = 13 if a % 60 == 0 else 10
        d.line([(16, 16), (16 + math.cos(r) * L, 16 + math.sin(r) * L)], fill=GOLD[0] + (255,), width=1)
    d.ellipse([10, 10, 22, 22], fill=GOLD[1] + (255,)); d.ellipse([12, 12, 18, 18], fill=WHITE)

@icon("exori_con", "Exori Con", P, "physical")
def _(d):
    d.line([(6, 26), (24, 8)], fill=WOOD[0] + (255,), width=2)
    poly(d, [(26, 6), (19, 8), (24, 13)], STEEL[0])
    poly(d, [(6, 26), (5, 21), (8, 23)], (230, 230, 240)); poly(d, [(6, 26), (11, 27), (9, 24)], (200, 200, 214))
    for p in ((12, 11), (21, 22), (9, 16)): sparkle(d, *p, c=(200, 230, 255))

@icon("exori_san", "Exori San", P, "holy")
def _(d):
    d.line([(6, 26), (17, 15)], fill=GOLD[2] + (120,), width=3)
    star(d, 20, 12, 8)

@icon("exura_san", "Exura San", P, "heal")
def _(d):
    cross(d, 16, 16, 8, GOLD[1], GOLD[0])

@icon("exura_gran_san", "Exura Gran San", P, "heal")
def _(d):
    rings(d, 16, 16, (12,), GOLD[0], 1)
    cross(d, 16, 16, 9, GOLD[1], GOLD[0])
    for p in ((6, 6), (26, 6), (6, 26), (26, 26)): sparkle(d, *p)

@icon("utori_con", "Utori Con", P, "buff")
def _(d):
    bow(d)
    d.line([(8, 16), (23, 16)], fill=STEEL[0] + (255,)); poly(d, [(26, 16), (22, 13), (22, 19)], STEEL[0])
    arrow_up(d, 23, 8, RED)

@icon("utori_hur", "Utori Hur", P, "energy")
def _(d):
    boot(d, 17, 15)
    for p in ((24, 6), (26, 12)): sparkle(d, *p)

@icon("exevo_flam_hur", "Exevo Flam Hur", S, "fire")
def _(d):
    flame(d, 9, 24, 10, 4); flame(d, 16, 24, 15, 5); flame(d, 23, 24, 11, 4)

@icon("exevo_gran_mas_flam", "Exevo Gran Mas Flam", S, "fire")
def _(d):
    d.ellipse([5, 5, 26, 26], fill=FIRE[3] + (255,)); d.ellipse([8, 8, 23, 23], fill=FIRE[2] + (255,))
    d.ellipse([11, 11, 20, 20], fill=FIRE[1] + (255,)); d.ellipse([13, 13, 18, 18], fill=FIRE[0] + (255,))
    for a in range(0, 360, 45):
        r = math.radians(a); x, y = 16 + math.cos(r) * 12, 16 + math.sin(r) * 12
        d.point((x, y), fill=FIRE[1] + (255,))

@icon("exevo_gran_mas_vis", "Exevo Gran Mas Vis", S, "energy")
def _(d):
    bolt(d, [(11, 4), (6, 15), (10, 15), (7, 27), (15, 12), (11, 12), (14, 4)])
    bolt(d, [(22, 4), (17, 15), (21, 15), (18, 27), (26, 12), (22, 12), (25, 4)])

@icon("exevo_max_mort", "Exevo Max Mort", S, "death")
def _(d):
    rings(d, 16, 16, (12,), (190, 90, 160), 1)
    skull(d, 16, 14, 8)

@icon("exevo_mort_ora", "Exevo Mort Ora", S, "death")
def _(d):
    d.line([(5, 27), (15, 17)], fill=(180, 80, 150, 255), width=3)
    d.line([(7, 27), (15, 19)], fill=(120, 40, 100, 255), width=1)
    skull(d, 20, 12, 6)

@icon("exevo_vis_hur", "Exevo Vis Hur", S, "energy")
def _(d):
    bolt(d, [(4, 12), (16, 9), (15, 14), (28, 11), (16, 22), (17, 17), (4, 20)])

@icon("exori_kor_tempo", "Exori Kor Tempo", S, "energy")
def _(d):
    rings(d, 16, 16, (12, 8), VIOLET[1], 1); rings(d, 16, 16, (4,), VIOLET[0], 2)
    for p in ((5, 16), (27, 16), (16, 5), (16, 27)): sparkle(d, *p, c=VIOLET[0])

@icon("exori_moe_tempo", "Exori Moe Tempo", S, "death")
def _(d):
    pts = [(16 + math.cos(t) * t * 1.5, 16 + math.sin(t) * t * 1.5) for t in [i * 0.25 for i in range(1, 36)]]
    d.line(pts, fill=(214, 120, 190, 255), width=2)
    d.ellipse([14, 14, 18, 18], fill=BONE[0] + (255,))

@icon("exura_vita", "Exura Vita", S, "heal")
def _(d):
    heart(d, 16, 14, 8, RED)

@icon("utamo_vita", "Utamo Vita", S, "guard")
def _(d):
    d.ellipse([5, 5, 26, 26], outline=(160, 200, 255, 255), width=2)
    d.ellipse([8, 8, 23, 23], fill=(120, 160, 240, 90))
    d.arc([8, 7, 22, 21], 200, 280, fill=WHITE, width=1)
    cross(d, 16, 16, 4, (160, 200, 255), WHITE[:3])

@icon("exevo_frigo_hur", "Exevo Frigo Hur", D, "ice")
def _(d):
    shard(d, 9, 22, 10, 3); shard(d, 16, 23, 15, 4); shard(d, 23, 22, 11, 3)

@icon("exevo_gran_frigo_hur", "Exevo Gran Frigo Hur", D, "ice")
def _(d):
    shard(d, 7, 22, 9, 3); shard(d, 13, 23, 15, 4); shard(d, 20, 23, 17, 4); shard(d, 26, 22, 10, 3)

@icon("exevo_gran_mas_frigo", "Exevo Gran Mas Frigo", D, "ice")
def _(d):
    snowflake(d, 16, 16, 11)

@icon("exevo_gran_mas_tera", "Exevo Gran Mas Tera", D, "earth")
def _(d):
    rock(d, 10, 11, 5); rock(d, 22, 12, 4); rock(d, 16, 21, 6)
    leaf(d, 24, 23, 4); leaf(d, 8, 22, 3, ang=0.6)

@icon("exevo_tera_hur", "Exevo Tera Hur", D, "earth")
def _(d):
    leaf(d, 10, 20, 6, ang=-1.1); leaf(d, 17, 14, 7, ang=-0.8); leaf(d, 23, 20, 5, ang=-0.4)

@icon("exura_gran_mas_res", "Exura Gran Mas Res", D, "heal")
def _(d):
    cross(d, 16, 16, 7, GREEN[1], GREEN[0])
    for cx, cy in ((7, 7), (25, 7), (7, 25), (25, 25)): cross(d, cx, cy, 3, GREEN[1], GREEN[0])

@icon("exura_sio", "Exura Sio", D, "heal")
def _(d):
    cross(d, 13, 18, 7, GREEN[1], GREEN[0])
    poly(d, [(27, 6), (20, 7), (25, 12)], WHITE[:3]); d.line([(18, 14), (24, 8)], fill=WHITE, width=2)

@icon("utito_dru", "Utito Dru", D, "buff")
def _(d):
    leaf(d, 13, 18, 9, ang=-0.9)
    arrow_up(d, 23, 9, RED)

@icon("utura_sio", "Utura Sio", D, "heal")
def _(d):
    heart(d, 16, 15, 6, GREEN)
    d.arc([4, 4, 27, 27], 200, 330, fill=GREEN[0] + (255,), width=2)
    d.arc([4, 4, 27, 27], 20, 150, fill=GREEN[0] + (255,), width=2)
    poly(d, [(27, 11), (23, 9), (26, 14)], GREEN[0]); poly(d, [(5, 21), (9, 23), (6, 18)], GREEN[0])

@icon("upgrade_axe", "Axe (machado giratório)", U, "physical")
def _(d):
    arc(d, [4, 4, 27, 27], 200, 320, STEEL[0], 1); arc(d, [4, 4, 27, 27], 20, 140, STEEL[0], 1)
    axe_head(d, 15, 17)

@icon("upgrade_axe_damage", "Axe Damage (dano do machado)", U, "buff")
def _(d):
    axe_head(d, 13, 19)
    arrow_up(d, 23, 9, RED)

@icon("upgrade_anvil", "Anvil (bigorna que cai)", U, "physical")
def _(d):
    anvil(d, 16, 18)
    for x in (9, 16, 23): d.line([(x, 4), (x, 9)], fill=WHITE, width=1)

@icon("upgrade_player_speed", "Move Speed (velocidade)", U, "buff")
def _(d):
    boot(d, 17, 15)
    for y in (22, 25): d.line([(4, y), (9, y)], fill=WHITE)

@icon("meta_experience_gain", "Increase Experience (mais experiência)", M, "energy")
def _(d):
    star(d, 15, 16, 10)
    cross(d, 24, 8, 3, GREEN[1], GREEN[0])

@icon("meta_health_regeneration", "Health Regeneration (regenerar vida)", M, "heal")
def _(d):
    heart(d, 15, 15, 7, RED)
    cross(d, 24, 8, 3, GREEN[1], GREEN[0])



# ---------- higher-detail versions of the pieces (override the simple ones) ----------
def sword(d, x0, y0, x1, y1, w=1):
    dx, dy = x1 - x0, y1 - y0
    L = math.hypot(dx, dy); ux, uy = dx / L, dy / L; nx, ny = -uy, ux
    def P(t, o=0.0): return (x0 + ux * t + nx * o, y0 + uy * t + ny * o)
    g = 5.0
    bw = 1.4 + 0.3 * (w - 1)
    # blade: dark edge, light edge, fuller
    poly(d, [P(g, -bw), P(L - 2.2, -bw), P(L, 0), P(L - 2.2, bw), P(g, bw)], STEEL[2])
    poly(d, [P(g, -bw), P(L - 2.2, -bw), P(L, 0), P(L - 2.2, 0), P(g, 0)], STEEL[0])
    d.line([P(g + 1, 0.15), P(L - 3, 0.15)], fill=STEEL[3] + (255,), width=0.5)
    # guard with gem
    poly(d, [P(g - 0.8, -4.2), P(g + 0.8, -4.2), P(g + 0.8, 4.2), P(g - 0.8, 4.2)], GOLD[2])
    poly(d, [P(g - 0.8, -4.2), P(g + 0.2, -4.2), P(g + 0.2, 4.2), P(g - 0.8, 4.2)], GOLD[1])
    d.ellipse([P(g, 0)[0] - 0.9, P(g, 0)[1] - 0.9, P(g, 0)[0] + 0.9, P(g, 0)[1] + 0.9], fill=RED[1] + (255,))
    # grip with wraps and pommel
    poly(d, [P(1.2, -0.9), P(g - 0.8, -0.9), P(g - 0.8, 0.9), P(1.2, 0.9)], WOOD[1])
    for t in (2.0, 3.2):
        d.line([P(t, -0.9), P(t + 0.4, 0.9)], fill=WOOD[2] + (255,), width=0.5)
    px0, py0 = P(0.4)
    d.ellipse([px0 - 1.3, py0 - 1.3, px0 + 1.3, py0 + 1.3], fill=GOLD[1] + (255,))
    d.point((px0 - 0.7, py0 - 0.7), fill=GOLD[0] + (255,))


def cross(d, cx, cy, s, c, hi):
    t = max(2, s // 2)
    lo = lerp(c, (0, 0, 0), 0.35)
    a0, a1 = cx - t / 2, cx + t / 2
    d.rectangle([a0, cy - s, a1, cy + s], fill=lo + (255,))
    d.rectangle([cx - s, cy - t / 2, cx + s, cy + t / 2], fill=lo + (255,))
    d.rectangle([a0, cy - s, a1 - 0.5, cy + s - 0.5], fill=c + (255,))
    d.rectangle([cx - s, cy - t / 2, cx + s - 0.5, cy + t / 2 - 0.5], fill=c + (255,))
    d.line([(a0, cy - s), (a0, cy - t / 2)], fill=hi + (255,), width=0.5)
    d.line([(a0, cy - s), (a1 - 0.5, cy - s)], fill=hi + (255,), width=0.5)
    d.line([(cx - s, cy - t / 2), (a0, cy - t / 2)], fill=hi + (255,), width=0.5)
    d.line([(a1, cy - t / 2), (cx + s - 0.5, cy - t / 2)], fill=hi + (255,), width=0.5)
    if s >= 6:
        d.ellipse([cx - 1.2, cy - 1.2, cx + 1.2, cy + 1.2], fill=hi + (255,))


def heart(d, cx, cy, s, cols):
    r = s / 2
    lo = lerp(cols[2], (0, 0, 0), 0.25)
    for col, sh in ((lo, 0.0), (cols[1], -0.6)):
        d.ellipse([cx - s, cy - r - 1 + sh, cx + sh, cy + r - 1 + sh], fill=col + (255,))
        d.ellipse([cx, cy - r - 1 + sh, cx + s + sh, cy + r - 1 + sh], fill=col + (255,))
        poly(d, [(cx - s, cy + sh), (cx + s + sh, cy + sh), (cx, cy + s + 1 + sh)], col)
    d.ellipse([cx - s + 1.5, cy - r, cx - s + 4.5, cy - r + 2.5], fill=cols[0] + (255,))
    d.point((cx - s + 5.2, cy - r + 0.4), fill=WHITE)
    poly(d, [(cx + 1, cy + s - 0.5), (cx + s - 0.5, cy + 0.5), (cx + s - 0.5, cy + 2), (cx + 1, cy + s + 0.5)], cols[2])


def shield(d, cx, cy, w, h, face, rim):
    pts = [(cx - w, cy - h), (cx + w, cy - h), (cx + w, cy + 1), (cx, cy + h), (cx - w, cy + 1)]
    poly(d, pts, rim)
    d.line([pts[0], pts[1]], fill=GOLD[0] + (255,), width=0.8)
    d.line([pts[0], pts[4]], fill=GOLD[1] + (255,), width=0.8)
    pts2 = [(cx - w + 2, cy - h + 2), (cx + w - 2, cy - h + 2), (cx + w - 2, cy), (cx, cy + h - 3), (cx - w + 2, cy)]
    poly(d, pts2, lerp(face, (0, 0, 0), 0.3))
    poly(d, [(cx - w + 2, cy - h + 2), (cx, cy - h + 2), (cx, cy + h - 3), (cx - w + 2, cy)], face)
    d.line([(cx - w + 2.5, cy - h + 2.5), (cx - w + 2.5, cy - 0.5)], fill=WHITE, width=0.6)
    for rx, ry in ((cx - w + 0.9, cy - h + 0.9), (cx + w - 0.9, cy - h + 0.9), (cx, cy + h - 1.3)):
        d.ellipse([rx - 0.6, ry - 0.6, rx + 0.6, ry + 0.6], fill=GOLD[0] + (255,))


def flame(d, cx, by, h, w, cols=FIRE):
    poly(d, [(cx, by - h), (cx + w * 0.6, by - h * 0.6), (cx + w, by - h / 3), (cx + w - 1, by), (cx - w + 1, by), (cx - w, by - h / 3), (cx - w * 0.5, by - h * 0.75)], cols[3])
    poly(d, [(cx, by - h + 2), (cx + w - 1.5, by - h / 3), (cx + w - 2, by), (cx - w + 2, by), (cx - w + 1.5, by - h / 3)], cols[2])
    poly(d, [(cx, by - h * 0.62), (cx + w - 3, by - h / 4), (cx + w - 3.2, by), (cx - w + 3.2, by), (cx - w + 3, by - h / 4)], cols[1])
    poly(d, [(cx, by - h * 0.38), (cx + 1.6, by - 1.5), (cx - 1.6, by - 1.5)], cols[0])


def skull(d, cx, cy, s=6):
    d.ellipse([cx - s, cy - s, cx + s, cy + s - 1], fill=BONE[2] + (255,))
    d.ellipse([cx - s, cy - s, cx + s - 0.8, cy + s - 1.8], fill=BONE[1] + (255,))
    d.rectangle([cx - s + 2, cy + s - 3, cx + s - 2, cy + s + 2], fill=BONE[2] + (255,))
    d.rectangle([cx - s + 2, cy + s - 3, cx + s - 2.8, cy + s + 1.2], fill=BONE[1] + (255,))
    d.ellipse([cx - s + 1, cy - s + 1, cx - 0.5, cy - s + 3.5], fill=BONE[0] + (255,))
    e = max(2, s / 3)
    d.ellipse([cx - e - 2.6, cy - 1.4, cx - 1.2, cy + e], fill=INK)
    d.ellipse([cx + 1.2, cy - 1.4, cx + e + 2.6, cy + e], fill=INK)
    d.point((cx - e, cy - 0.2), fill=(220, 60, 120, 255)); d.point((cx + e - 0.2, cy - 0.2), fill=(220, 60, 120, 255))
    poly(d, [(cx, cy + e - 0.2), (cx + 0.9, cy + e + 1.6), (cx - 0.9, cy + e + 1.6)], INK)
    for x in range(int(cx - s + 3), int(cx + s - 2), 2):
        d.line([(x, cy + s), (x, cy + s + 2)], fill=INK, width=0.5)
    d.line([(cx + s - 3, cy - s + 2), (cx + s - 4.5, cy - s + 4.5), (cx + s - 3.5, cy - s + 5.5)], fill=BONE[2] + (255,), width=0.5)


def boot(d, cx, cy):
    sole = WOOD[2]
    poly(d, [(cx - 3, cy - 8), (cx + 3, cy - 8), (cx + 3, cy + 3), (cx + 9, cy + 4), (cx + 9.5, cy + 7), (cx - 4, cy + 7)], WOOD[1])
    poly(d, [(cx - 3, cy - 8), (cx, cy - 8), (cx, cy + 4), (cx + 9, cy + 5), (cx + 9.5, cy + 7), (cx - 4, cy + 7)], WOOD[0])
    d.rectangle([cx - 4.5, cy + 7, cx + 10, cy + 8.5], fill=sole + (255,))
    d.rectangle([cx - 4.2, cy - 9.5, cx + 4.2, cy - 7.2], fill=GOLD[1] + (255,))
    d.line([(cx - 4.2, cy - 9.5), (cx + 4.2, cy - 9.5)], fill=GOLD[0] + (255,), width=0.6)
    for yy in (-5, -2, 1):
        d.line([(cx - 1.5, cy + yy), (cx + 2.5, cy + yy + 0.8)], fill=(236, 222, 190, 255), width=0.5)
    for i, L in enumerate((10, 8, 6)):
        y = cy - 6 + i * 3
        poly(d, [(cx - 4, y), (cx - 4 - L, y - 3), (cx - 4 - L + 2.5, y + 1.2), (cx - 4, y + 2.4)], (246, 248, 252) if i == 0 else (212, 220, 234))
        d.line([(cx - 4, y + 2.4), (cx - 4 - L + 2.5, y + 1.2)], fill=(150, 160, 184, 255), width=0.5)


def bolt(d, pts, c=VIOLET):
    poly(d, pts, c[2])
    inner = [(sum(p[0] for p in pts) / len(pts) * 0.25 + x * 0.75, sum(p[1] for p in pts) / len(pts) * 0.25 + y * 0.75) for x, y in pts]
    poly(d, inner, c[1])
    d.line(pts[:2], fill=c[0] + (255,), width=0.8)
    d.line([inner[0], inner[2], inner[3]], fill=WHITE, width=0.5)


def shard(d, x, y, h, w, cols=CYAN):
    poly(d, [(x, y - h), (x + w, y), (x, y + 2), (x - w, y)], cols[3])
    poly(d, [(x, y - h), (x + w * 0.6, y - 0.4), (x, y + 1.2)], cols[2])
    poly(d, [(x, y - h), (x, y + 2), (x - w, y)], cols[1])
    d.line([(x - 0.4, y - h + 1.5), (x - w * 0.5, y - 0.5)], fill=cols[0] + (255,), width=0.6)
    d.point((x - 0.6, y - h + 2), fill=WHITE)


def leaf(d, cx, cy, s, cols=GREEN, ang=-0.6):
    ca, sa = math.cos(ang), math.sin(ang)
    def rot(x, y): return (cx + x * ca - y * sa, cy + x * sa + y * ca)
    poly(d, [rot(-s, 0), rot(-s / 2, -s / 2.2), rot(s / 2, -s / 2.2), rot(s, 0), rot(s / 2, s / 2.2), rot(-s / 2, s / 2.2)], cols[2])
    poly(d, [rot(-s, 0), rot(-s / 2, -s / 2.2), rot(s / 2, -s / 2.2), rot(s, 0), rot(s / 2, s / 4), rot(-s / 2, s / 4)], cols[1])
    poly(d, [rot(-s * 0.8, -0.3), rot(-s / 2, -s / 2.6), rot(s / 3, -s / 2.6), rot(s * 0.6, -0.6)], cols[0])
    d.line([rot(-s - 2, 0), rot(s - 0.5, 0)], fill=lerp(cols[2], (0, 0, 0), 0.3) + (255,), width=0.6)
    for t in (-s / 3, s / 4):
        d.line([rot(t, 0), rot(t + s / 4, -s / 3)], fill=cols[2] + (255,), width=0.5)


def rock(d, cx, cy, s):
    pts = [(cx - s, cy), (cx - s / 2, cy - s), (cx + s / 2, cy - s), (cx + s, cy - 1), (cx + s / 2, cy + s - 1), (cx - s / 2, cy + s - 1)]
    poly(d, pts, ROCK[1])
    poly(d, [(cx - s, cy), (cx - s / 2, cy - s), (cx + s / 2, cy - s), (cx, cy - 1)], ROCK[0])
    poly(d, [(cx + s / 2, cy + s - 1), (cx + s, cy - 1), (cx + 1, cy + 1)], ROCK[2])
    d.line([(cx - s / 3, cy + 1), (cx + s / 4, cy + s / 2)], fill=ROCK[2] + (255,), width=0.5)
    d.point((cx - s / 2, cy - s + 1), fill=(230, 214, 180, 255))


def axe_head(d, cx, cy, ang=0.0):
    ca, sa = math.cos(ang), math.sin(ang)
    def rot(x, y): return (cx + x * ca - y * sa, cy + x * sa + y * ca)
    d.line([rot(-9, 9), rot(5, -5)], fill=WOOD[2] + (255,), width=2.2)
    d.line([rot(-9, 8.4), rot(4.6, -5.4)], fill=WOOD[0] + (255,), width=0.8)
    for t in (-6, -4):
        d.line([rot(t, -t - 0.8), rot(t + 0.8, -t)], fill=GOLD[1] + (255,), width=0.8)
    poly(d, [rot(1, -8), rot(8, -9.5), rot(10.5, -3), rot(8, 3.5), rot(4, 1)], STEEL[2])
    poly(d, [rot(1, -8), rot(8, -9.5), rot(9, -3), rot(4, -1)], STEEL[1])
    d.line([rot(8, -9.5), rot(10.5, -3), rot(8, 3.5)], fill=STEEL[0] + (255,), width=0.8)
    d.ellipse([rot(3, -3)[0] - 0.7, rot(3, -3)[1] - 0.7, rot(3, -3)[0] + 0.7, rot(3, -3)[1] + 0.7], fill=GOLD[0] + (255,))


def anvil(d, cx, cy):
    poly(d, [(cx - 12, cy - 5), (cx + 8, cy - 5), (cx + 11, cy - 3), (cx + 8, cy - 1), (cx - 6, cy - 1), (cx - 12, cy - 3.5)], STEEL[2])
    poly(d, [(cx - 12, cy - 5), (cx + 8, cy - 5), (cx + 9.5, cy - 4), (cx - 11, cy - 4)], STEEL[0])
    poly(d, [(cx - 4, cy - 1), (cx + 4, cy - 1), (cx + 3, cy + 4), (cx - 3, cy + 4)], STEEL[3])
    d.line([(cx - 3.5, cy - 1), (cx - 2.7, cy + 4)], fill=STEEL[2] + (255,), width=0.6)
    poly(d, [(cx - 7, cy + 4), (cx + 7, cy + 4), (cx + 8, cy + 8), (cx - 8, cy + 8)], STEEL[2])
    d.line([(cx - 7, cy + 4), (cx + 7, cy + 4)], fill=STEEL[0] + (255,), width=0.6)
    d.line([(cx - 8, cy + 8), (cx + 8, cy + 8)], fill=STEEL[3] + (255,), width=0.6)


def hourglass(d):
    """Hourglass badge in the bottom-right corner, for spells that last a while."""
    x0, y0 = 20.5, 16.5
    d.ellipse([x0 - 2.5, y0 - 0.5, x0 + 10.5, y0 + 13.5], fill=(24, 14, 10, 235))
    wood = (150, 92, 44)
    d.rectangle([x0, y0 + 1, x0 + 8, y0 + 2.4], fill=GOLD[1] + (255,))
    d.rectangle([x0, y0 + 10.6, x0 + 8, y0 + 12], fill=GOLD[1] + (255,))
    d.line([(x0, y0 + 1), (x0 + 8, y0 + 1)], fill=GOLD[0] + (255,), width=0.5)
    d.line([(x0 + 0.6, y0 + 2.4), (x0 + 0.6, y0 + 10.6)], fill=wood + (255,), width=0.7)
    d.line([(x0 + 7.4, y0 + 2.4), (x0 + 7.4, y0 + 10.6)], fill=wood + (255,), width=0.7)
    glass = (186, 226, 244)
    poly(d, [(x0 + 1.6, y0 + 2.6), (x0 + 6.4, y0 + 2.6), (x0 + 4.4, y0 + 6.5), (x0 + 3.6, y0 + 6.5)], glass)
    poly(d, [(x0 + 3.6, y0 + 6.5), (x0 + 4.4, y0 + 6.5), (x0 + 6.4, y0 + 10.4), (x0 + 1.6, y0 + 10.4)], glass)
    sand = (240, 196, 92)
    poly(d, [(x0 + 2.6, y0 + 4.2), (x0 + 5.4, y0 + 4.2), (x0 + 4.2, y0 + 6.3), (x0 + 3.8, y0 + 6.3)], sand)
    poly(d, [(x0 + 2.0, y0 + 10.4), (x0 + 6.0, y0 + 10.4), (x0 + 4, y0 + 8.4)], sand)
    d.line([(x0 + 4, y0 + 6.5), (x0 + 4, y0 + 8.6)], fill=sand + (255,), width=0.4)
    d.line([(x0 + 2.1, y0 + 3), (x0 + 3.3, y0 + 5.2)], fill=WHITE, width=0.4)


# ---------- talent tree nodes ----------
# The spinning Exori ring of the other three vocations.
@icon("exori_arco", "Exori Arco", P, "holy")
def _(d):
    arc(d, [5, 5, 26, 26], 200, 340, GOLD[0], 2); arc(d, [5, 5, 26, 26], 20, 160, GOLD[1], 2)
    d.line([(9, 23), (22, 10)], fill=WOOD[1] + (255,), width=2)
    poly(d, [(24, 8), (18, 10), (22, 14)], STEEL[1])
    px(d, [(8, 21), (10, 25), (7, 24)], RED[1])

@icon("exori_flam", "Exori Flam", S, "fire")
def _(d):
    arc(d, [5, 5, 26, 26], 200, 340, FIRE[1], 2); arc(d, [5, 5, 26, 26], 20, 160, FIRE[2], 2)
    flame(d, 16, 23, 13, 5)

@icon("exori_frigo", "Exori Frigo", D, "ice")
def _(d):
    arc(d, [5, 5, 26, 26], 200, 340, CYAN[1], 2); arc(d, [5, 5, 26, 26], 20, 160, CYAN[2], 2)
    shard(d, 16, 21, 13, 4)

T = "Árvore de talentos"

@icon("talent_vigor", "Vigor", T, "heal")
def _(d):
    heart(d, 16, 15, 9, RED)
    sparkle(d, 24, 8)

@icon("talent_weapon_mastery", "Maestria em Armas", T, "physical")
def _(d):
    sword(d, 8, 25, 23, 8)
    arrow_up(d, 24, 18, GREEN)

@icon("talent_critical_strike", "Golpe Crítico", T, "physical")
def _(d):
    sword(d, 8, 25, 23, 8)
    star(d, 22, 21, 6, RED)
    sparkle(d, 7, 8)

@icon("talent_movement_training", "Passo Ligeiro", T, "buff")
def _(d):
    boot(d, 17, 15)
    for y in (12, 16, 20):
        d.line([(3, y), (8, y)], fill=WHITE, width=1)

@icon("talent_berserker", "Fúria do Guerreiro", T, "fire")
def _(d):
    flame(d, 16, 27, 14, 7)
    sword(d, 7, 24, 22, 9); sword(d, 25, 24, 10, 9)

@icon("talent_battle_rhythm", "Ritmo de Batalha", T, "buff")
def _(d):
    rings(d, 16, 16, (11,), GOLD[1], 1)
    sword(d, 16, 24, 16, 6)
    d.line([(16, 16), (22, 12)], fill=GOLD[0] + (255,), width=1)

@icon("talent_mana_affinity", "Afinidade Arcana", T, "energy")
def _(d):
    rings(d, 16, 16, (11, 7), VIOLET[1], 1)
    star(d, 16, 16, 6, VIOLET)

@icon("talent_spell_reach", "Alcance Arcano", T, "energy")
def _(d):
    rings(d, 16, 16, (4,), VIOLET[0], 2); rings(d, 16, 16, (8,), VIOLET[1], 1); rings(d, 16, 16, (12,), VIOLET[2], 1)
    for a in (0, 90, 180, 270):
        r = math.radians(a)
        px(d, [(16 + math.cos(r) * 13, 16 + math.sin(r) * 13)], WHITE[:3])

@icon("talent_quick_cast", "Conjuração Rápida", T, "energy")
def _(d):
    bolt(d, [(18, 3), (9, 17), (15, 17), (11, 29), (23, 13), (17, 13), (21, 3)])

@icon("talent_spell_slot", "Grimório Ampliado", T, "holy")
def _(d):
    d.rectangle([7, 9, 25, 25], fill=WOOD[1] + (255,)); d.rectangle([8, 10, 15, 24], fill=BONE[0] + (255,))
    d.rectangle([17, 10, 24, 24], fill=BONE[1] + (255,)); d.line([(16, 9), (16, 25)], fill=WOOD[2] + (255,), width=1)
    for y in (13, 16, 19): d.line([(10, y), (14, y)], fill=BONE[2] + (255,), width=1)
    cross(d, 21, 17, 3, GOLD[1], GOLD[0])

@icon("talent_tough_skin", "Pele Endurecida", T, "guard")
def _(d):
    shield(d, 16, 15, 9, 11, ROCK[1], ROCK[2])
    px(d, [(13, 12), (18, 15), (14, 18), (19, 11)], ROCK[0])

@icon("talent_second_wind", "Segundo Fôlego", T, "heal")
def _(d):
    cross(d, 16, 17, 7, GREEN[1], GREEN[0])
    arrow_up(d, 25, 8, GREEN)
    sparkle(d, 7, 8)

@icon("talent_hardy", "Resiliente", T, "heal")
def _(d):
    shield(d, 16, 15, 10, 12, STEEL[1], GOLD[2])
    heart(d, 16, 14, 5, RED)

@icon("talent_bulwark", "Baluarte", T, "guard")
def _(d):
    shield(d, 16, 15, 11, 13, STEEL[0], GOLD[1])
    shield(d, 16, 15, 7, 9, STEEL[2], GOLD[2])
    cross(d, 16, 14, 3, GOLD[1], GOLD[0])

@icon("talent_vocation_master", "Mestre da Vocação", T, "buff")
def _(d):
    sword(d, 7, 25, 22, 10); sword(d, 25, 25, 10, 10)
    star(d, 16, 10, 7)
    sparkle(d, 6, 6); sparkle(d, 26, 6)


# ---------- attack spells of the Tibia Chronicles list (tibia_spells.json) ----------
# Drawn here so every spell of the game has the project's own icon.
DEATHC = [(250, 220, 245), (206, 120, 196), (140, 60, 130), (80, 26, 74)]


def speed_lines(d, pts, c, alpha=170):
    for x0, y0, x1, y1 in pts:
        d.line([(x0, y0), (x1, y1)], fill=c + (alpha,), width=1)


@icon("exori_hur", "Exori Hur", K, "physical")
def _(d):
    # a blade thrown spinning at the enemy
    arc(d, [9, 9, 23, 23], 120, 300, STEEL[2], 1)
    arc(d, [6, 6, 26, 26], 140, 230, STEEL[3], 1)
    sword(d, 8, 24, 25, 7)
    speed_lines(d, [(3, 18, 9, 18), (4, 22, 8, 22), (6, 26, 10, 26)], STEEL[0])


@icon("exori_amp_kor", "Exori Amp Kor", K, "physical")
def _(d):
    # strike that jumps from one enemy to the next
    hits = [(7, 22), (16, 12), (25, 20)]
    d.line(hits, fill=GOLD[1] + (255,), width=1)
    for x, y in hits:
        d.line([(x - 3, y - 3), (x + 3, y + 3)], fill=STEEL[0] + (255,), width=1)
        d.line([(x - 3, y + 3), (x + 3, y - 3)], fill=STEEL[0] + (255,), width=1)
        d.point((x, y), fill=RED[1] + (255,))
    sword(d, 9, 9, 22, 26)


@icon("exori_min", "Exori Min", K, "physical")
def _(d):
    # wide half-moon slash in front of the knight
    arc(d, [3, 6, 28, 30], 190, 350, STEEL[0], 2)
    arc(d, [6, 10, 25, 28], 200, 340, STEEL[2], 1)
    sword(d, 16, 27, 16, 10)
    px(d, [(4, 15), (27, 15), (16, 5)], WHITE[:3])


@icon("exori_min_paladin", "Exori Min (Paladin)", P, "physical")
def _(d):
    # a fan of arrows in front of the paladin
    for ang in (-50, -90, -130):
        r = math.radians(ang)
        x1, y1 = 16 + math.cos(r) * 12, 25 + math.sin(r) * 12
        d.line([(16, 25), (x1, y1)], fill=WOOD[0] + (255,), width=1)
        nx, ny = -math.sin(r), math.cos(r)
        poly(d, [(16 + math.cos(r) * 15, 25 + math.sin(r) * 15),
                 (x1 + nx * 2, y1 + ny * 2), (x1 - nx * 2, y1 - ny * 2)], STEEL[0])
    arc(d, [5, 14, 27, 36], 200, 340, GOLD[1], 1)
    d.ellipse([14, 23, 18, 27], fill=GOLD[1] + (255,))


@icon("exori_mas_san", "Exori Mas San", P, "holy")
def _(d):
    # holy stars all around the paladin
    for a in range(0, 360, 60):
        r = math.radians(a)
        star(d, 16 + math.cos(r) * 10, 16 + math.sin(r) * 10, 3.5)
    cross(d, 16, 16, 5, GOLD[1], GOLD[0])


@icon("exevo_tempo_mas_san", "Exevo Tempo Mas San", P, "holy")
def _(d):
    # holy charge that lands, waits and bursts
    rings(d, 16, 19, (10,), GOLD[2], 1)
    rings(d, 16, 19, (6,), GOLD[1], 1)
    d.ellipse([11, 14, 21, 24], fill=GOLD[1] + (255,))
    d.ellipse([12, 15, 16, 19], fill=GOLD[0] + (255,))
    cross(d, 16, 19, 3, WHITE[:3], WHITE[:3])
    d.line([(19, 14), (22, 9)], fill=WOOD[1] + (255,), width=1)
    sparkle(d, 23, 7); sparkle(d, 25, 10, c=GOLD[0])


@icon("exori_vis", "Exori Vis", S, "energy")
def _(d):
    # a single bolt of energy flying at the enemy
    d.ellipse([15, 5, 27, 17], fill=VIOLET[2] + (200,))
    bolt(d, [(22, 4), (16, 13), (20, 13), (14, 24), (25, 10), (21, 10), (25, 4)])
    speed_lines(d, [(4, 26, 11, 19), (7, 28, 13, 22), (3, 22, 9, 16)], VIOLET[1])


@icon("exori_mort", "Exori Mort", S, "death")
def _(d):
    # a wisp of death that seeks the enemy
    flame(d, 18, 25, 18, 7, cols=DEATHC)
    skull(d, 18, 16, 4)
    speed_lines(d, [(3, 27, 9, 23), (5, 30, 11, 26)], DEATHC[1])


@icon("exevo_vis_lux", "Exevo Vis Lux", S, "energy")
def _(d):
    # a wave of energy growing out of the sorcerer
    for i, r in enumerate((6, 10, 14)):
        arc(d, [4 - r, 16 - r, 4 + r, 16 + r], 300, 60, VIOLET[i % 2], 2)
    bolt(d, [(20, 5), (15, 15), (19, 15), (16, 27), (26, 12), (22, 12), (24, 5)])


@icon("exori_tera", "Exori Tera", D, "earth")
def _(d):
    # a lump of earth thrown at the enemy
    rock(d, 19, 13, 7)
    leaf(d, 24, 21, 4, ang=-0.3)
    speed_lines(d, [(3, 25, 11, 19), (5, 28, 12, 23), (3, 21, 9, 16)], ROCK[0])


@icon("exori_moe_ico", "Exori Moe Ico", D, "ice")
def _(d):
    # a long icicle shot at the enemy
    poly(d, [(26, 5), (9, 20), (12, 23)], CYAN[2])
    poly(d, [(26, 5), (9, 20), (10, 21)], CYAN[1])
    d.line([(25, 6), (11, 20)], fill=CYAN[0] + (255,), width=1)
    shard(d, 8, 26, 4, 2); shard(d, 14, 27, 3, 2)
    sparkle(d, 22, 15); sparkle(d, 6, 12, c=CYAN[0])


@icon("exevo_ulus_tera", "Exevo Ulus Tera", D, "earth")
def _(d):
    # vines bursting out of the ground all around
    arc(d, [5, 5, 26, 26], 0, 360, GREEN[2], 2)
    for a in range(0, 360, 72):
        r = math.radians(a)
        leaf(d, 16 + math.cos(r) * 10, 16 + math.sin(r) * 10, 4, ang=r + 1.2)
    rock(d, 16, 17, 4)


def icon_path(key):
    if key.startswith("upgrade_"):
        return f"{ICON_ROOT}/upgrades/{key[len('upgrade_'):]}.png"
    if key.startswith("talent_"):
        return f"{ICON_ROOT}/talents/{key[len('talent_'):]}.png"
    if key.startswith("meta_"):
        return f"{ICON_ROOT}/meta/{key[len('meta_'):]}.png"
    # Spell icons live with the spell's data, in the folder of its class.
    import glob
    found = glob.glob(f"abilities/spells/*/{key}.tres")
    if found:
        return os.path.join(os.path.dirname(found[0]), "icons", f"{key}.png")
    return f"{ICON_ROOT}/spells/{key}.png"


def render():
    out = []
    for key, name, group, element, fn in ICONS:
        def full(d, fn=fn, key=key):
            if key in TIMED:
                d.o = -2.0
            fn(d)
            if key in TIMED:
                d.o = 0.0
                hourglass(d)
        res = {}
        for n in (64, 32):
            base = tile(element, n)
            compose(base, glyph_layer(full, n), n)
            res[n] = base
        path = icon_path(key)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        res[64].save(path)
        out.append((key, name + (" (com tempo)" if key in TIMED else ""), group, res))
    return out


def sheet(items, out_path):
    font_b = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 22)
    font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 13)
    font_t = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 28)
    cols, cw, ch = 6, 190, 196
    groups = []
    for _, _, g, _ in items:
        if g not in groups: groups.append(g)
    H = 70 + sum(46 + ((sum(1 for i in items if i[2] == g) + cols - 1) // cols) * ch for g in groups)
    W = cols * cw + 40
    bg = Image.new("RGB", (W, H), (24, 18, 22))
    d = ImageDraw.Draw(bg)
    d.text((20, 18), "Ícones das magias e melhorias (versão 2, 64 px, ampliados 2x)", font=font_t, fill=(240, 208, 130))
    y = 70
    for g in groups:
        d.text((20, y), g, font=font_b, fill=(230, 196, 120)); y += 40
        row = [i for i in items if i[2] == g]
        for idx, (key, name, _, im) in enumerate(row):
            x = 20 + (idx % cols) * cw; yy = y + (idx // cols) * ch
            big = im[64].resize((128, 128), Image.NEAREST)
            bg.paste(big, (x + 6, yy), big)
            bg.paste(im[32], (x + 142, yy + 96), im[32])
            # wrap name
            words, lines, cur = name.split(), [], ""
            for w_ in words:
                t = (cur + " " + w_).strip()
                if d.textlength(t, font=font) > cw - 14: lines.append(cur); cur = w_
                else: cur = t
            lines.append(cur)
            for li, l in enumerate(lines[:3]):
                d.text((x + 8, yy + 134 + li * 16), l, font=font, fill=(236, 228, 210))
        y += ((len(row) + cols - 1) // cols) * ch + 6
    bg.save(out_path)


if __name__ == "__main__":
    items = render()
    if "--sheet" in sys.argv:
        sheet(items, sys.argv[sys.argv.index("--sheet") + 1])
    print(len(items), "icons")
