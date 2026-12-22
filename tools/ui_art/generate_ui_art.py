#!/usr/bin/env python3
"""Draws the UI kit for the menus in a classic medieval MMORPG style:
weathered stone panels, dark iron and bronze trim with rivets, embossed
metal buttons and sunken slots for fields and bars.

All art is original and drawn procedurally with Pillow + numpy, so it can be
tweaked and regenerated:

    python3 tools/ui_art/generate_ui_art.py

Output goes to assets/ui/fantasy/.  Each image is a 9-slice used by
scripts/ui/fantasy_skin.gd (centre and edges tile, so the stone grain is
never stretched); the margins there must match the ones noted here.
"""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "ui", "art", "fantasy")
RNG = np.random.default_rng(42)


def hexc(value, alpha=255):
    value = value.lstrip("#")
    return (int(value[0:2], 16), int(value[2:4], 16), int(value[4:6], 16), alpha)


def stone(w, h, base, var=14, speck=0.06, blotch=True):
    """Stone / metal grain: base colour + fine noise + soft blotches."""
    arr = np.zeros((h, w, 4), dtype=np.float32)
    arr[..., :3] = np.array(base[:3], dtype=np.float32)
    arr[..., 3] = 255
    noise = RNG.normal(0, var, (h, w))
    if blotch:
        low = RNG.normal(0, 1, (max(2, h // 6), max(2, w // 6)))
        low_img = Image.fromarray(((low - low.min()) / (np.ptp(low) + 1e-6) * 255).astype(np.uint8))
        low_img = low_img.resize((w, h), Image.BICUBIC)
        noise += (np.asarray(low_img, dtype=np.float32) - 128) / 128 * var * 0.9
    specks = RNG.random((h, w)) < speck
    noise[specks] -= var * 1.6
    arr[..., :3] += noise[..., None]
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")


def mask_rr(w, h, box, r):
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).rounded_rectangle(box, radius=r, fill=255)
    return m


def put(canvas, layer, mask):
    layer = layer.copy()
    layer.putalpha(mask)
    canvas.alpha_composite(layer)


def bevel(canvas, box, light, dark, width=2, inset=False):
    """Raised (or sunken) bevel lines along a rectangle."""
    d = ImageDraw.Draw(canvas)
    x0, y0, x1, y1 = box
    top, bottom = (dark, light) if inset else (light, dark)
    for i in range(width):
        a = 255 - i * 70
        d.line([(x0 + i, y0 + i), (x1 - i, y0 + i)], fill=top[:3] + (a,))
        d.line([(x0 + i, y0 + i), (x0 + i, y1 - i)], fill=top[:3] + (a,))
        d.line([(x0 + i, y1 - i), (x1 - i, y1 - i)], fill=bottom[:3] + (a,))
        d.line([(x1 - i, y0 + i), (x1 - i, y1 - i)], fill=bottom[:3] + (a,))


def rivet(canvas, cx, cy, r=2.5):
    d = ImageDraw.Draw(canvas)
    d.ellipse([cx - r - 1, cy - r - 1, cx + r + 1, cy + r + 1], fill=hexc("#120E0A"))
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=hexc("#9C7A3E"))
    d.ellipse([cx - r + 0.5, cy - r + 0.5, cx + 0.2, cy + 0.2], fill=hexc("#E9CF8E"))
    d.point((cx + r * 0.4, cy + r * 0.4), fill=hexc("#5A3E18"))


def bronze_trim(canvas, box, r=4, width=2):
    """Thin bronze band with a light top edge."""
    w, h = canvas.size
    outer = mask_rr(w, h, box, r)
    inner = mask_rr(w, h, [box[0] + width, box[1] + width, box[2] - width, box[3] - width], max(0, r - width))
    band = Image.fromarray(np.clip(np.asarray(outer, np.int16) - np.asarray(inner, np.int16), 0, 255).astype(np.uint8))
    grad = Image.new("RGBA", (w, h))
    gd = ImageDraw.Draw(grad)
    for y in range(h):
        t = y / max(1, h - 1)
        c = tuple(int(a + (b - a) * t) for a, b in zip(hexc("#D8B46A"), hexc("#6E4C1C")))
        gd.line([(0, y), (w, y)], fill=c)
    put(canvas, grad, band)


def corner_bracket(canvas, x, y, sx, sy, size=18):
    """L-shaped iron corner plate with bronze edge and two rivets."""
    d = ImageDraw.Draw(canvas)
    t = 7
    pts = [(x, y), (x + sx * size, y), (x + sx * size, y + sy * t), (x + sx * t, y + sy * t),
           (x + sx * t, y + sy * size), (x, y + sy * size)]
    d.polygon(pts, fill=hexc("#120E0A"))
    inner = [(x + sx * 1, y + sy * 1), (x + sx * (size - 1), y + sy * 1), (x + sx * (size - 1), y + sy * (t - 1)),
             (x + sx * (t - 1), y + sy * (t - 1)), (x + sx * (t - 1), y + sy * (size - 1)), (x + sx * 1, y + sy * (size - 1))]
    d.polygon(inner, fill=hexc("#8E6A30"))
    inner2 = [(x + sx * 2, y + sy * 2), (x + sx * (size - 2), y + sy * 2), (x + sx * (size - 2), y + sy * (t - 2)),
              (x + sx * (t - 2), y + sy * (t - 2)), (x + sx * (t - 2), y + sy * (size - 2)), (x + sx * 2, y + sy * (size - 2))]
    d.polygon(inner2, fill=hexc("#B8914C"))
    rivet(canvas, x + sx * 3.5, y + sy * 3.5, 2)
    rivet(canvas, x + sx * (size - 4), y + sy * 3.5, 1.6)
    rivet(canvas, x + sx * 3.5, y + sy * (size - 4), 1.6)


# --------------------------------------------------------------- panels
def draw_frame(size=128):
    """Main window: iron border, bronze trim, stone fill, corner brackets. Margin 40."""
    w = h = size
    c = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    # soft drop shadow
    sh = mask_rr(w, h, [3, 5, w - 3, h - 1], 8).filter(ImageFilter.GaussianBlur(2.5))
    put(c, Image.new("RGBA", (w, h), (0, 0, 0, 255)), sh.point(lambda v: v * 160 // 255))
    put(c, Image.new("RGBA", (w, h), hexc("#0C0A08")), mask_rr(w, h, [2, 2, w - 3, h - 4], 7))
    put(c, stone(w, h, hexc("#4A4540"), 12), mask_rr(w, h, [3, 3, w - 4, h - 5], 6))   # iron band
    bevel(c, [3, 3, w - 4, h - 5], hexc("#8C857A"), hexc("#1A1714"), 2)
    bronze_trim(c, [8, 8, w - 9, h - 10], 4, 2)
    put(c, Image.new("RGBA", (w, h), hexc("#0E0C0A")), mask_rr(w, h, [10, 10, w - 11, h - 12], 3))
    put(c, stone(w, h, hexc("#2C2824"), 10), mask_rr(w, h, [11, 11, w - 12, h - 13], 2))  # stone fill
    bevel(c, [11, 11, w - 12, h - 13], hexc("#0A0908"), hexc("#4E4740"), 1, inset=True)
    corner_bracket(c, 1, 1, 1, 1, 22)
    corner_bracket(c, w - 2, 1, -1, 1, 22)
    corner_bracket(c, 1, h - 3, 1, -1, 22)
    corner_bracket(c, w - 2, h - 3, -1, -1, 22)
    return c


def draw_card(base, size=48):
    """Sunken stone slab used for list items and boxes. Margin 14."""
    w = h = size
    c = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    put(c, Image.new("RGBA", (w, h), hexc("#0B0908")), mask_rr(w, h, [1, 1, w - 2, h - 3], 4))
    bronze_trim(c, [2, 2, w - 3, h - 4], 3, 1)
    put(c, stone(w, h, base, 9), mask_rr(w, h, [3, 3, w - 4, h - 5], 2))
    bevel(c, [3, 3, w - 4, h - 5], hexc("#0E0C0A"), hexc("#6A6156"), 2, inset=False)
    d = ImageDraw.Draw(c)
    d.line([(4, h - 2), (w - 5, h - 2)], fill=(0, 0, 0, 120))
    return c


# --------------------------------------------------------------- buttons
BUTTONS = {
    # kind: (plate colour, light bevel, dark bevel, text plate tint)
    "red": ("#5B534A", "#A39887", "#1E1A16"),       # default: carved stone
    "green": ("#3F5E2C", "#8FB46A", "#14200C"),     # confirm: mossy bronze-green
    "gold": ("#8E6A2E", "#E6C47C", "#3A2810"),      # selected: polished bronze
    "navy": ("#34383E", "#7E858E", "#121418"),      # icons: dark iron
    "disabled": ("#3A3733", "#5E5A54", "#1A1816"),
}


def draw_button(plate, light, dark, pressed=False, w=64, h=48):
    """Embossed metal plate with bronze rim and rivets.  Margins 14/12/14."""
    c = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    plate, light, dark = hexc(plate), hexc(light), hexc(dark)
    if pressed:
        plate = tuple(int(v * 0.78) if i < 3 else v for i, v in enumerate(plate))
    sh = mask_rr(w, h, [2, 4, w - 3, h - 1], 6).filter(ImageFilter.GaussianBlur(1.5))
    put(c, Image.new("RGBA", (w, h), (0, 0, 0, 255)), sh.point(lambda v: v * (90 if pressed else 170) // 255))
    top = 2 if pressed else 1
    box = [1, top, w - 2, h - 5 + top]
    put(c, Image.new("RGBA", (w, h), hexc("#0B0908")), mask_rr(w, h, box, 6))
    bronze_trim(c, [box[0] + 1, box[1] + 1, box[2] - 1, box[3] - 1], 5, 2)
    face = [box[0] + 3, box[1] + 3, box[2] - 3, box[3] - 3]
    put(c, stone(w, h, plate, 9, 0.03), mask_rr(w, h, face, 3))
    # subtle vertical shading so it reads as a raised plate
    shade = Image.new("RGBA", (w, h))
    sd = ImageDraw.Draw(shade)
    for y in range(face[1], face[3] + 1):
        t = (y - face[1]) / max(1, face[3] - face[1])
        a = int(70 * t) if not pressed else int(40 * (1 - t))
        sd.line([(face[0], y), (face[2], y)], fill=(0, 0, 0, a))
    c.alpha_composite(shade)
    bevel(c, face, light, dark, 2, inset=pressed)
    if not pressed:
        hl = Image.new("RGBA", (w, h))
        ImageDraw.Draw(hl).rounded_rectangle([face[0] + 3, face[1] + 2, face[2] - 3, face[1] + 6], 2,
                                             fill=(255, 255, 255, 28))
        c.alpha_composite(hl)
    for (x, y) in [(face[0] + 4, face[1] + 4), (face[2] - 4, face[1] + 4),
                   (face[0] + 4, face[3] - 4), (face[2] - 4, face[3] - 4)]:
        rivet(c, x, y, 1.4)
    return c


# --------------------------------------------------------------- misc
def draw_plaque(w=160, h=44):
    """Dark iron title bar with bronze edges and angled ends. Margins 36 / 12."""
    c = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    mid = (h - 4) / 2
    cut = 12

    def shape(inset):
        return [(cut + inset, 2 + inset), (w - cut - inset, 2 + inset), (w - 2 - inset, mid),
                (w - cut - inset, h - 6 - inset), (cut + inset, h - 6 - inset), (2 + inset, mid)]

    sh = Image.new("L", (w, h), 0)
    ImageDraw.Draw(sh).polygon([(x, y + 3) for x, y in shape(0)], fill=170)
    put(c, Image.new("RGBA", (w, h), (0, 0, 0, 255)), sh.filter(ImageFilter.GaussianBlur(1.5)))
    for inset, colour in [(0, hexc("#0B0908")), (1, hexc("#C9A15A")), (2.5, hexc("#6E4C1C")), (3.5, hexc("#0E0C0A"))]:
        m = Image.new("L", (w, h), 0)
        ImageDraw.Draw(m).polygon(shape(inset), fill=255)
        put(c, Image.new("RGBA", (w, h), colour), m)
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).polygon(shape(4.5), fill=255)
    put(c, stone(w, h, hexc("#5A2620"), 10, 0.03), m)
    hl = Image.new("RGBA", (w, h))
    ImageDraw.Draw(hl).line([(cut + 6, 7), (w - cut - 6, 7)], fill=(255, 220, 180, 50), width=2)
    c.alpha_composite(hl)
    rivet(c, cut + 2, mid, 2.2)
    rivet(c, w - cut - 3, mid, 2.2)
    return c


def draw_field(w=40, h=36):
    """Sunken slot for text input. Margin 10."""
    c = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    put(c, Image.new("RGBA", (w, h), hexc("#7A5A28")), mask_rr(w, h, [0, 0, w - 1, h - 1], 4))
    put(c, stone(w, h, hexc("#141210"), 6, 0.0), mask_rr(w, h, [1, 1, w - 2, h - 2], 3))
    bevel(c, [1, 1, w - 2, h - 2], hexc("#000000"), hexc("#4A4238"), 2, inset=True)
    return c


def draw_bar_frame(w=32, h=20):
    """Sunken slot with bronze rim for health / mana / xp bars. Margins 8 / 7."""
    c = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    put(c, Image.new("RGBA", (w, h), hexc("#0B0908")), mask_rr(w, h, [0, 0, w - 1, h - 1], 5))
    bronze_trim(c, [1, 1, w - 2, h - 2], 4, 2)
    put(c, Image.new("RGBA", (w, h), hexc("#080706")), mask_rr(w, h, [3, 3, w - 4, h - 4], 2))
    return c


def draw_check(checked, size=20):
    """The box of a CheckBox: dark with a bronze edge, and a tick when on."""
    img = Image.new("RGBA", (size, size))
    draw = ImageDraw.Draw(img)
    draw.rectangle([1, 1, size - 2, size - 2], fill=hexc("#0C0806"))
    draw.rectangle([2, 2, size - 3, size - 3], fill=hexc("#A8843E"))
    draw.rectangle([4, 4, size - 5, size - 5], fill=hexc("#1E1A16"))
    if checked:
        for x, y in ((6, 9), (8, 11), (10, 9), (12, 7)):
            draw.rectangle([x - 1, y - 1, x + 1, y + 2], fill=hexc("#8EE08A"))
    return img


def draw_knob(width=16, height=28):
    """The handle of a slider: bronze edge, golden face, one groove."""
    img = Image.new("RGBA", (width, height))
    draw = ImageDraw.Draw(img)
    draw.rectangle([0, 0, width - 1, height - 1], fill=hexc("#0C0806"))
    draw.rectangle([2, 2, width - 3, height - 3], fill=hexc("#A8843E"))
    draw.rectangle([4, 4, width - 5, height - 5], fill=hexc("#E9C46A"))
    draw.rectangle([width // 2 - 1, 8, width // 2, height - 9], fill=hexc("#7A5A24"))
    return img


def save(img, name):
    img.save(os.path.join(OUT, name))


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, cols in BUTTONS.items():
        save(draw_button(*cols), f"button_{name}.png")
        save(draw_button(*cols, pressed=True), f"button_{name}_pressed.png")
    save(draw_frame(), "frame_ornate.png")
    save(draw_card(hexc("#3A3530")), "frame_card.png")
    save(draw_card(hexc("#3E302A")), "frame_card_alt.png")
    save(draw_plaque(), "plaque_red.png")
    save(draw_field(), "field.png")
    save(draw_bar_frame(), "bar_frame.png")
    save(draw_check(False), "check_off.png")
    save(draw_check(True), "check_on.png")
    save(draw_knob(), "slider_knob.png")
    print("UI art written to", os.path.normpath(OUT))


if __name__ == "__main__":
    main()
