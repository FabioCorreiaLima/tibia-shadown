#!/usr/bin/env python3
"""Cuts the item icons out of the sheets drawn for the game: magenta background,
4 columns (5 when there are more than 16 items), one item in each cell.

    python3 tools/items/import_icon_sheets.py <folder with the sheets>

icon_sheets.json says which items each sheet has, left to right and top to
bottom. Sheets missing from the folder are skipped, so one can be redone alone.
Needs pillow, numpy and scipy. The sheets themselves stay out of the repository.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

from build_items import icon_folder

HERE = Path(__file__).resolve().parent
ITEMS = HERE.parents[1] / "items"
SIZE = 64
MARGIN = 1
# Things smaller than this share of the cell (a knife) stay smaller than the rest.
FULL_SHARE = 0.72
# How solid a pixel must be to stop the background from going through it.
SOLID = 0.6

# The light around these came out pink, mixed with the background: the colour it was drawn with.
YELLOW, GOLD, MINT = (1.0, 0.93, 0.45), (1.0, 0.86, 0.55), (0.66, 0.95, 0.88)
GLOWS = {
    "martelo_do_trovao": YELLOW, "arco_do_trovao": YELLOW, "besta_do_trovao": YELLOW, "varinha_do_trovao": YELLOW,
    "capacete_do_trovao": YELLOW, "calcas_do_trovao": YELLOW, "botas_do_trovao": YELLOW, "glandula_eletrica": YELLOW,
    "lanca_encantada": GOLD, "colar_sagrado_forte": GOLD, "flecha_sagrada": GOLD, "virote_espectral": MINT,
}


def without_background(sheet):
    """The sheet with the magenta out, also from the glows drawn over it, as colours and alpha from 0 to 1."""
    colour = np.asarray(sheet.convert("RGB")).astype(float) / 255
    # How much of each pixel is not magenta: greys, whites and every colour without pink are all their own.
    own = 1 - np.clip(np.minimum(colour[..., 0], colour[..., 2]) - colour[..., 1], 0, 1)
    # Purple things have some pink too: only what the background reaches, or a hole of it, is see-through.
    regions, _ = ndimage.label(own < SOLID)
    # Bright pink is the background under a glow, also where rays close around it. No item is that colour.
    bright = np.minimum(colour[..., 0], colour[..., 2]) > 0.8
    reached = np.unique(regions[(own < 0.12) | (bright & (own < 0.45))])
    see_through = np.isin(regions, reached[reached > 0])
    # The faint end of a glow, next to it.
    see_through |= bright & (own < 0.92) & ndimage.binary_dilation(see_through, iterations=6)
    # The edge pixels mix the outline with the background.
    see_through |= ndimage.binary_dilation(see_through)
    alpha = np.where(see_through, np.clip((own - 0.08) / 0.92, 0, 1), 1.0)[..., None]
    magenta = np.array([1.0, 0.0, 1.0])
    colour = np.where(alpha < 1, (colour - (1 - alpha) * magenta) / np.maximum(alpha, 1e-3), colour)
    return np.clip(colour, 0, 1), alpha[..., 0]


def cells(alpha, columns, rows):
    """Which cell each drawn pixel belongs to: whole shapes go together, by where most of them is."""
    height, width = alpha.shape
    shapes, count = ndimage.label(ndimage.binary_dilation(alpha > 0.15, iterations=3))
    owner = np.full(alpha.shape, -1)
    centres = ndimage.center_of_mass(alpha, shapes, range(1, count + 1))
    places = ndimage.find_objects(shapes)
    for number, ((y, x), place) in enumerate(zip(centres, places), 1):
        cell = int(y * rows / height) * columns + int(x * columns / width)
        owner[place][shapes[place] == number] = cell
    return owner


def with_glow(pixels, glow):
    """Gives the pink light near the edges its colour back, as bright as it was."""
    red, green, blue, alpha = (pixels[..., i] for i in range(4))
    outside = ndimage.binary_dilation(np.pad(alpha < 0.6, 1, constant_values=True), iterations=5)[1:-1, 1:-1]
    bright = pixels[..., :3].max(axis=2)
    pinkish = outside & (bright > 0.6) & (np.minimum(red, blue) > 0.38) & (red - green > 0.04)
    pixels[pinkish, :3] = np.asarray(glow) * bright[pinkish, None]
    return pixels


def icon(colour, alpha, mine, cell_size, glow=None):
    alpha = np.where(mine, alpha, 0)
    ys, xs = np.nonzero(alpha > 0.15)
    top, bottom, left, right = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    side = max(bottom - top, right - left, round(cell_size * FULL_SHARE))
    cy, cx = (top + bottom) / 2, (left + right) / 2
    box = [round(v) for v in (cx - side / 2, cy - side / 2, cx + side / 2, cy + side / 2)]
    pixels = np.dstack([colour, alpha]).astype("float32")
    # Colours weighted by their alpha, so the background never bleeds into the edges.
    bands = [Image.fromarray(pixels[..., i] * (alpha if i < 3 else 1)).crop(box) for i in range(4)]
    inner = SIZE - 2 * MARGIN
    small = np.dstack([np.asarray(b.resize((inner, inner), Image.Resampling.BOX)) for b in bands])
    small[..., :3] /= np.maximum(small[..., 3:], 1e-3)
    small[small[..., 3] < 0.06] = 0
    if glow:
        small = with_glow(small, glow)
    out = Image.new("RGBA", (SIZE, SIZE))
    out.paste(Image.fromarray((np.clip(small, 0, 1) * 255).round().astype("uint8"), "RGBA"), (MARGIN, MARGIN))
    return out


def main(folder):
    items = json.loads((ITEMS / "data" / "items.json").read_text(encoding="utf-8"))["items"]
    done = 0
    for name, ids in json.loads((HERE / "icon_sheets.json").read_text(encoding="utf-8")).items():
        path = next(iter(sorted(Path(folder).glob(f"{name}.*"))), None)
        if path is None:
            continue
        columns = 4 if len(ids) <= 16 else 5
        colour, alpha = without_background(Image.open(path))
        owner = cells(alpha, columns, 4)
        drawn = {int(c) for c in np.unique(owner[alpha > 0.5]) if c >= 0}
        if drawn != set(range(len(ids))):
            raise SystemExit(f"{path.name}: {len(ids)} items expected, drawn in the cells {sorted(drawn)}")
        for cell, item_id in enumerate(ids):
            item = items[item_id]
            target = ITEMS / icon_folder(item["type"], item["slot"]) / f"{item_id}.png"
            icon(colour, alpha, owner == cell, alpha.shape[1] / columns, GLOWS.get(item_id)).save(target, optimize=True)
        done += len(ids)
    print(done, "icons")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    main(sys.argv[1])
