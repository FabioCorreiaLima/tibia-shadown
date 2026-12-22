#!/usr/bin/env python3
"""Builds the sheets of the bosses that are only drawn facing the viewer.

The pictures (made by Fabio on GPT) are much bigger than the game's art; here
each figure is brought to the size of a boss and stood on one ground line. One
row for each animation: idle, walk, attack and death. The pictures themselves
stay out of the repository; build_boss_frames.py says which boss uses which.

Usage: python3 tools/sprites/build_front_boss_sheets.py <pictures dir>
       (<name>.webp for each of GRIDS, and ice_king.png)
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
from build_behemoth_sheet import cut_attack, parts  # noqa: E402
from build_boss_frames import ROOT, row_frames  # noqa: E402

CELL = 192
GROUND = 168
HEIGHT = 112  # of the standing figure
KING_HEIGHT = 128  # with the staff above his head
# Pictures in a grid of 11 x 6: idle, walk, attack, cast, hit and death.
GRIDS = ("teal_king", "violet_lord", "ice_angel", "crimson_demon")
COLUMNS, LINES = 11, 6
GRID_ROWS = {"idle": (0, 6), "walk": (1, 6), "attack": (2, 7), "death": (5, 10)}
SPEED = {"idle": 7.0, "walk": 8.0, "attack": 12.0, "death": 9.0}
# The Ice King's walk is drawn too small to use: it glides in its idle pose.
KING = {"idle": ((34, 215), ((8, 155), (168, 308), (318, 462), (466, 606))),
        "attack": ((250, 428), ((8, 138), (150, 266), (268, 394), (396, 524))),
        "death": ((662, 852), ((1192, 1288), (1286, 1370), (1376, 1456), (1460, 1518)))}


def on_cell(figure, scale, middle, feet, soft=False):
    """The figure in game size with its point (middle, feet) on the ground."""
    small = figure.convert("RGBa").resize((round(figure.width * scale), round(figure.height * scale)), Image.LANCZOS).convert("RGBA")
    if not soft:
        a = np.array(small)
        a[..., 3] = np.where(a[..., 3] >= 120, 255, 0)
        small = Image.fromarray(a)
    cell = Image.new("RGBA", (CELL, CELL))
    cell.paste(small, (round(CELL / 2 - middle * scale), round(GROUND - feet * scale)))
    return cell


def grid_boss(path):
    sheet = Image.open(path).convert("RGBA")
    wide, high = sheet.width // COLUMNS, sheet.height // LINES

    def drawing(row, column):
        return sheet.crop((column * wide, row * high, (column + 1) * wide, (row + 1) * high))
    left, top, right, bottom = drawing(0, 0).getbbox()
    scale = HEIGHT / (bottom - top)
    return {anim: [on_cell(drawing(row, i), scale, wide / 2, bottom, anim == "death") for i in range(count)]
            for anim, (row, count) in GRID_ROWS.items()}


def king_boss(path):
    sheet = cut_attack(Image.open(path))
    rows = {}
    for anim, ((top, bottom), spans) in KING.items():
        figures = []
        for left, right in spans:
            piece = sheet[top:bottom, left:right].copy()
            bits = parts(piece[..., 3] > 0, 1)
            body = max(bits, key=np.sum)
            for bit in bits:
                # The label above, the neighbours at the sides and specks of paper.
                outside = bit[0].any() or bit[:, 0].any() or bit[:, -1].any()
                if bit is not body and (outside or (anim != "death" and bit.sum() < 30)):
                    piece[bit] = 0
            figures.append(Image.fromarray(piece))
        # Each row is drawn in its own size, so its first figure sets the scale.
        _, high, _, low = figures[0].getbbox()
        scale = KING_HEIGHT / (low - high)
        rows[anim] = [on_cell(f, scale, f.width / 2, low, anim == "death") for f in figures]
    return {"idle": rows["idle"], "walk": rows["idle"], "attack": rows["attack"], "death": rows["death"]}


def save(name, rows):
    sheet = Image.new("RGBA", (max(map(len, rows.values())) * CELL, len(rows) * CELL))
    for y, frames in enumerate(rows.values()):
        for x, frame in enumerate(frames):
            sheet.paste(frame, (x * CELL, y * CELL))
    target = f"entities/bosses/sprites/{name}.png"
    sheet = sheet.quantize(256, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE)  # a third of the size
    sheet.save(Path(ROOT) / target, optimize=True)
    row_frames(f"res://entities/bosses/animations/{name}.tres", f"res://{target}", CELL,
               [(anim, len(frames), anim != "death", SPEED[anim]) for anim, frames in rows.items()])
    print(target, sheet.size)


def main(pictures):
    for name in GRIDS:
        save(name, grid_boss(Path(pictures) / f"{name}.webp"))
    save("ice_king", king_boss(Path(pictures) / "ice_king.png"))


if __name__ == "__main__":
    main(sys.argv[1])
