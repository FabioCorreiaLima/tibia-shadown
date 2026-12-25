"""Draws the spell effects of the four vocations as pixel-art strips.

Run from the project root:  python3 tools/sprites/spell_fx/build.py
Each sheet is one row of square frames (frame count = width / height) and is
written next to the spell data, in abilities/spells/<class>/effects/.
abilities/base/spell_visuals.gd says which spell uses which sheet.
Everything is drawn here with code, in the same chunky style as the
vocation sprites: hard pixels, 4-5 tone ramps, a dark edge on solid things.
"""
import math, os, random
from PIL import Image

ROOT = "abilities/spells"

PAL = {
    "fire":   [(255, 246, 190), (255, 196, 64), (238, 112, 32), (176, 48, 24), (90, 22, 20)],
    "energy": [(250, 240, 255), (214, 140, 255), (150, 70, 230), (86, 36, 160), (40, 18, 80)],
    "ice":    [(240, 252, 255), (160, 226, 255), (86, 166, 232), (44, 96, 176), (22, 44, 96)],
    "earth":  [(226, 255, 170), (140, 222, 72), (70, 160, 48), (36, 98, 40), (18, 52, 26)],
    "holy":   [(255, 255, 230), (255, 236, 140), (240, 192, 64), (178, 124, 30), (96, 62, 20)],
    "death":  [(236, 210, 255), (176, 110, 220), (116, 56, 160), (66, 26, 96), (30, 12, 44)],
    "steel":  [(255, 255, 255), (214, 222, 232), (150, 162, 182), (92, 100, 124), (44, 46, 64)],
    "rage":   [(255, 220, 200), (255, 120, 90), (214, 48, 48), (140, 22, 34), (66, 12, 20)],
    "heal":   [(255, 255, 255), (196, 240, 255), (110, 200, 250), (52, 132, 220), (24, 64, 130)],
    "leaf":   [(240, 255, 220), (170, 240, 120), (90, 190, 70), (44, 120, 50), (20, 60, 30)],
    "wood":   [(236, 200, 140), (196, 150, 90), (140, 98, 56), (92, 60, 36), (48, 30, 20)],
}


