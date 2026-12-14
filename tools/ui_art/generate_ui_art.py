#!/usr/bin/env python3
"""Draws the fantasy UI kit used by the menus (frames, buttons, backgrounds).

Everything is drawn procedurally with Pillow so the look can be tweaked and
regenerated:  python3 tools/ui_art/generate_ui_art.py
Output goes to assets/ui/fantasy/.  Frames and buttons are drawn at 1 art
pixel = 1 px and upscaled x2 with nearest neighbour, so their 9-slice margins
are in screen pixels.  Backgrounds are saved at art size and scaled in Godot
with nearest filtering.
"""
import math
import os
import random

from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "ui", "fantasy")


def hexc(value, alpha=255):
    value = value.lstrip("#")
    return (int(value[0:2], 16), int(value[2:4], 16), int(value[4:6], 16), alpha)


def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(4))


BAYER4 = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def dither_pick(a, b, t, x, y):
    """Two-colour ordered dithering, keeps gradients looking pixel-art."""
    return b if t * 16 > BAYER4[y % 4][x % 4] + 0.5 else a


def save(img, name, scale=2):
    if scale != 1:
        img = img.resize((img.width * scale, img.height * scale), Image.NEAREST)
    img.save(os.path.join(OUT, name))


# ---------------------------------------------------------------- palette
OUTLINE = hexc("#120A10")
GOLD_HI = hexc("#FFE79A")
GOLD = hexc("#E8B84A")
GOLD_MID = hexc("#C48A2C")
GOLD_LO = hexc("#7E5216")
NAVY = hexc("#141B35")
NAVY_HI = hexc("#232C52")
NAVY_LO = hexc("#0C1126")
GEM = hexc("#3E8EF0")
GEM_HI = hexc("#BFE6FF")
GEM_LO = hexc("#1C4CA8")
CLEAR = (0, 0, 0, 0)


def rounded_mask(w, h, x, y, r=1):
    """True for pixels cut away to make pixel-rounded corners."""
    cx = min(x, w - 1 - x)
    cy = min(y, h - 1 - y)
    return cx + cy < r


# ---------------------------------------------------------------- buttons
BUTTONS = {
    #          top          bottom       highlight    shadow
    "red": ("#D8473C", "#8E1D1D", "#F27A62", "#5E1013"),
    "green": ("#5FCB4E", "#237A2C", "#A6EE7E", "#164C1C"),
    "gold": ("#FFC94A", "#D9801C", "#FFF0A0", "#8A4A0E"),
    "navy": ("#2A3766", "#121A3A", "#45558F", "#0A0F24"),
    "disabled": ("#6E6A78", "#45424E", "#8E8A98", "#2E2C36"),
}


def draw_button(top, bottom, hi, lo, pressed=False, w=16, h=16):
    img = Image.new("RGBA", (w, h), CLEAR)
    px = img.load()
    top, bottom, hi, lo = hexc(top), hexc(bottom), hexc(hi), hexc(lo)
    if pressed:
        top, bottom = mix(top, lo, 0.35), mix(bottom, lo, 0.35)
    for y in range(h):
        for x in range(w):
            if rounded_mask(w, h, x, y, 2):
                continue
            edge = min(x, y, w - 1 - x, h - 1 - y)
            if edge == 0:
                px[x, y] = OUTLINE
            elif edge == 1:
                # gold rim, lit from the top-left
                if y == 1 or x == 1:
                    px[x, y] = GOLD_HI if not pressed else GOLD
                elif y == h - 2 or x == w - 2:
                    px[x, y] = GOLD_LO
                else:
                    px[x, y] = GOLD
            elif edge == 2:
                px[x, y] = GOLD_MID if (y == h - 3 or x == w - 3) else mix(GOLD_LO, OUTLINE, 0.3)
            else:
                # flat two-tone fill: the centre is stretched by the 9-slice,
                # so dithering here would turn into blotches
                color = top if y < h // 2 else bottom
                if y == 3 and not pressed:
                    color = hi
                elif y == h - 4:
                    color = lo
                px[x, y] = color
    # rounded-corner inner pixels get the outline colour
    for (x, y) in [(1, 1), (w - 2, 1), (1, h - 2), (w - 2, h - 2)]:
        px[x, y] = OUTLINE
    return img


