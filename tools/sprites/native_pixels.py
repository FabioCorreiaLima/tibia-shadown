"""Finds the true pixels of pixel art that came enlarged and slightly crooked,
as image generators draw it: blocks of about N pixels that are not quite even.

The grid lines are chosen together (dynamic programming): each one falls where
the colour changes most, and none strays far from the usual step.

The result is a still for build_puppet_mobs.py: the same figures in equal cells,
each at the bottom left of its own. The picture itself stays out of the repository.

Usage: python3 tools/sprites/native_pixels.py <picture> <rows> <columns> <N> <still.png> [fine|pale|grey|white]
("fine" for a picture whose pixels are too small for the game: N of them make one.
"pale" is the same for a drawing with bright edges and nothing violet in it: the
magenta mixed into its glow is taken out. "grey" is the same as fine for a picture
on light grey paper, the one for violet and red drawings. "white" is grey for a drawing with white parts.)
"""
import sys

import numpy as np
from PIL import Image

from build_behemoth_sheet import parts

OUTLINE = (12, 10, 16)
COLOURS = 96
GREY = 215  # the paper of the pictures on grey
SPOT = 40  # the smallest piece of paper between two parts of a white drawing, in pixels
EVENNESS = 0.35  # how much a line pays for each pixel off the usual step


def is_paper(rgb):
    """The flat magenta the pictures come on, and its blends with the outline."""
    r, g, b = (rgb[..., i].astype(int) for i in range(3))
    light = np.minimum(r, b)
    return (light > 110) & (g < light * 0.3) & (np.abs(r - b) < 45)


def is_grey_paper(rgb):
    """Light grey paper and the pixels where it blends with an outline."""
    a = rgb.astype(int)
    light, plain = a.max(axis=2), a.max(axis=2) - a.min(axis=2) < 14
    paper = plain & (light > 196)
    beside = paper.copy()
    for axis in (0, 1):
        for way in (1, -1):
            beside |= np.roll(paper, way, axis=axis)
    return paper | (beside & plain & (light > 70))


def is_grey_paper_only(rgb):
    """The same for a drawing with white in it: what is lighter than the paper is
    drawing, and so are the small spots of its colour inside a white part."""
    a = rgb.astype(int)
    flat = (a.max(axis=2) - a.min(axis=2) < 12) & (np.abs(a.mean(axis=2) - GREY) < 10)
    paper = np.zeros(flat.shape, bool)
    for part in parts(flat, SPOT):
        paper |= part
    pale = (a.max(axis=2) - a.min(axis=2) < 24) & (a.min(axis=2) > 190)
    for _ in range(2):  # the light ring the picture has where paper meets outline
        beside = np.zeros_like(paper)
        for axis in (0, 1):
            for way in (1, -1):
                beside |= np.roll(paper, way, axis=axis)
        paper |= beside & pale
    return paper


def _without_rim(pixels):
    """The outline without the magenta that leaked into it, all one near black."""
    r, g, b = (pixels[..., i].astype(int) for i in range(3))
    leaked = (np.minimum(r, b) > g * 2 + 12) & (np.abs(r - b) < 30) & (np.maximum(r, b) < 130)
    pixels[(leaked | (pixels[..., :3].max(axis=2) < 34)) & (pixels[..., 3] > 0), :3] = OUTLINE
    return pixels


def _lines(change, step):
    """Where the grid lines fall along one side."""
    low, high = max(2, round(step * 0.7)), round(step * 1.35)
    n = len(change)
    change = np.concatenate([change, np.zeros(high)])
    price = change[:n].mean() * EVENNESS
    best = np.full(n + high, -np.inf)
    best[:high] = change[:high]
    before = np.full(n + high, -1)
    for i in range(1, n + high):
        for gap in range(low, min(high, i) + 1):
            worth = best[i - gap] + change[i] - abs(gap - step) * price
            if worth > best[i]:
                best[i], before[i] = worth, i - gap
    at = n + int(np.argmax(best[n:]))
    found = [at]
    while before[at] >= 0:
        at = before[at]
        found.append(at)
    return found[::-1]


def native(rgb, step):
    """The drawing with one pixel per block and the paper see-through."""
    a = rgb.astype(float)
    grid = []
    for axis in (1, 0):
        edge = np.minimum(np.abs(np.diff(a, axis=axis)).sum(axis=2), 200).sum(axis=1 - axis)
        grid.append(_lines(np.concatenate([[0], edge]), step))
    xs, ys = grid
    out = np.zeros((len(ys) - 1, len(xs) - 1, 4), np.uint8)
    for r, (top, bottom) in enumerate(zip(ys, ys[1:])):
        for c, (left, right) in enumerate(zip(xs, xs[1:])):
            block = a[top + 1:bottom - 1, left + 1:right - 1].reshape(-1, 3)
            if len(block):
                out[r, c] = (*np.median(block, axis=0).round(), 255)
    out[is_paper(out[..., :3])] = 0
    return Image.fromarray(_without_rim(out))