class Sheet:
    def __init__(self, size, frames):
        self.s, self.n = size, frames
        self.img = Image.new("RGBA", (size * frames, size), (0, 0, 0, 0))

    def px(self, f, x, y, c, a=255):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.s and 0 <= y < self.s:
            self.img.putpixel((f * self.s + x, y), tuple(c[:3]) + (a,))

    def get(self, f, x, y):
        if 0 <= x < self.s and 0 <= y < self.s:
            return self.img.getpixel((f * self.s + x, y))
        return (0, 0, 0, 0)

    def disc(self, f, cx, cy, r, c, a=255):
        for y in range(int(cy - r - 1), int(cy + r + 2)):
            for x in range(int(cx - r - 1), int(cx + r + 2)):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
                    self.px(f, x, y, c, a)

    def ring(self, f, cx, cy, r, w, c, a=255):
        for y in range(int(cy - r - w - 1), int(cy + r + w + 2)):
            for x in range(int(cx - r - w - 1), int(cx + r + w + 2)):
                d = math.hypot(x - cx, y - cy)
                if r - w / 2 <= d <= r + w / 2:
                    self.px(f, x, y, c, a)

    def line(self, f, x0, y0, x1, y1, c, a=255):
        steps = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        for i in range(steps + 1):
            t = i / steps
            self.px(f, x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, c, a)

    def edge(self, f, c):
        """Dark one-pixel edge around what is drawn in frame f."""
        pts = []
        for y in range(self.s):
            for x in range(self.s):
                if self.get(f, x, y)[3] == 0 and any(self.get(f, x + dx, y + dy)[3] > 200
                                                     for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    pts.append((x, y))
        for x, y in pts:
            self.px(f, x, y, c)

    def save(self, path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        self.img.save(path)


def shade(p, d):
    """Pick a ramp tone: d=0 core (brightest) .. 1 rim (darkest)."""
    i = min(len(p) - 1, max(0, int(d * len(p))))
    return p[i]


# ---------------------------------------------------------------- impacts
def burst(pal, size=32, n=6, seed=1, sparks=8):
    """Short explosion: bright core that swells, breaks up into sparks."""
    rnd = random.Random(seed)
    sh = Sheet(size, n)
    c = size / 2
    angles = [rnd.uniform(0, math.tau) for _ in range(sparks)]
    for f in range(n):
        t = f / (n - 1)
        core = (size * 0.18) * (1 + 1.6 * t) if t < 0.6 else size * 0.46 * (1 - (t - 0.6) * 1.8)
        if t < 0.85:
            for y in range(size):
                for x in range(size):
                    d = math.hypot(x + 0.5 - c, y + 0.5 - c) / max(core, 0.1)
                    jitter = ((x * 7 + y * 13 + f * 5) % 5) / 20
                    if d + jitter < 1:
                        hole = t > 0.45 and d < (t - 0.45) * 2.2
                        if not hole:
                            sh.px(f, x, y, shade(pal, d * 0.8 + t * 0.4))
        for k, a in enumerate(angles):
            r = size * (0.15 + 0.38 * t) + (k % 3)
            sx, sy = c + math.cos(a) * r, c + math.sin(a) * r
            col = pal[min(4, 1 + int(t * 3))]
            sh.px(f, sx, sy, col)
            if t < 0.7:
                sh.px(f, sx - math.cos(a), sy - math.sin(a), pal[min(4, int(t * 3) + 2)])
    return sh


# ------------------------------------------------------------ projectiles
def fireball(pal, size=16, n=4):
    """Pointing right (the game rotates it toward the target)."""
    sh = Sheet(size, n)
    for f in range(n):
        cy = size / 2 - 0.5
        for x in range(size):
            for y in range(size):
                hx = size - 5
                d_head = math.hypot(x - hx, y - cy) / 4.2
                tail_len = hx - 1
                if x < hx:
                    u = (hx - x) / tail_len
                    wob = math.sin(u * 6 + f * 1.6) * 1.2 * u
                    half = 4.2 * (1 - u) + 0.3
                    d_tail = abs(y - cy - wob) / half
                    if u < 1 and d_tail < 1:
                        sh.px(f, x, y, shade(pal, 0.25 + u * 0.75 + d_tail * 0.2))
                if d_head < 1:
                    sh.px(f, x, y, shade(pal, d_head * 0.7))
        sh.px(f, size - 4, cy - 1, pal[0])
    return sh


def shard(pal, size=16, n=4):
    """Ice shard: a long crystal with a light glint running along it."""
    sh = Sheet(size, n)
    cy = size // 2
    for f in range(n):
        for x in range(2, size - 1):
            u = (x - 2) / (size - 3)
            half = int(round(3.2 * math.sin(math.pi * min(1, u * 1.15)) if u < 0.87 else 0))
            for y in range(cy - half, cy + half + 1):
                top = y < cy
                sh.px(f, x, y, pal[1] if top else pal[2])
            sh.px(f, x, cy, pal[0] if (x + f * 3) % 8 < 3 else pal[1])
        sh.px(f, size - 2, cy, pal[0])
        for k in range(3):
            sh.px(f, 1 - k + (f % 2), cy + (k - 1) * 3, pal[2], 200)
        sh.edge(f, pal[4])
    return sh


def glob(pal, size=16, n=4):
    """Poison/earth ball: a lumpy green blob that drips."""
    sh = Sheet(size, n)
    for f in range(n):
        cx, cy = size - 6, size / 2
        for y in range(size):
            for x in range(size):
                d = math.hypot(x - cx, (y - cy) * 1.1) / (4.6 + math.sin(math.atan2(y - cy, x - cx) * 3 + f) * 0.6)
                if d < 1:
                    sh.px(f, x, y, shade(pal, 0.1 + d * 0.75))
        sh.px(f, cx + 1, cy - 2, pal[0]); sh.px(f, cx, cy - 2, pal[0])
        for k in range(3):
            x = cx - 6 - k * 2 - (f % 2)
            sh.px(f, x, cy + ((k + f) % 3) - 1, pal[2 + (k % 2)])
        sh.edge(f, pal[4])
    return sh


def arrow(size=16):
    """Paladin's arrow, pointing up (the bullet scene turns it)."""
    wood, steel, feather = PAL["wood"], PAL["steel"], [(255, 255, 255), (230, 236, 246), (200, 70, 60), (140, 40, 40), (60, 20, 20)]
    sh = Sheet(size, 1)
    x = size // 2
    for y in range(4, 14):
        sh.px(0, x, y, wood[1]); sh.px(0, x - 1, y, wood[2])
    for k, w in enumerate((0, 1, 1, 2)):
        for dx in range(-w - 1, w + 1):
            sh.px(0, x + dx, 1 + k, steel[1] if dx < 0 else steel[2])
    for y in range(11, 15):
        sh.px(0, x - 2, y, feather[2]); sh.px(0, x + 1, y, feather[2])
        sh.px(0, x - 3, y + 1, feather[3]); sh.px(0, x + 2, y + 1, feather[3])
    sh.edge(0, (24, 16, 20))
    return sh


# ------------------------------------------------- small looping particles
def flame(pal, size=16, n=4):
    sh = Sheet(size, n)
    for f in range(n):
        for y in range(size):
            for x in range(size):
                u = (size - 1 - y) / (size - 2)
                sway = math.sin(u * 4 + f * 1.57) * 1.5 * u
                half = 5.5 * (1 - u) ** 0.8
                if u <= 1 and abs(x - size / 2 + 0.5 - sway) < half:
                    sh.px(f, x, y, shade(pal, abs(x - size / 2 + 0.5 - sway) / max(half, 0.1) * 0.5 + u * 0.55))
    return sh


def spike(pal, size=16, n=5):
    """Ice/rock spike that pushes out of the ground and breaks."""
    sh = Sheet(size, n)
    heights = [5, 11, 14, 12, 6]
    for f in range(n):
        h = heights[f]
        for y in range(size - h, size):
            u = (y - (size - h)) / max(h, 1)
            half = 0.5 + u * 3.5
            for x in range(size):
                dx = x - size / 2 + 0.5
                if abs(dx) < half:
                    sh.px(f, x, y, pal[1] if dx < 0 else pal[2])
        if f >= 3:
            for k in range(4):
                sh.px(f, 3 + k * 3, size - 9 + (k % 2) * 2 - (f - 3) * 2, pal[1])
        sh.edge(f, pal[4])
        if h > 6:
            sh.px(f, size // 2 - 1, size - h + 2, pal[0])
    return sh


def leaf(pal, size=16, n=4):
    """A vine with leaves that grows, then a spray of leaves."""
    sh = Sheet(size, n)
    for f in range(n):
        h = [6, 11, 14, 14][f]
        for k in range(h):
            y = size - 1 - k
            x = size / 2 + math.sin(k * 0.6) * 2
            sh.px(f, x, y, pal[3]); sh.px(f, x + 1, y, pal[2])
            if k % 4 == 2:
                side = 1 if (k // 4) % 2 else -1
                for j in range(3):
                    sh.px(f, x + side * (2 + j), y - j // 2, pal[1] if j < 2 else pal[2])
                    sh.px(f, x + side * (2 + j), y - j // 2 + 1, pal[2])
        if f == 3:
            for j in range(4):
                sh.px(f, 2 + j * 4, 2 + (j % 2) * 3, pal[1]); sh.px(f, 3 + j * 4, 2 + (j % 2) * 3, pal[2])
        sh.edge(f, pal[4])
    return sh


def star(pal, size=16, n=4):
    """Holy twinkle: a cross of light that opens and fades."""
    sh = Sheet(size, n)
    c = size // 2
    for f in range(n):
        ln = [3, 6, 7, 4][f]
        for k in range(-ln, ln + 1):
            col = pal[0] if abs(k) < 2 else pal[1] if abs(k) < 4 else pal[2]
            sh.px(f, c + k, c, col); sh.px(f, c, c + k, col)
        d = ln // 2
        for k in range(1, d):
            sh.px(f, c + k, c + k, pal[2]); sh.px(f, c - k, c - k, pal[2])
            sh.px(f, c + k, c - k, pal[2]); sh.px(f, c - k, c + k, pal[2])
    return sh


def plus(pal, size=16, n=5):
    """Heal: a plus sign that rises and fades with two sparkles."""
    sh = Sheet(size, n)
    for f in range(n):
        cy = size - 5 - f * 2
        c = size // 2
        a = 255 if f < 3 else 170
        for k in range(-2, 3):
            sh.px(f, c + k, cy, pal[1] if abs(k) < 2 else pal[2], a)
            sh.px(f, c, cy + k, pal[1] if abs(k) < 2 else pal[2], a)
        sh.px(f, c, cy, pal[0], a)
        sh.px(f, c - 5, cy + 3 - (f % 2), pal[0], a); sh.px(f, c + 5, cy + 1 + (f % 2), pal[1], a)
    return sh


def rock(pal, size=16, n=4):
    """A chunk of ground thrown up by a shockwave."""
    sh = Sheet(size, n)
    for f in range(n):
        y0 = [10, 6, 5, 9][f]
        pts = [(5, 0), (9, 0), (11, 2), (10, 5), (4, 5), (3, 2)]
        for y in range(6):
            for x in range(3, 12):
                if 4 - (y < 1) <= x <= 10 + (y > 1) - (y > 4) * 2:
                    sh.px(f, x, y0 + y, pal[1] if y < 2 else pal[2] if y < 4 else pal[3])
        for k in range(3):
            sh.px(f, 2 + k * 5, 15 - (f % 2), pal[3])
        sh.edge(f, pal[4])
    return sh


# ------------------------------------------------------------ on a target
def beam(pal, size=48, n=6):
    """Holy strike: a column of light comes down, flares at the ground."""
    sh = Sheet(size, n)
    c = size / 2
    for f in range(n):
        t = f / (n - 1)
        bottom = size - 6 if f >= 1 else size * 0.5
        width = [2, 4, 5, 4, 2, 0][f]
        for y in range(0, int(bottom)):
            for x in range(size):
                dx = abs(x + 0.5 - c)
                if dx < width:
                    sh.px(f, x, y, pal[0] if dx < width * 0.4 else pal[1] if dx < width * 0.75 else pal[2])
        if f >= 1:
            fl = [0, 6, 10, 12, 10, 6][f]
            for x in range(size):
                for y in range(size):
                    d = math.hypot((x + 0.5 - c) / max(fl, 0.1), (y + 0.5 - (size - 6)) / max(fl * 0.4, 0.1))
                    if d < 1:
                        sh.px(f, x, y, shade(pal, d * 0.6 + t * 0.3))
        for k in range(4):
            if 1 <= f <= 4:
                a = k * math.pi / 2 + f * 0.5
                r = 6 + f * 3
                sh.px(f, c + math.cos(a) * r, size - 6 + math.sin(a) * r * 0.4 - f, pal[1])
    return sh


# ------------------------------------------------------- around the caster
def aura(pal, size=48, n=8, kind="ring", seed=2):
    """Short cast flash on the caster: an ellipse on the ground and motes
    (or the given particle shape) rising through the body."""
    rnd = random.Random(seed)
    sh = Sheet(size, n)
    c = size / 2
    motes = [(rnd.uniform(-12, 12), rnd.uniform(0, 1)) for _ in range(9)]
    for f in range(n):
        t = f / (n - 1)
        rx = 10 + t * 10
        ry = rx * 0.4
        a = 255 if t < 0.75 else 160
        for x in range(size):
            for y in range(size):
                d = math.hypot((x + 0.5 - c) / rx, (y + 0.5 - (size - 8)) / ry)
                if 0.78 < d < 1.0:
                    sh.px(f, x, y, pal[1] if y < size - 8 else pal[2], a)
        for mx, ph in motes:
            u = (ph + t) % 1.0
            y = size - 10 - u * 30
            x = c + mx * (1 - u * 0.4)
            col = pal[0] if u > 0.5 else pal[1]
            if kind == "shield" and f < n - 1:
                continue
            sh.px(f, x, y, col, a)
            sh.px(f, x, y + 1, pal[2], a)
        if kind == "shield":
            r = 12 + min(t * 3, 1) * 4
            for x in range(size):
                for y in range(size):
                    d = math.hypot(x + 0.5 - c, (y + 0.5 - (c + 2)) * 0.85)
                    if r - 1.5 < d < r and (x + y + f) % 3:
                        sh.px(f, x, y, pal[1], 200 if t < 0.8 else 120)
            sh.px(f, c - 4, c - 8, pal[0]); sh.px(f, c - 3, c - 9, pal[0])
        if kind == "rage":
            for k in range(3):
                x0 = c - 10 + k * 10
                ln = int(3 + 5 * math.sin(math.pi * t))
                sh.line(f, x0, c - 2 - ln, x0 + (k - 1), c - 2, pal[2])
        if kind == "wind":
            for k in range(3):
                y0 = size - 14 - k * 9
                x0 = c - 12 + ((f * 5 + k * 7) % 12)
                for i in range(8):
                    sh.px(f, x0 + i, y0 + math.sin(i * 0.8) * 1.2, pal[1 if i < 5 else 2], a)
    return sh


def swing(pal, size=48, n=4):
    """Knight's sword swing, facing right: a wide arc that sweeps down."""
    sh = Sheet(size, n)
    c = size / 2
    for f in range(n):
        end = -1.2 + f * 0.85
        span = 1.5
        for y in range(size):
            for x in range(size):
                d = math.hypot(x + 0.5 - c + 8, y + 0.5 - c)
                a = math.atan2(y + 0.5 - c, x + 0.5 - c + 8)
                rel = end - a
                if 0 <= rel < span and a > -1.5 and a < 1.5:
                    u = rel / span
                    w = 4.5 * (1 - u) * (1 - f * 0.2)
                    if abs(d - 22) < w:
                        sh.px(f, x, y, pal[0] if d > 22 - w * 0.3 else pal[1] if u < 0.5 else pal[2])
    return sh


# ----------------------------------------------------------------- output
def sheets():
    P = PAL
    return {
        "knight": {
            "rock": rock(P["wood"]),
            "heal": aura(P["heal"], kind="ring"),
            "heal_plus": plus(P["heal"]),
            "guard": aura(P["steel"], kind="shield"),
            "rage": aura(P["rage"], kind="rage"),
            "swing": swing(P["steel"]),
        },
        "paladin": {
            "arrow": arrow(),
            "spear_hit": burst(P["holy"], 24, 5, seed=6),
            "holy_beam": beam(P["holy"]),
            "holy_star": star(P["holy"]),
            "heal": aura(P["holy"], kind="ring"),
            "heal_plus": plus(P["holy"]),
            "holy_aura": aura(P["holy"], kind="shield"),
            "swift": aura(P["leaf"], kind="wind"),
        },
        "sorcerer": {
            "fireball": fireball(P["fire"]),
            "flame": flame(P["fire"]),
            "heal": aura(P["heal"], kind="ring"),
            "heal_plus": plus(P["heal"]),
            "mana_shield": aura(P["heal"], kind="shield"),
        },
        "druid": {
            "ice_shard": shard(P["ice"]),
            "ice_spike": spike(P["ice"]),
            "earth_glob": glob(P["earth"]),
            "vine": leaf(P["leaf"]),
            "heal": aura(P["leaf"], kind="ring"),
            "heal_plus": plus(P["leaf"]),
            "nature_aura": aura(P["leaf"], kind="wind"),
        },
    }


def main():
    for cls, items in sheets().items():
        for name, sh in items.items():
            sh.save(f"{ROOT}/{cls}/effects/{name}.png")
    print("spell effects written")


if __name__ == "__main__":
    main()