# ---------------------------------------------------------------- frames
def draw_gem(px, cx, cy):
    """3x3 diamond gem set in a gold claw."""
    for dx, dy in [(0, -2), (-2, 0), (2, 0), (0, 2), (-1, -1), (1, -1), (-1, 1), (1, 1)]:
        px[cx + dx, cy + dy] = GOLD_LO
    for dx, dy in [(0, -1), (-1, 0), (0, 0), (1, 0), (0, 1)]:
        px[cx + dx, cy + dy] = GEM
    px[cx - 1, cy] = GEM_HI
    px[cx, cy - 1] = GEM_HI
    px[cx + 1, cy] = GEM_LO
    px[cx, cy + 1] = GEM_LO


def draw_ornate_frame(size=32):
    img = Image.new("RGBA", (size, size), CLEAR)
    px = img.load()
    w = h = size
    for y in range(h):
        for x in range(w):
            if rounded_mask(w, h, x, y, 2):
                continue
            edge = min(x, y, w - 1 - x, h - 1 - y)
            if edge == 0:
                px[x, y] = OUTLINE
            elif edge in (1, 2):
                lit = (y <= 2 or x <= 2) and not (y >= h - 3 or x >= w - 3)
                shade = y >= h - 3 or x >= w - 3
                px[x, y] = GOLD_HI if (lit and edge == 1) else (GOLD_LO if shade else GOLD)
            elif edge == 3:
                px[x, y] = OUTLINE
            elif edge == 4:
                px[x, y] = GOLD_MID
            elif edge == 5:
                px[x, y] = NAVY_LO
            else:
                px[x, y] = NAVY
    for (x, y) in [(1, 1), (w - 2, 1), (1, h - 2), (w - 2, h - 2)]:
        px[x, y] = OUTLINE
    # corner ornaments: a gold plate with a blue gem
    for (cx, cy) in [(5, 5), (w - 6, 5), (5, h - 6), (w - 6, h - 6)]:
        for dy in range(-3, 4):
            for dx in range(-3, 4):
                if abs(dx) + abs(dy) <= 4:
                    px[cx + dx, cy + dy] = OUTLINE
        for dy in range(-2, 3):
            for dx in range(-2, 3):
                if abs(dx) + abs(dy) <= 3:
                    px[cx + dx, cy + dy] = GOLD if dy < 1 else GOLD_MID
        draw_gem(px, cx, cy)
    # small centre studs on each side (stretch evenly as they sit in the edge)
    return img


def draw_card_frame(size=12, fill=None, border=None):
    fill = fill or hexc("#1D2648")
    border = border or GOLD_MID
    img = Image.new("RGBA", (size, size), CLEAR)
    px = img.load()
    for y in range(size):
        for x in range(size):
            if rounded_mask(size, size, x, y, 2):
                continue
            edge = min(x, y, size - 1 - x, size - 1 - y)
            if edge == 0:
                px[x, y] = OUTLINE
            elif edge == 1:
                px[x, y] = GOLD if (y == 1 or x == 1) else border
            elif edge == 2:
                px[x, y] = mix(fill, OUTLINE, 0.45)
            else:
                px[x, y] = fill if y > 3 else mix(fill, hexc("#FFFFFF"), 0.06)
    for (x, y) in [(1, 1), (size - 2, 1), (1, size - 2), (size - 2, size - 2)]:
        px[x, y] = OUTLINE
    return img


