"""Shading + outline renderer for material grids, in the look of the game's
knight: 4-step ramps lit from the top left, dark inner lines, black outer
outline, alpha only 0 or 255."""
from PIL import Image

OUT = (1, 1, 0)
LINE = (36, 26, 39)

SKIN = [(255, 224, 198), (254, 188, 123), (211, 146, 99), (157, 90, 70)]
STEEL = [(236, 240, 244), (184, 192, 204), (128, 136, 156), (82, 86, 110)]
GOLD = [(255, 234, 140), (236, 186, 70), (182, 124, 40), (116, 74, 30)]
BOOT = [(170, 118, 76), (128, 84, 54), (92, 58, 40), (60, 38, 32)]
WOOD = [(214, 160, 96), (170, 116, 64), (122, 80, 46), (80, 50, 34)]
DARKWOOD = [(150, 104, 78), (112, 74, 58), (78, 50, 44), (50, 32, 34)]

PALETTES = {
    "paladin": {
        "H": [(255, 236, 150), (240, 196, 90), (196, 140, 60), (130, 86, 44)],
        "A": STEEL, "a": STEEL,
        "T": [(250, 248, 236), (222, 214, 196), (176, 164, 150), (120, 108, 104)],
        "Y": GOLD,
        "C": [(112, 152, 226), (70, 108, 194), (46, 70, 148), (30, 42, 100)],
        "L": [(126, 132, 170), (90, 96, 136), (62, 64, 100), (40, 40, 70)],
        "l": [(90, 96, 136), (62, 64, 100), (48, 48, 80), (34, 34, 60)],
        "N": BOOT,
        "B": BOOT, "b": [(128, 84, 54), (92, 58, 40), (72, 46, 36), (52, 32, 30)],
        "W": WOOD,
        "Q": [(150, 100, 64), (112, 72, 46), (82, 52, 38), (56, 36, 30)],
        "R": [(246, 108, 86), (212, 60, 54), (152, 34, 46), (98, 22, 40)],
    },
    "sorcerer": {
        "H": [(110, 84, 110), (78, 58, 84), (54, 40, 64), (36, 26, 46)],
        "P": [(222, 84, 92), (176, 48, 70), (124, 30, 60), (78, 20, 48)],
        "p": [(176, 48, 70), (124, 30, 60), (92, 24, 52), (62, 18, 42)],
        "D": [(88, 80, 140), (62, 56, 112), (42, 38, 84), (28, 24, 58)],
        "Y": GOLD,
        "N": BOOT,
        "B": [(96, 78, 98), (70, 56, 76), (50, 40, 58), (34, 26, 42)],
        "b": [(70, 56, 76), (50, 40, 58), (40, 32, 48), (28, 22, 36)],
        "W": DARKWOOD,
        "O": [(255, 250, 200), (255, 206, 90), (246, 120, 40), (190, 60, 30)],
    },
    "druid": {
        "H": [(196, 128, 84), (156, 92, 60), (112, 64, 44), (74, 42, 34)],
        "G": [(150, 200, 110), (104, 160, 78), (66, 116, 62), (40, 76, 50)],
        "g": [(104, 160, 78), (66, 116, 62), (52, 94, 54), (36, 64, 44)],
        "D": [(176, 156, 104), (140, 120, 80), (104, 88, 62), (70, 58, 46)],
        "V": [(200, 240, 120), (140, 206, 82), (86, 156, 62), (52, 104, 52)],
        "N": BOOT,
        "Y": GOLD,
        "B": BOOT, "b": [(128, 84, 54), (92, 58, 40), (72, 46, 36), (52, 32, 30)],
        "W": WOOD,
        "O": [(236, 255, 252), (150, 238, 226), (66, 186, 190), (34, 112, 136)],
    },
}
COMMON = {"F": SKIN, "f": [SKIN[2]] * 4, "S": [(236, 236, 226)] * 4,
          "E": [LINE] * 4, "k": [LINE] * 4, "e": [(254, 254, 254)] * 4,
          "X": [(255, 255, 255)] * 4}
# materials drawn flat (no shading pass)
FLAT = set("fSEkeX")


def ramp(pal, m):
    return pal.get(m) or COMMON[m]


def render(layers, pal, size=(64, 64), outline=True):
    """layers: list of (grid rows, x, y). Later layers paint over earlier
    ones. Returns an RGBA image with shading and outline."""
    w, h = size
    mat = [[None] * w for _ in range(h)]
    grp = [[-1] * w for _ in range(h)]  # layer index, keeps parts apart
    for li, (rows, ox, oy) in enumerate(layers):
        for r, line in enumerate(rows):
            for c, ch in enumerate(line):
                if ch == ".":
                    continue
                x, y = ox + c, oy + r
                if 0 <= x < w and 0 <= y < h:
                    mat[y][x] = ch
                    grp[y][x] = li
    # connected components of same material and same layer
    comp = [[None] * w for _ in range(h)]
    boxes = []
    for y in range(h):
        for x in range(w):
            m = mat[y][x]
            if m is None or m in FLAT or comp[y][x] is not None:
                continue
            k = len(boxes)
            st = [(y, x)]
            comp[y][x] = k
            pts = []
            while st:
                cy, cx = st.pop()
                pts.append((cy, cx))
                for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    yy, xx = cy + dy, cx + dx
                    if 0 <= yy < h and 0 <= xx < w and comp[yy][xx] is None \
                            and mat[yy][xx] == m and grp[yy][xx] == grp[y][x]:
                        comp[yy][xx] = k
                        st.append((yy, xx))
            ys = [p[0] for p in pts]
            xs = [p[1] for p in pts]
            boxes.append((min(ys), max(ys), min(xs), max(xs)))
    im = Image.new("RGBA", size, (0, 0, 0, 0))
    px = im.load()

    def same(yy, xx, k):
        return 0 <= yy < h and 0 <= xx < w and comp[yy][xx] == k

    for y in range(h):
        for x in range(w):
            m = mat[y][x]
            if m is None:
                continue
            rp = ramp(pal, m)
            if m in FLAT:
                px[x, y] = rp[0] + (255,)
                continue
            k = comp[y][x]
            y0, y1, x0, x1 = boxes[k]
            u = (x - x0) / max(1, x1 - x0)
            v = (y - y0) / max(1, y1 - y0)
            s = 0.55 * (1 - u) + 0.45 * (1 - v)
            if not same(y - 1, x, k) or not same(y, x - 1, k):
                s += 0.22
            if not same(y + 1, x, k) or not same(y, x + 1, k):
                s -= 0.28
            i = 0 if s > 0.9 else 1 if s > 0.55 else 2 if s > 0.22 else 3
            px[x, y] = rp[i] + (255,)
    if outline:
        add_outline(im, skip=[[mat[y][x] in NO_OUTLINE for x in range(w)] for y in range(h)])
    return im


NO_OUTLINE = set("S")


def add_outline(im, color=OUT, skip=None):
    w, h = im.size
    px = im.load()
    solid = [[px[x, y][3] > 0 and not (skip and skip[y][x]) for x in range(w)] for y in range(h)]
    for y in range(h):
        for x in range(w):
            if px[x, y][3] > 0:
                continue
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                yy, xx = y + dy, x + dx
                if 0 <= yy < h and 0 <= xx < w and solid[yy][xx]:
                    px[x, y] = color + (255,)
                    break


def mirror(rows):
    return [line[::-1] for line in rows]