def _without_glare(pixels, white=False):
    """The flames without the pale edge where they blend with the grey paper. In a
    `white` drawing only what is nearly the paper itself goes."""
    for _ in range(2):
        empty = np.pad(pixels[..., 3] == 0, 1, constant_values=True)
        edge = empty[:-2, 1:-1] | empty[2:, 1:-1] | empty[1:-1, :-2] | empty[1:-1, 2:]
        light = pixels[..., :3].astype(int)
        glare = (np.abs(light - GREY) < 24).all(axis=2) if white else light.min(axis=2) > 135
        pixels[edge & glare] = 0
    return pixels


def _shares(rgb, pale):
    """How much of each pixel is drawing, and the colour of that part."""
    a = rgb.astype(float)
    if not pale:
        return (~_near_paper(rgb)).astype(float), a
    paper = np.clip((np.minimum(a[..., 0], a[..., 2]) - a[..., 1]) / 255, 0, 1)
    share = np.where(paper > 0.75, 0, 1 - paper)
    return share, np.clip((a - paper[..., None] * (255, 0, 255)) / np.maximum(share, 0.25)[..., None], 0, 255)


def shrunk(rgb, step, pale=False):
    """For pictures drawn too fine for the game: each square of `step` pixels
    becomes one, the average of what in it isn't paper."""
    return Image.fromarray(_without_rim(_squared(*_shares(rgb, pale), round(step))))


def _squared(solid, a, step):
    """`solid` is how much of each pixel of `a` is drawing."""
    high, wide = (n // step * step for n in solid.shape)
    solid, a = solid[:high, :wide], a[:high, :wide].astype(float)

    def squares(values):
        return values.reshape(high // step, step, wide // step, step, -1).sum(axis=(1, 3))
    count = squares(solid)
    colour = squares(a * solid[..., None]) / np.maximum(count, 1)
    out = np.dstack([colour.round(), np.where(count[..., 0] * 2 >= step * step, 255, 0)]).astype(np.uint8)
    out[out[..., 3] == 0] = 0
    return out


def _near_paper(rgb):
    """The paper and the blurred pixels where the drawing meets it."""
    r, g, b = (rgb[..., i].astype(int) for i in range(3))
    return is_paper(rgb) | ((np.minimum(r, b) > g * 2 + 30) & (np.abs(r - b) < 45) & (np.minimum(r, b) > 70))


def figures(path, rows, columns, step, kind=""):
    """The rows x columns figures of a picture, as lists of native drawings. A
    figure that crosses into its neighbour's space is still told apart."""
    rgb = np.array(Image.open(path).convert("RGB"))
    height, width = rgb.shape[:2]
    rim = round(step * 2)
    paper = {"grey": is_grey_paper, "white": is_grey_paper_only}.get(kind, is_paper)(rgb)
    owner = np.full((height, width), -1)
    for part in parts(~paper, round(step * step)):
        ys, xs = np.nonzero(part)
        owner[part] = int(ys.mean() * rows / height) * columns + int(xs.mean() * columns / width)
    found = []
    for i in range(rows * columns):
        mine = owner == i
        ys, xs = np.nonzero(mine)
        area = slice(max(ys.min() - rim, 0), ys.max() + rim), slice(max(xs.min() - rim, 0), xs.max() + rim)
        if kind in ("grey", "white"):
            squares = _squared(mine[area].astype(float), rgb[area], round(step))
            drawing = Image.fromarray(_without_glare(squares, kind == "white"))
            found.append(drawing.crop(drawing.getbbox()))
            continue
        alone = np.where(mine[area][..., None], rgb[area], (255, 0, 255))
        drawing = shrunk(alone, step, kind == "pale") if kind else native(alone, step)
        found.append(drawing.crop(drawing.getbbox()))
    return [found[r * columns:(r + 1) * columns] for r in range(rows)]


def _few_colours(sheet):
    """One palette for all the figures, so no colour flickers between two frames."""
    solid = np.array(sheet)
    few = np.array(sheet.convert("RGB").quantize(COLOURS, method=Image.Quantize.MAXCOVERAGE, dither=Image.Dither.NONE).convert("RGB"))
    solid[..., :3] = np.where(solid[..., 3:] > 0, few, 0)
    return Image.fromarray(solid)


def main(picture, rows, columns, step, target, kind=""):
    drawings = figures(picture, int(rows), int(columns), float(step), kind)
    wide = max(d.width for row in drawings for d in row)
    high = max(d.height for row in drawings for d in row)
    sheet = Image.new("RGBA", (wide * int(columns), high * int(rows)))
    for r, row in enumerate(drawings):
        for c, drawing in enumerate(row):
            sheet.paste(drawing, (c * wide, (r + 1) * high - drawing.height))
    _few_colours(sheet).save(target, optimize=True)
    print(target, sheet.size)


if __name__ == "__main__":
    main(*sys.argv[1:])
