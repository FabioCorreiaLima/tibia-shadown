#!/usr/bin/env python3
"""Draws the 32x32 item icons and the item slot used by the inventory and
the market.  Original pixel art drawn with Pillow primitives:

    python3 tools/ui_art/generate_item_icons.py

Icons go to assets/items/<id>.png; the slot to assets/ui/fantasy/item_slot.png.
"""
import os

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
ITEMS = os.path.join(ROOT, "items", "consumables")  # base icons; build_items.py sorts the rest
UI = os.path.join(ROOT, "ui", "art", "fantasy")
OUTLINE = (18, 14, 10, 255)


def c(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


STEEL = [c("#F2F4F6"), c("#B9C0C8"), c("#7E8792"), c("#4C535C")]
IRON = [c("#B0AAA2"), c("#857F78"), c("#5C5752"), c("#3A3632")]
GOLD = [c("#FFF0A8"), c("#E9C46A"), c("#B8862E"), c("#7A5416")]
WOOD = [c("#D8A060"), c("#A86E36"), c("#7A4A22"), c("#4E2E14")]
LEATHER = [c("#D49A62"), c("#A8683C"), c("#7C4826"), c("#522C16")]
RED = [c("#FF8A7A"), c("#E0473C"), c("#A82A24"), c("#6A1612")]
BLUE = [c("#A8DCFF"), c("#4A9CE8"), c("#2A64B0"), c("#163C72")]
GREEN = [c("#B8F08A"), c("#6FBE44"), c("#3E8A2A"), c("#22521A")]
PURPLE = [c("#E0B8FF"), c("#A86AE8"), c("#6E3AB0"), c("#40206E")]


def new():
    return Image.new("RGBA", (32, 32), (0, 0, 0, 0))


def outline(img):
    a = np.asarray(img)[..., 3] > 0
    grown = a.copy()
    for dx, dy in [(1, 0), (-1, 0), (0, 1), (0, -1)]:
        grown |= np.roll(np.roll(a, dx, 1), dy, 0)
    edge = grown & ~a
    out = np.asarray(img).copy()
    out[edge] = OUTLINE
    res = Image.fromarray(out, "RGBA")
    # soft drop shadow
    sh = np.zeros_like(out)
    sh[..., 3] = (np.roll(np.roll(grown, 1, 0), 1, 1) & ~grown) * 90
    base = Image.fromarray(sh, "RGBA")
    base.alpha_composite(res)
    return base


def px(d, pts, col):
    for p in pts:
        d.point(p, fill=col)


def blade(d, x0, y0, x1, y1, pal, width=2):
    """Diagonal blade from (x0,y0) tip to (x1,y1)."""
    steps = max(abs(x1 - x0), abs(y1 - y0))
    for i in range(steps + 1):
        x = round(x0 + (x1 - x0) * i / steps)
        y = round(y0 + (y1 - y0) * i / steps)
        d.rectangle([x, y, x + width - 1, y + width - 1], fill=pal[1])
        d.point((x, y), fill=pal[0])
        d.point((x + width - 1, y + width - 1), fill=pal[2])


def sword(pal=STEEL, guard=GOLD, grip=LEATHER, big=False):
    im = new(); d = ImageDraw.Draw(im)
    blade(d, 26, 3, 11, 18, pal, 3 if big else 2)
    d.line([(7, 15), (15, 23)], fill=guard[1], width=2)
    d.point((7, 15), fill=guard[0]); d.point((15, 23), fill=guard[2])
    d.line([(10, 20), (6, 24)], fill=grip[1], width=2)
    d.rectangle([3, 25, 5, 27], fill=guard[1]); d.point((3, 25), fill=guard[0])
    return outline(im)


def axe():
    im = new(); d = ImageDraw.Draw(im)
    d.line([(8, 27), (22, 6)], fill=WOOD[1], width=2)
    d.line([(9, 27), (23, 6)], fill=WOOD[2], width=1)
    d.polygon([(17, 4), (27, 6), (28, 14), (22, 17), (19, 11)], fill=STEEL[1])
    d.line([(27, 6), (28, 14)], fill=STEEL[0])
    d.line([(19, 11), (22, 17)], fill=STEEL[2])
    d.rectangle([19, 8, 21, 11], fill=IRON[2])
    return outline(im)


def mace():
    im = new(); d = ImageDraw.Draw(im)
    d.line([(7, 27), (19, 12)], fill=WOOD[1], width=2)
    d.ellipse([16, 4, 27, 15], fill=IRON[1])
    d.ellipse([17, 5, 22, 10], fill=IRON[0])
    for p in [(21, 2), (29, 9), (21, 16), (14, 9), (26, 4), (26, 14)]:
        d.rectangle([p[0] - 1, p[1] - 1, p[0], p[1]], fill=STEEL[1])
    return outline(im)


def staff(gem):
    im = new(); d = ImageDraw.Draw(im)
    d.line([(6, 28), (21, 10)], fill=WOOD[1], width=2)
    d.line([(7, 28), (22, 10)], fill=WOOD[2])
    d.arc([17, 2, 29, 14], 180, 90, fill=GOLD[1], width=2)
    d.ellipse([20, 5, 26, 11], fill=gem[1])
    d.point((21, 6), fill=gem[0]); d.point((22, 6), fill=(255, 255, 255, 255))
    return outline(im)


def bow():
    im = new(); d = ImageDraw.Draw(im)
    d.arc([2, 2, 34, 34], 180, 270, fill=WOOD[1], width=3)
    d.arc([3, 3, 33, 33], 185, 265, fill=WOOD[0], width=1)
    d.line([(3, 18), (18, 3)], fill=c("#EDE4D0"))
    d.line([(8, 24), (26, 6)], fill=WOOD[2])
    d.polygon([(26, 4), (29, 3), (28, 7)], fill=STEEL[1])
    return outline(im)


def shield(face, rim, boss=None, emblem=None):
    im = new(); d = ImageDraw.Draw(im)
    d.polygon([(5, 4), (27, 4), (27, 16), (16, 29), (5, 16)], fill=rim[1])
    d.polygon([(7, 6), (25, 6), (25, 15), (16, 26), (7, 15)], fill=face[1])
    d.line([(7, 6), (25, 6)], fill=face[0])
    d.line([(7, 6), (7, 15)], fill=face[0])
    d.line([(25, 7), (25, 15)], fill=face[2])
    if emblem:
        d.line([(16, 8), (16, 23)], fill=emblem[1], width=2)
        d.line([(10, 13), (22, 13)], fill=emblem[1], width=2)
    if boss:
        d.ellipse([13, 11, 19, 17], fill=boss[1]); d.point((14, 12), fill=boss[0])
    return outline(im)


def helmet(pal, plume=None, visor=True):
    im = new(); d = ImageDraw.Draw(im)
    d.pieslice([6, 6, 26, 30], 180, 360, fill=pal[1])
    d.rectangle([6, 17, 26, 25], fill=pal[1])
    d.arc([8, 8, 24, 28], 200, 300, fill=pal[0], width=2)
    d.rectangle([6, 17, 26, 18], fill=pal[2])
    if visor:
        d.rectangle([10, 20, 22, 21], fill=OUTLINE)
        d.rectangle([15, 19, 17, 25], fill=pal[2])
    if plume:
        d.polygon([(14, 6), (18, 6), (22, 1), (12, 2)], fill=plume[1])
        d.point((14, 2), fill=plume[0])
    return outline(im)


def hood(pal):
    im = new(); d = ImageDraw.Draw(im)
    d.pieslice([5, 4, 27, 34], 180, 360, fill=pal[1])
    d.rectangle([5, 19, 27, 27], fill=pal[1])
    d.ellipse([10, 12, 22, 26], fill=pal[3])
    d.arc([7, 6, 25, 30], 200, 290, fill=pal[0], width=2)
    return outline(im)


def armor(pal, trim, sleeves=True):
    im = new(); d = ImageDraw.Draw(im)
    d.polygon([(9, 5), (13, 5), (16, 8), (19, 5), (23, 5), (28, 9), (27, 14), (24, 13), (24, 28), (8, 28), (8, 13), (5, 14), (4, 9)], fill=pal[1])
    d.line([(9, 6), (13, 6)], fill=pal[0]); d.line([(8, 14), (8, 27)], fill=pal[0])
    d.line([(24, 14), (24, 27)], fill=pal[2])
    d.line([(16, 9), (16, 27)], fill=pal[2])
    d.rectangle([8, 22, 24, 23], fill=trim[1])
    d.point((16, 22), fill=trim[0])
    if sleeves:
        d.line([(5, 10), (8, 13)], fill=trim[1]); d.line([(27, 10), (24, 13)], fill=trim[1])
    return outline(im)


def robe(pal, trim):
    im = new(); d = ImageDraw.Draw(im)
    d.polygon([(11, 4), (21, 4), (25, 10), (23, 12), (27, 29), (5, 29), (9, 12), (7, 10)], fill=pal[1])
    d.line([(16, 6), (16, 29)], fill=trim[1], width=2)
    d.line([(11, 5), (9, 11)], fill=pal[0])
    d.line([(5, 28), (27, 28)], fill=trim[1])
    return outline(im)


def legs(pal, trim):
    im = new(); d = ImageDraw.Draw(im)
    d.rectangle([8, 4, 24, 9], fill=trim[1])
    d.polygon([(8, 9), (16, 9), (15, 29), (9, 29)], fill=pal[1])
    d.polygon([(16, 9), (24, 9), (23, 29), (17, 29)], fill=pal[1])
    d.line([(9, 10), (10, 28)], fill=pal[0]); d.line([(22, 10), (22, 28)], fill=pal[2])
    d.rectangle([9, 17, 15, 18], fill=pal[2]); d.rectangle([17, 17, 23, 18], fill=pal[2])
    return outline(im)


def boots(pal, sole):
    im = new(); d = ImageDraw.Draw(im)
    for x in (4, 17):
        d.rectangle([x + 2, 6, x + 8, 22], fill=pal[1])
        d.polygon([(x + 2, 19), (x + 8, 19), (x + 12, 24), (x + 12, 27), (x + 2, 27)], fill=pal[1])
        d.line([(x + 3, 7), (x + 3, 24)], fill=pal[0])
        d.rectangle([x + 1, 6, x + 9, 8], fill=pal[2])
        d.rectangle([x + 2, 27, x + 12, 28], fill=sole[2])
    return outline(im)


def amulet(gem):
    im = new(); d = ImageDraw.Draw(im)
    d.arc([6, 2, 26, 24], 200, 340, fill=GOLD[1], width=1)
    d.line([(7, 10), (14, 19)], fill=GOLD[1]); d.line([(25, 10), (18, 19)], fill=GOLD[1])
    d.polygon([(16, 15), (22, 21), (16, 28), (10, 21)], fill=GOLD[1])
    d.polygon([(16, 17), (20, 21), (16, 26), (12, 21)], fill=gem[1])
    d.point((15, 19), fill=gem[0]); d.point((15, 20), fill=(255, 255, 255, 255))
    return outline(im)


def ring(gem):
    im = new(); d = ImageDraw.Draw(im)
    d.ellipse([7, 12, 25, 28], outline=GOLD[1], width=3)
    d.arc([8, 13, 24, 27], 200, 300, fill=GOLD[0])
    d.polygon([(16, 5), (21, 10), (16, 15), (11, 10)], fill=gem[1])
    d.point((14, 9), fill=gem[0]); d.point((15, 8), fill=(255, 255, 255, 255))
    return outline(im)


def potion(pal):
    im = new(); d = ImageDraw.Draw(im)
    d.rectangle([13, 3, 19, 6], fill=WOOD[1])
    d.rectangle([14, 7, 18, 11], fill=c("#DCEAF0"))
    d.ellipse([7, 10, 25, 28], fill=c("#DCEAF0"))
    d.chord([8, 11, 24, 27], 10, 170, fill=pal[1])
    d.rectangle([9, 18, 23, 19], fill=pal[1])
    d.chord([8, 11, 24, 27], 30, 150, fill=pal[2])
    d.rectangle([11, 13, 12, 16], fill=(255, 255, 255, 220))
    return outline(im)


def rope():
    im = new(); d = ImageDraw.Draw(im)
    for r, col in [(11, WOOD[1]), (8, WOOD[0]), (5, WOOD[1])]:
        d.ellipse([16 - r, 16 - r, 16 + r, 16 + r], outline=col, width=2)
    d.line([(24, 22), (29, 29)], fill=WOOD[1], width=2)
    return outline(im)


def torch():
    im = new(); d = ImageDraw.Draw(im)
    d.line([(10, 29), (18, 13)], fill=WOOD[1], width=3)
    d.rectangle([16, 11, 21, 14], fill=IRON[1])
    d.polygon([(16, 11), (19, 2), (22, 6), (24, 3), (23, 11)], fill=RED[1])
    d.polygon([(18, 11), (20, 5), (22, 11)], fill=GOLD[0])
    return outline(im)


def backpack():
    im = new(); d = ImageDraw.Draw(im)
    d.rounded_rectangle([6, 8, 26, 29], 4, fill=LEATHER[1])
    d.arc([10, 2, 22, 14], 180, 360, fill=LEATHER[2], width=2)
    d.rounded_rectangle([6, 8, 26, 16], 3, fill=LEATHER[2])
    d.rectangle([14, 13, 18, 18], fill=GOLD[1]); d.point((15, 14), fill=GOLD[0])
    d.rounded_rectangle([9, 20, 23, 27], 2, fill=LEATHER[0])
    d.line([(9, 20), (23, 20)], fill=LEATHER[2])
    return outline(im)


def scroll():
    im = new(); d = ImageDraw.Draw(im)
    d.rectangle([7, 8, 25, 24], fill=c("#EDDDB4"))
    d.ellipse([4, 5, 10, 11], fill=c("#C8B07C")); d.ellipse([22, 21, 28, 27], fill=c("#C8B07C"))
    for y in (12, 15, 18):
        d.line([(10, y), (22, y)], fill=c("#8A7448"))
    d.ellipse([18, 18, 23, 23], fill=RED[1])
    return outline(im)


ICONS = {
    "sword_short": lambda: sword(IRON, IRON, LEATHER),
    "sword_steel": lambda: sword(STEEL, GOLD, LEATHER),
    "sword_fire": lambda: sword(RED, GOLD, LEATHER, True),
    "axe": axe,
    "mace": mace,
    "staff_wood": lambda: staff(GREEN),
    "staff_arcane": lambda: staff(PURPLE),
    "bow": bow,
    "shield_wood": lambda: shield(WOOD, IRON, IRON),
    "shield_iron": lambda: shield(IRON, STEEL, STEEL),
    "shield_royal": lambda: shield(BLUE, GOLD, None, GOLD),
    "helmet_leather": lambda: helmet(LEATHER, None, False),
    "helmet_steel": lambda: helmet(STEEL, RED, True),
    "hood_mage": lambda: hood(PURPLE),
    "armor_leather": lambda: armor(LEATHER, WOOD),
    "armor_plate": lambda: armor(STEEL, GOLD),
    "robe_mage": lambda: robe(BLUE, GOLD),
    "legs_leather": lambda: legs(LEATHER, WOOD),
    "legs_plate": lambda: legs(STEEL, GOLD),
    "boots_leather": lambda: boots(LEATHER, WOOD),
    "boots_steel": lambda: boots(STEEL, IRON),
    "amulet_ruby": lambda: amulet(RED),
    "amulet_sapphire": lambda: amulet(BLUE),
    "ring_life": lambda: ring(GREEN),
    "ring_power": lambda: ring(PURPLE),
    "potion_health": lambda: potion(RED),
    "potion_mana": lambda: potion(BLUE),
    "potion_antidote": lambda: potion(GREEN),
    "rope": rope,
    "torch": torch,
    "backpack": backpack,
    "scroll_xp": scroll,
}


def slot(size=40):
    """Sunken stone square with a thin bronze rim. 9-slice margin 8."""
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([0, 0, size - 1, size - 1], 4, fill=c("#0B0908"))
    d.rounded_rectangle([1, 1, size - 2, size - 2], 3, fill=c("#8A6A32"))
    d.rounded_rectangle([2, 2, size - 3, size - 3], 2, fill=c("#0E0C0A"))
    rng = np.random.default_rng(7)
    arr = np.asarray(im).copy()
    noise = rng.normal(0, 5, (size, size))
    inner = np.zeros((size, size), bool); inner[4:size - 4, 4:size - 4] = True
    base = np.array([30, 27, 24], np.float32)
    arr[inner, :3] = np.clip(base + noise[inner, None], 0, 255).astype(np.uint8)
    im = Image.fromarray(arr, "RGBA"); d = ImageDraw.Draw(im)
    d.line([(3, 3), (size - 4, 3)], fill=c("#050403")); d.line([(3, 3), (3, size - 4)], fill=c("#050403"))
    d.line([(4, size - 4), (size - 4, size - 4)], fill=c("#3E3830")); d.line([(size - 4, 4), (size - 4, size - 4)], fill=c("#3E3830"))
    return im


def main():
    os.makedirs(ITEMS, exist_ok=True)
    for name, fn in ICONS.items():
        fn().save(os.path.join(ITEMS, f"{name}.png"))
    slot().save(os.path.join(UI, "item_slot.png"))
    print(len(ICONS), "icons written")


if __name__ == "__main__":
    main()


# ------------------------------------------------------------ more shapes
# Used by tools/items/build_items.py for the full equipment list.
ORANGE = [c("#FFD08A"), c("#F09A3C"), c("#B8621E"), c("#743A10")]
ICE = [c("#E8FAFF"), c("#9ADCF0"), c("#5AA8C8"), c("#2E6A88")]
BLACK = [c("#8A8494"), c("#4E4A58"), c("#2E2B36"), c("#18161E")]
BRONZE = [c("#F0C890"), c("#C8904E"), c("#94602C"), c("#5E3A16")]
SILVER = [c("#FFFFFF"), c("#D4D8DE"), c("#9CA4AE"), c("#646B74")]
TEAL = [c("#B0FFE8"), c("#40D0B0"), c("#1E8E78"), c("#0E5446")]
CLOTH_RED = [c("#F09A8A"), c("#B8463C"), c("#842A24"), c("#521612")]
DRAGON = [c("#9CE08A"), c("#4E9E3E"), c("#2E6A26"), c("#183E14")]

PALETTES = {
    "steel": STEEL, "iron": IRON, "gold": GOLD, "wood": WOOD, "leather": LEATHER,
    "red": RED, "blue": BLUE, "green": GREEN, "purple": PURPLE, "orange": ORANGE,
    "ice": ICE, "black": BLACK, "bronze": BRONZE, "silver": SILVER, "teal": TEAL,
    "cloth_red": CLOTH_RED, "dragon": DRAGON,
}


def crossbow(pal=WOOD, metal=IRON):
    im = new(); d = ImageDraw.Draw(im)
    d.line([(6, 26), (22, 10)], fill=pal[1], width=3)
    d.arc([10, -2, 34, 22], 100, 170, fill=metal[1], width=2)
    d.arc([10, -2, 34, 22], 100, 170, fill=metal[0], width=1)
    d.line([(13, 6), (26, 19)], fill=c("#EDE4D0"))
    d.rectangle([5, 25, 8, 28], fill=pal[2])
    d.polygon([(22, 8), (27, 5), (25, 10)], fill=metal[1])
    return outline(im)


def spear(pal=STEEL, shaft=WOOD):
    im = new(); d = ImageDraw.Draw(im)
    d.line([(4, 29), (22, 11)], fill=shaft[1], width=2)
    d.polygon([(20, 9), (28, 3), (24, 12)], fill=pal[1])
    d.line([(21, 10), (28, 3)], fill=pal[0])
    d.rectangle([19, 11, 21, 13], fill=GOLD[1])
    return outline(im)


def arrows(tip=STEEL, fletch=RED, bolt=False):
    im = new(); d = ImageDraw.Draw(im)
    for i, off in enumerate((-4, 0, 4)):
        x0, y0 = 6 + off, 27
        x1, y1 = 24 + off, 7
        d.line([(x0, y0), (x1, y1)], fill=WOOD[1] if not bolt else IRON[1], width=1 if not bolt else 2)
        d.polygon([(x1 - 1, y1 + 2), (x1 + 3, y1 - 3), (x1 + 2, y1 + 1)], fill=tip[1])
        d.polygon([(x0, y0 - 3), (x0 - 2, y0 - 1), (x0 + 1, y0 + 1)], fill=fletch[1])
    return outline(im)


def wand(gem=RED, shaft=BLACK):
    im = new(); d = ImageDraw.Draw(im)
    d.line([(7, 26), (21, 12)], fill=shaft[1], width=3)
    d.line([(8, 26), (21, 13)], fill=shaft[0])
    d.rectangle([5, 25, 8, 28], fill=GOLD[1])
    d.polygon([(20, 11), (24, 5), (28, 9), (23, 14)], fill=gem[1])
    d.point((23, 8), fill=gem[0]); d.point((24, 7), fill=(255, 255, 255, 255))
    for p in [(27, 3), (29, 12), (18, 6)]:
        d.point(p, fill=gem[0])
    return outline(im)


def rod(orb=GREEN, shaft=WOOD):
    im = new(); d = ImageDraw.Draw(im)
    d.line([(6, 28), (20, 13)], fill=shaft[1], width=2)
    d.line([(17, 13), (21, 9)], fill=shaft[2], width=1)
    d.line([(21, 17), (25, 13)], fill=shaft[2], width=1)
    d.ellipse([18, 4, 28, 14], fill=orb[1])
    d.ellipse([20, 6, 24, 10], fill=orb[0])
    d.point((21, 7), fill=(255, 255, 255, 255))
    return outline(im)


def spellbook(cover=BLUE, trim=GOLD):
    im = new(); d = ImageDraw.Draw(im)
    d.rectangle([7, 5, 25, 27], fill=cover[1])
    d.rectangle([7, 5, 9, 27], fill=cover[2])
    d.rectangle([24, 7, 26, 27], fill=c("#EDE4D0"))
    d.rectangle([12, 10, 21, 20], outline=trim[1])
    d.ellipse([14, 12, 19, 17], fill=trim[1])
    d.point((15, 13), fill=trim[0])
    return outline(im)


def round_shield(face, rim, boss):
    im = new(); d = ImageDraw.Draw(im)
    d.ellipse([4, 4, 28, 28], fill=rim[1])
    d.ellipse([7, 7, 25, 25], fill=face[1])
    d.arc([7, 7, 25, 25], 150, 260, fill=face[0], width=2)
    d.ellipse([13, 13, 19, 19], fill=boss[1]); d.point((14, 14), fill=boss[0])
    return outline(im)


def tower_shield(face, rim, emblem):
    im = new(); d = ImageDraw.Draw(im)
    d.rounded_rectangle([7, 2, 25, 29], 4, fill=rim[1])
    d.rounded_rectangle([9, 4, 23, 27], 3, fill=face[1])
    d.line([(9, 5), (9, 26)], fill=face[0])
    d.polygon([(16, 8), (20, 14), (16, 22), (12, 14)], fill=emblem[1])
    d.point((15, 11), fill=emblem[0])
    return outline(im)


def wizard_hat(pal, band=GOLD):
    im = new(); d = ImageDraw.Draw(im)
    d.polygon([(16, 2), (24, 22), (8, 22)], fill=pal[1])
    d.line([(16, 3), (9, 21)], fill=pal[0])
    d.ellipse([3, 20, 29, 27], fill=pal[2])
    d.rectangle([9, 19, 23, 21], fill=band[1])
    d.point((16, 12), fill=band[0]); d.point((14, 15), fill=band[0])
    return outline(im)


def crown(pal=GOLD, gem=RED):
    im = new(); d = ImageDraw.Draw(im)
    d.polygon([(5, 24), (5, 10), (10, 16), (16, 7), (22, 16), (27, 10), (27, 24)], fill=pal[1])
    d.rectangle([5, 20, 27, 24], fill=pal[2])
    d.line([(6, 12), (6, 23)], fill=pal[0])
    for x, g in [(10, gem), (16, BLUE), (22, gem)]:
        d.rectangle([x - 1, 21, x + 1, 23], fill=g[1])
    return outline(im)


def winged_helmet(pal, wing=SILVER):
    im = helmet(pal, None, True)
    d = ImageDraw.Draw(im)
    d.polygon([(4, 12), (0, 5), (6, 8)], fill=wing[1])
    d.polygon([(28, 12), (31, 5), (26, 8)], fill=wing[1])
    return im


def horned_helmet(pal, horn=c("#EDE4D0")):
    im = helmet(pal, None, True)
    d = ImageDraw.Draw(im)
    d.polygon([(6, 14), (2, 4), (9, 11)], fill=horn)
    d.polygon([(26, 14), (30, 4), (23, 11)], fill=horn)
    return im


def chain_armor(pal, trim):
    im = armor(pal, trim)
    d = ImageDraw.Draw(im)
    for y in range(10, 22, 2):
        for x in range(9 + (y % 4) // 2, 24, 2):
            if im.getpixel((x, y))[3] > 0 and im.getpixel((x, y))[:3] != OUTLINE[:3]:
                d.point((x, y), fill=pal[2])
    return im


def scale_armor(pal, trim):
    im = armor(pal, trim)
    d = ImageDraw.Draw(im)
    for y in range(10, 22, 3):
        for x in range(9, 24, 3):
            d.arc([x, y, x + 3, y + 3], 0, 180, fill=pal[0])
    return im


def winged_boots(pal, wing=SILVER):
    im = boots(pal, pal)
    d = ImageDraw.Draw(im)
    for x in (2, 15):
        d.polygon([(x + 1, 10), (x - 2, 5), (x + 4, 7)], fill=wing[1])
    return im


def necklace(pal=SILVER, gem=BLUE):
    im = new(); d = ImageDraw.Draw(im)
    d.arc([6, 3, 26, 26], 20, 160, fill=pal[1], width=2)
    d.arc([6, 3, 26, 26], 30, 90, fill=pal[0], width=1)
    d.ellipse([13, 22, 19, 28], fill=gem[1]); d.point((15, 23), fill=gem[0])
    return outline(im)


def star_amulet(pal=GOLD, gem=PURPLE):
    im = new(); d = ImageDraw.Draw(im)
    d.arc([6, 2, 26, 24], 200, 340, fill=pal[1], width=1)
    d.line([(7, 10), (14, 17)], fill=pal[1]); d.line([(25, 10), (18, 17)], fill=pal[1])
    pts = [(16, 13), (18, 19), (24, 19), (19, 23), (21, 29), (16, 25), (11, 29), (13, 23), (8, 19), (14, 19)]
    d.polygon(pts, fill=gem[1])
    d.point((16, 18), fill=gem[0])
    return outline(im)


def club(head=IRON, shaft=WOOD):
    im = new(); d = ImageDraw.Draw(im)
    d.line([(6, 28), (18, 15)], fill=shaft[1], width=3)
    d.polygon([(16, 12), (24, 3), (29, 8), (20, 17)], fill=head[1])
    d.line([(24, 3), (29, 8)], fill=head[0])
    d.line([(16, 12), (20, 17)], fill=head[2])
    return outline(im)


def hammer(head=STEEL, shaft=WOOD):
    im = new(); d = ImageDraw.Draw(im)
    d.line([(6, 28), (20, 12)], fill=shaft[1], width=2)
    d.polygon([(14, 6), (22, 0), (30, 8), (22, 14)], fill=head[1])
    d.line([(22, 0), (30, 8)], fill=head[0])
    d.line([(14, 6), (22, 14)], fill=head[2])
    return outline(im)


def big_axe(blade=STEEL, shaft=WOOD):
    im = new(); d = ImageDraw.Draw(im)
    d.line([(6, 28), (22, 5)], fill=shaft[1], width=2)
    d.polygon([(16, 2), (28, 2), (30, 14), (22, 18), (18, 10)], fill=blade[1])
    d.polygon([(14, 10), (8, 6), (8, 16), (14, 14)], fill=blade[1])
    d.line([(28, 3), (30, 14)], fill=blade[0])
    d.line([(18, 10), (22, 18)], fill=blade[2])
    return outline(im)


def tunic(pal, trim):
    return robe(pal, trim)
