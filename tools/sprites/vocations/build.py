#!/usr/bin/env python3
"""Draws the Paladin, Sorcerer and Druid sheets in the same frame size,
layout and look as the knight (warrior.png / warrior3.png):

  main sheet 448x896, 64x64 frames, 7 columns
    rows 0-3   idle   down, left, right, up   (6 frames)
    rows 5-8   attack down, left, right, up   (7 frames)
    rows 10-13 walk   down, left, right, up   (6 frames)
  fx sheet 576x576, 9 columns
    rows 0-3   death  (9 frames)
    rows 5-8   hit flash (3 frames)

All art is original, drawn from the material grids in art.py.
Run: python3 tools/sprites/vocations/build.py
"""
import math
import os
import sys

from PIL import Image, ImageOps

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import art  # noqa: E402
import paint  # noqa: E402

F = 64
OX = 18
DIRS = ("down", "left", "right", "up")


def oy(rows):
    return 49 - len(rows)


# ------------------------------------------------------------ small grids
def blank(w, h):
    return [["."] * w for _ in range(h)]


def rows_of(g):
    return ["".join(r) for r in g]


def bow_vertical(height, bulge, grip_x_right=True):
    """Bow standing up. Wood arc bulges to the right when grip_x_right,
    string on the left edge. Returns (rows, string_col)."""
    w = bulge + 2
    g = blank(w, height)
    mid = (height - 1) / 2
    for r in range(height):
        x = round(bulge * math.sin(math.pi * r / (height - 1)))
        ch = "Y" if r in (0, height - 1) else ("N" if abs(r - mid) <= 1.2 else "W")
        g[r][x] = ch
        if abs(r - mid) <= 1.2:
            g[r][x + 1] = "N"
    for r in range(height):
        if g[r][0] == ".":
            g[r][0] = "S"
    out = rows_of(g)
    if not grip_x_right:
        out = paint.mirror(out)
    return out


def bow_drawn_vertical(height, bulge, pull):
    """Side view at full draw: string pulled back `pull` px to the left of
    the tips, with an arrow lying across. Bow faces right."""
    w = bulge + 2 + pull
    g = blank(w + 8, height)
    mid = (height - 1) // 2
    for r in range(height):
        x = pull + round(bulge * math.sin(math.pi * r / (height - 1)))
        ch = "Y" if r in (0, height - 1) else ("N" if abs(r - mid) <= 1 else "W")
        g[r][x] = ch
    for r in range(height):  # string: two straight lines to the nock point
        t = abs(r - mid) / mid
        x = round(pull * (1 - t))
        if g[r][x] == ".":
            g[r][x] = "S"
    for x in range(0, pull + bulge + 6):  # arrow along the middle row
        g[mid][x] = "R" if x < 2 else ("A" if x >= pull + bulge + 4 else "W")
    return rows_of(g), mid


def transpose(rows):
    h, w = len(rows), len(rows[0])
    return ["".join(rows[r][c] for r in range(h)) for c in range(w)]


def flip_v(rows):
    return list(reversed(rows))


def staff(kind, length):
    if kind == "sorcerer":
        top = ["..O..", ".OOO.", "YOOOY", ".YOY.", "..Y.."]
    else:
        top = ["..WWW..", ".WOOOW.", ".WOOOW.", "V.WWW..", "VVW....", ".VW...."]
    w = len(top[0])
    sx = 2
    body = ["." * sx + "W" + "." * (w - sx - 1)] * (length - len(top))
    return top + body, sx


def arrow(direction, length=9):
    """Arrow pointing in `direction`."""
    line = "RR" + "W" * (length - 3) + "A"
    if direction == "right":
        return [line]
    if direction == "left":
        return [line[::-1]]
    col = [c for c in line]
    if direction == "down":
        return col
    return col[::-1]


def ball(radius, mat_core="X", mat="O"):
    d = radius * 2 + 1
    g = blank(d, d)
    for y in range(d):
        for x in range(d):
            dist = math.hypot(x - radius, y - radius)
            if dist <= radius + 0.3:
                g[y][x] = mat_core if dist <= radius * 0.45 else mat
    return rows_of(g)