def draw_plaque(w=32, h=16):
    """Red title plaque with gold rim and pointed ends."""
    img = Image.new("RGBA", (w, h), CLEAR)
    px = img.load()
    top, bottom = hexc("#C93A34"), hexc("#7A1518")
    for y in range(h):
        for x in range(w):
            # notch the ends into a banner shape
            mid = (h - 1) / 2
            inset = int(abs(y - mid) * 0.5)
            if x < inset or x > w - 1 - inset:
                continue
            edge = min(x - inset, y, w - 1 - inset - x, h - 1 - y)
            if edge == 0:
                px[x, y] = OUTLINE
            elif edge == 1:
                px[x, y] = GOLD_HI if y <= 2 else (GOLD_LO if y >= h - 3 else GOLD)
            elif edge == 2:
                px[x, y] = GOLD_LO
            else:
                px[x, y] = top if y < h // 2 else bottom
                if y == 3:
                    px[x, y] = hexc("#E86452")
    return img


def draw_field(size=12):
    img = Image.new("RGBA", (size, size), CLEAR)
    px = img.load()
    fill = hexc("#0A0F22")
    for y in range(size):
        for x in range(size):
            if rounded_mask(size, size, x, y, 2):
                continue
            edge = min(x, y, size - 1 - x, size - 1 - y)
            if edge == 0:
                px[x, y] = GOLD_MID
            elif edge == 1 and y == 1:
                px[x, y] = OUTLINE
            else:
                px[x, y] = fill
    return img


def draw_bar(fill_top, fill_bottom, w=8, h=8):
    img = Image.new("RGBA", (w, h), CLEAR)
    px = img.load()
    a, b = hexc(fill_top), hexc(fill_bottom)
    for y in range(h):
        for x in range(w):
            t = y / (h - 1)
            px[x, y] = dither_pick(a, b, t, x, y)
            if y == 0:
                px[x, y] = mix(a, hexc("#FFFFFF"), 0.45)
    return img


def draw_bar_frame(w=12, h=10):
    img = Image.new("RGBA", (w, h), CLEAR)
    px = img.load()
    for y in range(h):
        for x in range(w):
            if rounded_mask(w, h, x, y, 1):
                continue
            edge = min(x, y, w - 1 - x, h - 1 - y)
            if edge == 0:
                px[x, y] = OUTLINE
            elif edge == 1:
                px[x, y] = GOLD if y == 1 else GOLD_MID
            else:
                px[x, y] = hexc("#0A0E1C")
    return img


# ---------------------------------------------------------------- backgrounds
def vgrad(img, y0, y1, stops):
    px = img.load()
    for y in range(y0, y1):
        t = (y - y0) / max(1, y1 - y0 - 1)
        seg = min(int(t * (len(stops) - 1)), len(stops) - 2)
        local = t * (len(stops) - 1) - seg
        a, b = stops[seg], stops[seg + 1]
        for x in range(img.width):
            px[x, y] = dither_pick(a, b, local, x, y)


def ridge(img, base_y, amp, color, seed, freq=1.0, snow=None):
    rnd = random.Random(seed)
    px = img.load()
    phases = [rnd.random() * 6.28 for _ in range(3)]
    heights = []
    for x in range(img.width):
        u = x / img.width * freq
        y = base_y - amp * (
            0.55 * abs(math.sin(u * 5.0 + phases[0]))
            + 0.3 * abs(math.sin(u * 11.0 + phases[1]))
            + 0.15 * math.sin(u * 23.0 + phases[2])
        )
        heights.append(int(y))
    for x, top in enumerate(heights):
        for y in range(max(0, top), img.height):
            px[x, y] = color
        if snow is not None:
            for y in range(max(0, top), min(img.height, top + 3)):
                if y - top < 2 or (x + y) % 2 == 0:
                    px[x, y] = snow
    return heights


