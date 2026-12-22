#!/usr/bin/env python3
"""Builds the sheets of the monsters that came in Fabio's art packs.

  darkmage      one drawing, facing the viewer; the other sides are made here
  evilwizard    one drawing, side view (Evil Wizard 2, CC0); same
  skeletonmage  four sides, cut from two preview pictures
  vampire, vampirenoble, vampirelord, cultist, cursedcultist, cultleader
                four sides each (CraftPix)

Every sheet has square cells and, for each animation, four rows: down, left,
right, up. Next to it goes the SpriteFrames the game plays. The packs
themselves stay out of the repository.

Usage: python3 tools/sprites/build_mob_sheets.py <pictures dir> <unpacked zips dir>
"""
import glob
import os
import sys

import numpy as np
from PIL import Image, ImageOps

sys.path.insert(0, os.path.dirname(__file__))
from build_behemoth_sheet import parts  # noqa: E402
from build_boss_frames import ROOT, grid_frames  # noqa: E402

DIRS = ("down", "left", "right", "up")
SPEED = {"idle": 6.0, "walk": 9.0, "attack": 12.0, "hitflash": 14.0, "death": 9.0}
BOSSES = ("evilwizard", "vampirelord", "cultleader")


def hard_edges(img, limit=128):
    """Pixels are there or not: no half-transparent rim."""
    a = np.array(img.convert("RGBA"))
    a[..., 3] = np.where(a[..., 3] >= limit, 255, 0)
    a[a[..., 3] == 0] = 0
    return Image.fromarray(a)