def shards(direction):
    base = ["..V..", ".VOV.", "VOOOV", ".VOV.", "..V.."]
    return base


QUIVER_UP = ["R.R", "RRR", "QQQ", "QYQ", "QQQ", "QQQ", "QQQ", "QQQ", "QQQ", "QQQ"]
QUIVER_SIDE = ["R.R", "RRR", "QQQ", "QYQ", "QQQ", "QQQ", "QQQ", "QQQ", "QQQ"]
FLETCH_DOWN = ["RR", "RR", "QQ"]


# ------------------------------------------------------------ classes
CLASSES = {
    "paladin": {"down": art.PAL_DOWN, "side": art.PAL_SIDE, "up": art.PAL_UP, "legs": 9, "robe": False},
    "sorcerer": {"down": art.SOR_DOWN, "side": art.SOR_SIDE, "up": art.SOR_UP, "legs": 1, "robe": True},
    "druid": {"down": art.DRU_DOWN, "side": art.DRU_SIDE, "up": art.DRU_UP, "legs": 1, "robe": True},
}


def body_rows(cls, view):
    return CLASSES[cls][view]


def hands_only(rows, from_row):
    return ["".join(ch if (r >= from_row and ch == "F") else "." for ch in line)
            for r, line in enumerate(rows)]


def hide_hands(rows, from_row):
    """Replaces the hands with what is right above them (used while the
    hands are drawn on the weapon instead)."""
    g = [list(line) for line in rows]
    for r in range(from_row, len(g)):
        for c, ch in enumerate(g[r]):
            if ch == "F":
                up = g[r - 1][c]
                g[r][c] = up if up not in "F." else "."
    return rows_of(g)


def shift_rows(rows, top_rows, dy):
    """Moves rows[0:top_rows] down by dy, painting over what is below."""
    g = [list(line) for line in rows]
    out = [list(line) for line in rows]
    if dy == 0:
        return rows
    for r in range(top_rows - 1, -1, -1):
        for c in range(len(g[r])):
            out[r][c] = "." if r < dy else out[r][c]
    for r in range(top_rows - 1, -1, -1):
        for c, ch in enumerate(g[r]):
            if ch != "." and r + dy < len(out):
                out[r + dy][c] = ch
    for r in range(dy):
        for c in range(len(out[r])):
            if g[r][c] != "." and (r - dy < 0 or g[r - dy][c] == "."):
                out[r][c] = "."
    return rows_of(out)


def bob(rows, cls, dy):
    """Upper body down by dy (breathing / step)."""
    if dy == 0:
        return rows
    split = len(rows) - (CLASSES[cls]["legs"] if not CLASSES[cls]["robe"] else 12)
    top = rows[:split]
    low = rows[split:]
    g = [list("." * len(rows[0])) for _ in range(dy)] + [list(l) for l in top]
    lowg = [list(l) for l in low]
    # overlap: the last dy rows of the shifted top paint over the low part
    merged = g[:split]
    spill = g[split:]
    for i, line in enumerate(spill):
        for c, ch in enumerate(line):
            if ch != ".":
                lowg[i][c] = ch
    return rows_of(merged) + rows_of(lowg)


def lift_foot(rows, cls, side, amount):
    """Front/back views: raise one leg (or one foot under a robe)."""
    if amount == 0:
        return rows
    n = CLASSES[cls]["legs"]
    h = len(rows)
    g = [list(l) for l in rows]
    cols = range(0, 13) if side == "left" else range(13, len(rows[0]))
    region = range(h - n, h)
    for c in cols:
        seg = [rows[r][c] for r in region]
        new = seg[amount:] + ["."] * amount
        for i, r in enumerate(region):
            g[r][c] = new[i] if new[i] != "." else (g[r][c] if r < h - n else ".")
    return rows_of(g)