def hill(img, base_y, amp, color, seed, shade=None, freq=1.0):
    rnd = random.Random(seed)
    px = img.load()
    p1, p2 = rnd.random() * 6.28, rnd.random() * 6.28
    tops = []
    for x in range(img.width):
        u = x / img.width * freq
        top = int(base_y - amp * (0.6 * math.sin(u * 3.1 + p1) + 0.4 * math.sin(u * 7.3 + p2)))
        tops.append(top)
        for y in range(max(0, top), img.height):
            px[x, y] = color
        if shade is not None and 0 <= top < img.height:
            px[x, top] = shade
    return tops


def pine(px, w, h, cx, base, height, body, light, dark):
    for i in range(height):
        y = base - i
        half = int((height - i) * 0.42) + (1 if i % 3 == 0 else 0)
        for dx in range(-half, half + 1):
            x = cx + dx
            if 0 <= x < w and 0 <= y < h:
                px[x, y] = light if dx < -half // 2 and i % 3 else (dark if dx > half // 2 else body)
    for y in range(base, min(h, base + 3)):
        if 0 <= cx < w:
            px[cx, y] = hexc("#2A1A12")


def round_tree(px, w, h, cx, base, r, body, light, dark):
    cy = base - r - 2
    for y in range(cy - r, cy + r + 1):
        for x in range(cx - r, cx + r + 1):
            if (x - cx) ** 2 + (y - cy) ** 2 <= r * r + 1 and 0 <= x < w and 0 <= y < h:
                c = body
                if (x - cx) + (y - cy) < -r * 0.6:
                    c = light
                elif (x - cx) + (y - cy) > r * 0.7:
                    c = dark
                px[x, y] = c
    for y in range(cy + r, min(h, base + 1)):
        if 0 <= cx < w:
            px[cx, y] = hexc("#5A3A22")