def cell(img, box, size, middle, feet, ground):
    """The part of img in box, with (middle, feet) moved to the cell's ground spot."""
    out = Image.new("RGBA", (size, size))
    out.paste(img.crop(box), (size // 2 - round(middle - box[0]), ground - round(feet - box[1])))
    return out


# ------------------------------------------------ sides that were not drawn
def side_view(frame, columns):
    """Turned to the right: the same figure, with a narrower body. Only columns
    of the body go, so a thin staff beside it stays whole."""
    a = np.array(frame)
    middle = a.shape[1] // 2
    gone = [middle - columns + 2 * i for i in range(columns)]
    slim = np.delete(a, gone, axis=1)
    return Image.fromarray(np.pad(slim, ((0, 0), (columns // 2, columns - columns // 2), (0, 0))))


def back_view(frame, reach, top, cloth, is_front):
    """From behind: mirrored, with what only shows in front covered by cloth."""
    a = np.array(ImageOps.mirror(frame))
    h, w = a.shape[:2]
    rgb = a[..., :3].astype(int)
    ys, xs = np.mgrid[0:h, 0:w]
    front = (a[..., 3] > 0) & (abs(xs - w // 2) <= reach) & (ys >= top) & is_front(rgb)
    # The darker the detail was, the darker the cloth over it.
    light = rgb.max(axis=2) / 255.0
    for i in range(3):
        a[..., i] = np.where(front, np.clip(cloth[i] * (0.75 + 0.5 * light), 0, 255), a[..., i])
    return Image.fromarray(a)


def four_sides(frames, columns, **back):
    right = [side_view(f, columns) for f in frames]
    return {"down": frames, "right": right, "left": [ImageOps.mirror(f) for f in right],
            "up": [back_view(f, **back) for f in frames]}


def reddish(rgb):
    return (rgb[..., 0] > 45) & (rgb[..., 0] > rgb[..., 2] + 8)


# --------------------------------------------------------------- monsters
def darkmage(pictures, _zips):
    img = hard_edges(Image.open(os.path.join(pictures, "1.webp")), 80)
    cw, ch = img.width / 17, img.height / 7

    def row(r, columns):
        return [cell(img, (round(c * cw), round(r * ch), round((c + 1) * cw), round((r + 1) * ch)), 96,
                     c * cw + 59, r * ch + 84, 76) for c in columns]
    # The second drawing of the hit row is a white flash with no body.
    rows = {"idle": row(0, range(8)), "walk": row(1, range(8)), "attack": row(2, range(13)), "hitflash": row(5, (0, 2, 3, 4)), "death": row(6, range(9))}
    back = dict(reach=8, top=30, cloth=(26, 24, 42), is_front=reddish)
    return 96, {k: four_sides(v, 4, **back) for k, v in rows.items()}


def evilwizard(_pictures, zips):
    folder = glob.glob(os.path.join(zips, "*EVil_Wizard_2", "*", "*"))[0]

    def strip(name):
        img = hard_edges(Image.open(os.path.join(folder, name + ".png")))
        return [cell(img, (i * 250, 0, i * 250 + 250, 250), 250, i * 250 + 120, 167, 200) for i in range(img.width // 250)]
    rows = {"idle": strip("Idle"), "walk": strip("Run"), "attack": strip("Attack1"), "hitflash": strip("Take hit"), "death": strip("Death")}
    back = dict(reach=30, top=140, cloth=(64, 56, 88), is_front=lambda c: (c[..., 0] > 120) & (c[..., 0] > c[..., 2] + 40))
    return 250, {k: four_sides(v, 6, **back) for k, v in rows.items()}


def skeletonmage(pictures, _zips):
    """The pictures show it at twice its size on a flat green, with noise from
    the compression: each 2x2 block becomes one pixel of a small palette."""
    def halve(name):
        a = np.array(Image.open(os.path.join(pictures, name)).convert("RGB")).astype(int)
        return a.reshape(600, 2, 900, 2, 3).mean(axis=(1, 3))

    def cut(rgb):
        # Paper and shadow lean to green; bone leans to red.
        cold = rgb[..., 1] >= rgb[..., 0] + 2
        paper = cold & (np.abs(rgb - (188, 200, 192)).max(axis=2) < 20)
        grey = cold & (np.abs(rgb - (136, 144, 144)).max(axis=2) < 13)
        rim = cold & (rgb.max(axis=2) - rgb.min(axis=2) < 16) & (rgb.min(axis=2) > 120)
        # The drawn shadow is a flat grey oval; lone grey pixels are bone.
        near = sum(np.roll(grey, (dy, dx), (0, 1)).astype(int) for dy in (-1, 0, 1) for dx in (-1, 0, 1))
        shadow = grey & (near >= 5)
        img = np.zeros(rgb.shape[:2] + (4,), np.uint8)
        img[..., :3] = rgb
        img[..., 3] = 255
        img[paper | rim] = 0
        img[shadow] = (0, 0, 0, 70)
        return Image.fromarray(img)

    a, b = cut(halve("2.webp")), cut(halve("3.webp"))

    def alone(frame):
        """Without the sparks of the drawings beside it."""
        px = np.array(frame)
        for piece in parts(px[..., 3] > 0, 1):
            xs = np.nonzero(piece)[1]
            if piece.sum() < 60 and (xs.min() <= 25 or xs.max() >= 71):
                px[piece] = 0
        return Image.fromarray(px)

    def block(img, x, y, step_x, step_y, count, half):
        found = {}
        for r, side in enumerate(("down", "up", "left", "right")):
            found[side] = [alone(cell(img, (round(x + i * step_x - half), round(y + r * step_y - 44), round(x + i * step_x + half), round(y + r * step_y + 12)),
                                96, x + i * step_x, y + r * step_y, 72)) for i in range(count)]
        return found
    rows = {"idle": block(a, 50.5, 109, 64, 56.2, 4, 30), "walk": block(a, 529, 109, 64, 56.2, 6, 30),
            "attack": block(a, 52, 385, 51.1, 57.6, 8, 25), "hitflash": block(b, 660, 109, 64, 56.2, 4, 30)}
    return 96, rows


def vampire(number):
    def build(_pictures, zips):
        folder = glob.glob(os.path.join(zips, "*vampire*", "PNG", f"Vampires{number}", "With_shadow"))[0]

        def sheet(name):
            img = Image.open(os.path.join(folder, f"Vampires{number}_{name}_with_shadow.png")).convert("RGBA")
            return {side: [img.crop((i * 64, r * 64, i * 64 + 64, r * 64 + 64)) for i in range(img.width // 64)]
                    for r, side in enumerate(("down", "up", "left", "right"))}
        rows = {"idle": sheet("Idle"), "walk": sheet("Walk"), "attack": sheet("Attack"), "hitflash": sheet("Hurt")}
        if number == 3:
            rows["death"] = sheet("Death")
        return 64, rows
    return build


def cultist(name, attack):
    def build(_pictures, zips):
        folder = glob.glob(os.path.join(zips, "*ruined-temple*", "PNG"))[0]

        def sheet(anim):
            img = Image.open(os.path.join(folder, f"{name}_{anim}.png")).convert("RGBA")
            found = {}
            for r, side in enumerate(("down", "left", "right", "up")):
                found[side] = []
                for i in range(img.width // 32):
                    one = Image.new("RGBA", (48, 48))
                    one.paste(img.crop((i * 32, r * 32, i * 32 + 32, r * 32 + 32)), (8, 8))
                    found[side].append(one)
            return found
        rows = {"idle": sheet("Idle"), "walk": sheet("Walk")}
        rows["attack"] = sheet(attack) if attack else {k: v[:8] for k, v in rows["idle"].items()}
        return 48, rows
    return build


MOBS = {
    "darkmage": darkmage, "evilwizard": evilwizard, "skeletonmage": skeletonmage,
    "vampire": vampire(1), "vampirenoble": vampire(2), "vampirelord": vampire(3),
    "cultist": cultist("Cultist1", "Pray"), "cursedcultist": cultist("Cultist4", "Pray"), "cultleader": cultist("Leader", None),
}


def main():
    pictures, zips = sys.argv[1:3]
    for name, build in MOBS.items():
        size, rows = build(pictures, zips)
        kind = "bosses" if name in BOSSES else "enemies"
        columns = max(len(f) for sides in rows.values() for f in sides.values())
        sheet = Image.new("RGBA", (columns * size, len(rows) * 4 * size))
        layout = {}
        for a, (anim, sides) in enumerate(rows.items()):
            for d, side in enumerate(DIRS):
                for i, frame in enumerate(sides[side]):
                    sheet.paste(frame, (i * size, (a * 4 + d) * size))
            layout[anim] = ({side: a * 4 + d for d, side in enumerate(DIRS)}, len(sides["down"]), anim in ("idle", "walk", "attack"), SPEED[anim])
        sheet = sheet.quantize(128, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE) if name == "skeletonmage" else sheet
        sheet.save(os.path.join(ROOT, "entities", kind, "sprites", name + ".png"), optimize=True)
        grid_frames(f"res://entities/{kind}/animations/{name}.tres", f"res://entities/{kind}/sprites/{name}.png", size, layout)
        print(f"{name:14s} {sheet.size} {', '.join(f'{k} {v[1]}' for k, v in layout.items())}")


if __name__ == "__main__":
    main()