def stride(rows, cls, s):
    """Side view: front leg (upper case) forward by s, back leg back."""
    if s == 0:
        return rows
    h, w = len(rows), len(rows[0])
    robe = CLASSES[cls]["robe"]
    n = 3 if robe else CLASSES[cls]["legs"] + 1
    top = h - n
    g = [list(l) for l in rows]
    front_set = set("BLAN") if not robe else set("B")
    back_set = set("blan") if not robe else set("b")
    for r in range(top, h):
        for c in range(w):
            if g[r][c] in front_set or g[r][c] in back_set:
                g[r][c] = "."
    for want, sign in ((back_set, -1), (front_set, 1)):
        for r in range(top, h):
            d = (r - top + 1) / n
            dx = round(sign * s * d) if not robe else sign * s
            for c in range(w):
                ch = rows[r][c]
                if ch in want and 0 <= c + dx < w:
                    g[r][c + dx] = ch
    return rows_of(g)


# ------------------------------------------------------------ weapons
def weapon_layers(cls, view, pose):
    """Returns (behind, front) lists of (rows, x, y) in frame coords.
    pose: 0 rest, 1 raise, 2 aim, 3 full, 4 release, 5 follow, 6 back."""
    rows = body_rows(cls, view)
    by = oy(rows)
    behind, front = [], []
    if cls == "paladin":
        if view == "down":
            behind.append((FLETCH_DOWN, OX + 17, by + 9))
            if pose in (0, 6):
                bw = bow_vertical(21, 2, grip_x_right=False)
                front.append((bw, OX + 6 - 2, by + 10))
            else:
                full = pose in (2, 3)
                bw, mid = bow_drawn_vertical(17, 2, 4 if full else 1)
                bw = transpose(bw)  # points down
                x = OX + 13 - mid
                front.append((bw, x, by + 16))
        elif view == "side":
            behind.append((QUIVER_SIDE, OX + 6, by + 10))
            if pose in (0, 6):
                bw = bow_vertical(19, 2)
                front.append((bw, OX + 9, by + 11))
            else:
                full = pose in (2, 3)
                bw, mid = bow_drawn_vertical(17, 3, 4 if full else 1)
                front.append((bw, OX + 19 - (4 if full else 1), by + 15 - mid))
        else:  # up
            if pose in (0, 6):
                bw = bow_vertical(21, 2)
                behind.append((bw, OX + 19, by + 10))
            else:
                full = pose in (2, 3)
                bw, mid = bow_drawn_vertical(17, 2, 4 if full else 1)
                bw = flip_v(transpose(bw))  # points up
                behind.append((bw, OX + 13 - mid, by + 1))
            front.append((QUIVER_UP, OX + 15, by + 9))
        return behind, front
    # mages: staff in one hand, lifted while casting
    lift = {0: 0, 1: 2, 2: 4, 3: 4, 4: 2, 5: 1, 6: 1}[pose]
    length = len(rows) - 2
    st, sx = staff(cls, length)
    if view == "down":
        hx = 22 if cls == "sorcerer" else 21
        front.append((st, OX + hx - sx, by + 2 - lift))
    elif view == "side":
        hx = 19 if cls == "sorcerer" else 18
        behind.append((st, OX + hx - sx, by + 2 - lift))
    else:
        hx = 3 if cls == "sorcerer" else 4
        behind.append((st, OX + hx - sx, by + 2 - lift))
    return behind, front


def staff_top(cls, view, pose):
    rows = body_rows(cls, view)
    by = oy(rows)
    lift = {0: 0, 1: 2, 2: 4, 3: 4, 4: 2, 5: 1, 6: 1}[pose]
    if view == "down":
        hx = 22 if cls == "sorcerer" else 21
    elif view == "side":
        hx = 19 if cls == "sorcerer" else 18
    else:
        hx = 3 if cls == "sorcerer" else 4
    gy = 1 if cls == "sorcerer" else 2
    gx = 0 if cls == "sorcerer" else 1
    return OX + hx + gx, by + 2 - lift + gy