def castle(px, w, h, cx, base, scale, stone, stone_dark, roof, window, silhouette=False):
    """Small castle: keep + two towers with pointed roofs."""
    def rect(x0, y0, x1, y1, c):
        for y in range(max(0, y0), min(h, y1)):
            for x in range(max(0, x0), min(w, x1)):
                px[x, y] = c

    s = scale
    keep_w, keep_h = 14 * s, 10 * s
    rect(cx - keep_w // 2, base - keep_h, cx + keep_w // 2, base, stone)
    for i in range(cx - keep_w // 2, cx + keep_w // 2, 2 * s):
        rect(i, base - keep_h - s, i + s, base - keep_h, stone)
    for side in (-1, 1):
        tx = cx + side * (keep_w // 2 + 2 * s)
        tw, th = 5 * s, 17 * s
        rect(tx - tw // 2, base - th, tx + tw // 2 + 1, base, stone if side < 0 else stone_dark)
        for i in range(4 * s):
            half = (tw // 2 + 1) - i // 2
            if half < 0:
                break
            rect(tx - half, base - th - i, tx + half + 1, base - th - i + 1, roof)
        rect(tx, base - th + 3 * s, tx + 1, base - th + 5 * s, window)
    mid_h = 22 * s
    rect(cx - 3 * s, base - mid_h, cx + 3 * s, base - keep_h, stone)
    for i in range(6 * s):
        half = 3 * s + 1 - i // 2
        if half < 0:
            break
        rect(cx - half, base - mid_h - i, cx + half, base - mid_h - i + 1, roof)
    rect(cx - 1, base - mid_h + 3 * s, cx + 1, base - mid_h + 6 * s, window)
    rect(cx - 2 * s, base - 5 * s, cx + 2 * s, base, stone_dark)
    if not silhouette:
        for wx in (cx - 4 * s, cx + 4 * s):
            rect(wx, base - 7 * s, wx + 1, base - 5 * s, window)


def forest_background(w, h, seed=7):
    img = Image.new("RGBA", (w, h), NAVY)
    px = img.load()
    horizon = int(h * (0.34 if h > w else 0.42))
    vgrad(img, 0, horizon, [hexc("#141433"), hexc("#3A2A5E"), hexc("#8A4A6E"), hexc("#E39A6C")])
    rnd = random.Random(seed)
    for _ in range(w * h // 260):
        x, y = rnd.randrange(w), rnd.randrange(int(horizon * 0.6))
        px[x, y] = hexc("#FFF2C8") if rnd.random() < 0.3 else hexc("#B9B6E6")
    # moon
    mx, my, mr = int(w * 0.78), int(horizon * 0.28), max(4, w // 40)
    for y in range(my - mr, my + mr + 1):
        for x in range(mx - mr, mx + mr + 1):
            if (x - mx) ** 2 + (y - my) ** 2 <= mr * mr:
                px[x, y] = hexc("#FFF3C4") if (x - mx) + (y - my) < mr * 0.4 else hexc("#E9D49A")
    ridge(img, horizon + 2, horizon * 0.35, hexc("#3B2E5C"), seed + 1)
    castle_scale = 1 if w < 300 else 2
    castle(px, w, h, w // 2, horizon - int(horizon * 0.02), castle_scale,
           hexc("#2A2347"), hexc("#221C3C"), hexc("#1C1733"), hexc("#FFC864"), silhouette=True)
    ridge(img, horizon + 8, horizon * 0.12, hexc("#2C2448"), seed + 2, freq=1.7)
    layers = [
        ("#1F3A44", "#2B4C52", "#162C34", 0.0, 12),
        ("#183530", "#22493D", "#102722", 0.10, 16),
        ("#12291F", "#1B3D2B", "#0B1C15", 0.24, 20),
        ("#0C1D16", "#15301F", "#07130E", 0.40, 26),
    ]
    span = h - horizon
    for i, (body, light, dark, offset, size) in enumerate(layers):
        base = horizon + int(span * offset) + 6
        hill(img, base + size // 2, 3, hexc(body), seed + 10 + i, freq=2.0)
        step = max(4, size // 2)
        x = -rnd.randrange(step)
        while x < w + step:
            tree_h = size + rnd.randrange(-size // 4, size // 3 + 1)
            pine(px, w, h, x, base + size // 2 + rnd.randrange(3), tree_h,
                 hexc(body), hexc(light), hexc(dark))
            x += step + rnd.randrange(-2, 3)
        # fill below so the next layer always sits on solid ground
        for y in range(base + size // 2 + 2, h):
            for xx in range(w):
                px[xx, y] = hexc(body)
    for _ in range(w * h // 1800):
        x, y = rnd.randrange(w), rnd.randrange(horizon + span // 4, h)
        px[x, y] = hexc("#FFE58A")
    # darken the very bottom so menus on top keep contrast
    for y in range(int(h * 0.82), h):
        t = (y - h * 0.82) / (h * 0.18)
        for x in range(w):
            if BAYER4[y % 4][x % 4] < t * 10:
                px[x, y] = hexc("#050C08")
    return img


def cloud(px, w, h, cx, cy, size, rnd):
    blobs = [(0, 0, size)] + [
        (rnd.randint(-size * 2, size * 2), rnd.randint(-size // 2, size // 3), rnd.randint(size // 2, size))
        for _ in range(4)
    ]
    for bx, by, r in blobs:
        for y in range(cy + by - r, cy + by + r + 1):
            for x in range(cx + bx - r * 2, cx + bx + r * 2 + 1):
                if ((x - cx - bx) / 2) ** 2 + (y - cy - by) ** 2 <= r * r and 0 <= x < w and 0 <= y < h:
                    px[x, y] = hexc("#FFFFFF") if y < cy + by else hexc("#D8ECFA")


def sky_background(w, h, seed=11):
    img = Image.new("RGBA", (w, h), hexc("#6CC0F4"))
    px = img.load()
    rnd = random.Random(seed)
    horizon = int(h * (0.46 if h > w else 0.52))
    vgrad(img, 0, horizon, [hexc("#3F8FE0"), hexc("#6CC0F4"), hexc("#BDE8FF")])
    for _ in range(4 if w < 300 else 7):
        cloud(px, w, h, rnd.randrange(w), rnd.randrange(int(horizon * 0.15), int(horizon * 0.6)),
              rnd.randint(4, 7) * (1 if w < 300 else 2), rnd)
    ridge(img, horizon - 4, horizon * 0.42, hexc("#7C93C9"), seed + 1, snow=hexc("#F4F8FF"))
    ridge(img, horizon + 2, horizon * 0.22, hexc("#6A80B6"), seed + 2, freq=1.4, snow=hexc("#E6EEFF"))
    tops = hill(img, horizon + 10, 6, hexc("#62B84E"), seed + 3, shade=hexc("#9AE07A"), freq=1.2)
    s = 1 if w < 300 else 2
    cx = int(w * 0.62)
    castle(px, w, h, cx, tops[cx] + 1, s, hexc("#E4DCCB"), hexc("#B9AE9C"), hexc("#3E62B8"), hexc("#2A2A44"))
    # waterfall cliff on the left
    cliff_x = int(w * 0.16)
    for y in range(horizon - 10, h):
        for x in range(0, cliff_x + int(math.sin(y * 0.3) * 2)):
            px[x, y] = hexc("#7A6A5C") if (x + y) % 7 else hexc("#5E5046")
    for y in range(horizon - 14, horizon - 9):
        for x in range(0, cliff_x + 3):
            px[x, y] = hexc("#5FB24C")
    for y in range(horizon - 9, h):
        for x in range(cliff_x - 4, cliff_x + 1):
            px[x, y] = hexc("#FFFFFF") if (x * 3 + y) % 5 else hexc("#A9DEFF")
    tops2 = hill(img, horizon + int((h - horizon) * 0.28), 7, hexc("#3F9A3C"), seed + 4,
                 shade=hexc("#6CC655"), freq=1.6)
    for x in range(rnd.randrange(6), w, 9 if w < 300 else 14):
        if x > cliff_x + 3:
            round_tree(px, w, h, x, tops2[x] + 1, rnd.randint(3, 5) * s,
                       hexc("#2E8A35"), hexc("#5CC04E"), hexc("#1D5E25"))
    tops3 = hill(img, horizon + int((h - horizon) * 0.55), 6, hexc("#2C7A30"), seed + 5,
                 shade=hexc("#4FA846"), freq=1.3)
    for x in range(rnd.randrange(8), w, 11 if w < 300 else 18):
        round_tree(px, w, h, x, tops3[x] + 1, rnd.randint(4, 7) * s,
                   hexc("#226B2A"), hexc("#3E9A3C"), hexc("#154A1C"))
    hill(img, horizon + int((h - horizon) * 0.8), 4, hexc("#1F5A24"), seed + 6, shade=hexc("#3A8C36"), freq=2)
    for _ in range(w * h // 300):
        x, y = rnd.randrange(w), rnd.randrange(horizon + (h - horizon) // 3, h)
        if px[x, y][1] > 60:
            px[x, y] = rnd.choice([hexc("#FFE36B"), hexc("#FF8FB0"), hexc("#FFFFFF")])
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, colors in BUTTONS.items():
        save(draw_button(*colors), f"button_{name}.png")
        save(draw_button(*colors, pressed=True), f"button_{name}_pressed.png")
    save(draw_ornate_frame(), "frame_ornate.png")
    save(draw_card_frame(), "frame_card.png")
    save(draw_card_frame(fill=hexc("#2A1F3A"), border=GOLD), "frame_card_alt.png")
    save(draw_plaque(), "plaque_red.png")
    save(draw_field(), "field.png")
    save(draw_bar_frame(), "bar_frame.png")
    save(forest_background(216, 480), "bg_forest_portrait.png", scale=1)
    save(forest_background(427, 240), "bg_forest_landscape.png", scale=1)
    save(sky_background(216, 480), "bg_sky_portrait.png", scale=1)
    save(sky_background(427, 240), "bg_sky_landscape.png", scale=1)
    print("UI art written to", os.path.normpath(OUT))


if __name__ == "__main__":
    main()