def effects(cls, view, pose):
    """Projectile and glow layers (frame coords) for an attack pose."""
    out = []
    if cls == "paladin":
        if pose not in (4, 5):
            return out
        far = pose == 5
        if view == "down":
            out.append((arrow("down"), 31, 50 + (8 if far else 0)))
            if not far:
                out.append((["X"] * 5, 31, 44))
        elif view == "side":
            out.append(([arrow("right")[0]], 46 + (8 if far else 0), 32))
            if not far:
                out.append((["XXXX"], 42, 32))
        else:
            out.append((arrow("up"), 31, 2 - (6 if far else 0)))
        return out
    gx, gy = staff_top(cls, view, pose)
    mat = "O"
    if pose in (2, 3):
        r = 1 if pose == 2 else 2
        out.append((ball(r, "X", mat), gx - r, gy - r))
    if pose in (4, 5):
        far = pose == 5
        if cls == "sorcerer":
            proj = ball(3 if not far else 2, "X", "O")
        else:
            proj = shards(view)
        ph, pw = len(proj), len(proj[0])
        if view == "down":
            cx, cy = 31, 53 + (6 if far else 0)
        elif view == "side":
            cx, cy = 48 + (8 if far else 0), 32
        else:
            cx, cy = 31, 10 - (6 if far else 0)
        out.append((proj, cx - pw // 2, cy - ph // 2))
    return out


# ------------------------------------------------------------ frames
def _shift(layers, dy):
    return [(r, x, y + dy) for r, x, y in layers]


def compose(cls, view, rows, pose=0, extra_front=(), hide=False, weapon=True, wdy=0):
    """Weapon behind, body, weapon in front, then the hands, each part
    with its own outline like the knight's sword."""
    pal = paint.PALETTES[cls]
    neck = len(rows) - 14
    behind, front = weapon_layers(cls, view, pose) if weapon else ([], [])
    behind, front = _shift(behind, wdy), _shift(front, wdy)
    body = hide_hands(rows, neck) if hide else rows
    im = Image.new("RGBA", (F, F), (0, 0, 0, 0))
    if behind:
        im.alpha_composite(paint.render(behind, pal))
    im.alpha_composite(paint.render([(body, OX, oy(rows))], pal))
    if front:
        im.alpha_composite(paint.render(front, pal))
        if not hide:
            im.alpha_composite(paint.render([(hands_only(rows, neck), OX, oy(rows))], pal, outline=False))
    if extra_front:
        im.alpha_composite(paint.render(list(extra_front), pal))
    return im


def view_of(direction):
    return "side" if direction in ("left", "right") else direction


def finish(im, direction):
    return ImageOps.mirror(im) if direction == "left" else im


def idle_frame(cls, direction, i):
    view = view_of(direction)
    dy = [0, 0, 1, 1, 1, 0][i]
    rows = bob(body_rows(cls, view), cls, dy)
    return finish(compose(cls, view, rows, wdy=dy), direction)


def walk_frame(cls, direction, i):
    view = view_of(direction)
    rows = body_rows(cls, view)
    if view == "side":
        s = [2, 1, 0, -2, -1, 0][i] if not CLASSES[cls]["robe"] else [1, 1, 0, -1, -1, 0][i]
        rows = stride(rows, cls, s)
    else:
        side, amt = [("left", 1), ("left", 2), (None, 0), ("right", 1), ("right", 2), (None, 0)][i]
        if side:
            rows = lift_foot(rows, cls, side, amt if not CLASSES[cls]["robe"] else 1)
    dy = [0, 1, 0, 0, 1, 0][i]
    rows = bob(rows, cls, dy)
    return finish(compose(cls, view, rows, wdy=dy), direction)


def attack_frame(cls, direction, i):
    view = view_of(direction)
    rows = body_rows(cls, view)
    hide = cls == "paladin" and i in (1, 2, 3, 4, 5)
    if hide and view == "side":
        hide = True
    fx = effects(cls, view, i)
    im = compose(cls, view, rows, pose=i, extra_front=fx, hide=hide)
    if hide:
        # hands on the grip and on the string
        hand = paint.render([(["FF", "FF"], 0, 0)], paint.PALETTES[cls])
        by = oy(rows)
        if view == "down":
            spots = [(OX + 12, by + 20), (OX + 12, by + 16 + (0 if i in (2, 3) else 3))]
        elif view == "side":
            spots = [(OX + 20, by + 15), (OX + 15 if i in (2, 3) else OX + 18, by + 15)]
        else:
            spots = []
        for x, y in spots:
            im.alpha_composite(hand.crop((0, 0, 4, 4)), (x - 1, y - 1))
    return finish(im, direction)


def white(im):
    out = im.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            if px[x, y][3]:
                px[x, y] = (255, 255, 255, 255)
    return out


def hit_frame(cls, direction, i):
    base = idle_frame(cls, direction, 0)
    return white(base) if i == 1 else base


def kneel_rows(rows, cls, amount):
    """Upper body sinks into the legs (or the robe folds)."""
    h = len(rows)
    keep = 2
    top = rows[: h - keep]
    feet = rows[h - keep:]
    # drop `amount` rows from just above the feet
    cut = h - keep - amount
    cut_top = top[:cut - 6] + top[cut - 6 + amount: cut] if amount else top
    new_top = top[:max(0, len(top) - amount - 4)] + top[len(top) - 4:]
    pad = ["." * len(rows[0])] * amount
    return pad + new_top + feet


def lying(cls, direction):
    """Body lying on the floor, from the side view, head toward facing."""
    rows = body_rows(cls, "side")
    im = compose(cls, "side", rows, weapon=False)
    bbox = im.getbbox()
    fig = im.crop(bbox).rotate(-90, expand=True)  # head to the right
    if direction == "left":
        fig = ImageOps.mirror(fig)
    canvas = Image.new("RGBA", (F, F), (0, 0, 0, 0))
    x = (F - fig.width) // 2
    y = 48 - fig.height
    canvas.alpha_composite(fig, (x, y))
    return canvas


def dropped_weapon(cls):
    pal = paint.PALETTES[cls]
    if cls == "paladin":
        bw = transpose(bow_vertical(17, 2))
        return paint.render([(bw, 0, 0)], pal, size=(24, 8))
    st, _ = staff(cls, 22)
    return paint.render([(transpose(st), 0, 0)], pal, size=(26, 10))


def death_frame(cls, direction, i):
    view = view_of(direction)
    rows = body_rows(cls, view)
    if i == 0:
        return idle_frame(cls, direction, 0)
    if i == 1:
        return finish(compose(cls, view, bob(rows, cls, 1)), direction)
    if i in (2, 3, 4):
        amount = {2: 3, 3: 5, 4: 6}[i]
        kr = kneel_rows(rows, cls, amount)
        im = compose(cls, view, kr, weapon=(i == 2))
        if i >= 3:
            wp = dropped_weapon(cls)
            im2 = Image.new("RGBA", (F, F), (0, 0, 0, 0))
            im2.alpha_composite(wp, (6, 48 - wp.height + 2))
            im2.alpha_composite(im)
            im = im2
        return finish(im, direction)
    im = Image.new("RGBA", (F, F), (0, 0, 0, 0))
    wp = dropped_weapon(cls)
    im.alpha_composite(wp, (4, 49 - wp.height))
    body = lying(cls, direction if direction != "left" else "right")
    im.alpha_composite(body)
    if i >= 7:
        # settle: one pixel lower
        im2 = Image.new("RGBA", (F, F), (0, 0, 0, 0))
        im2.alpha_composite(im, (0, 1))
        im = im2
    return finish(im, direction)


# ------------------------------------------------------------ sheets
MAIN_ROWS = {"idle": (0, 6, idle_frame), "attack": (5, 7, attack_frame), "walk": (10, 6, walk_frame)}
FX_ROWS = {"death": (0, 9, death_frame), "hitflash": (5, 3, hit_frame)}


def build(cls, out_dir):
    main = Image.new("RGBA", (7 * F, 14 * F), (0, 0, 0, 0))
    for _, (row0, count, fn) in MAIN_ROWS.items():
        for d, direction in enumerate(DIRS):
            for i in range(count):
                main.alpha_composite(fn(cls, direction, i), (i * F, (row0 + d) * F))
    fx = Image.new("RGBA", (9 * F, 9 * F), (0, 0, 0, 0))
    for _, (row0, count, fn) in FX_ROWS.items():
        for d, direction in enumerate(DIRS):
            for i in range(count):
                fx.alpha_composite(fn(cls, direction, i), (i * F, (row0 + d) * F))
    main.save(os.path.join(out_dir, f"{cls}.png"))
    fx.save(os.path.join(out_dir, f"{cls}_fx.png"))
    return main, fx


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
        os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "entities", "player", "sprites")
    for c in CLASSES:
        build(c, out)
        print("built", c)
