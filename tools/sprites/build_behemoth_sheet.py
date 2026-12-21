#!/usr/bin/env python3
"""Turns the three drawn sheets of the Abyssal Behemoth into one game sheet.

The drawings (idle, walk and attack, by Fabio) have a background and loosely
placed figures. This removes the background, brings the figures to one size,
stands them on the same ground line and writes
entities/bosses/sprites/abyssal_behemoth.png (square cells, see ROWS).
There is no drawing of its death: those frames are the front view burning out.

Usage: python3 tools/sprites/build_behemoth_sheet.py <idle.png> <walk.png> <attack.png>
"""
import os
import random
import sys

import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "entities", "bosses", "sprites", "abyssal_behemoth.png")
CELL = 160
GROUND = 148
DIRS = ("down", "left", "right", "up")
COLUMNS = 7
# animation -> frames, in the order of the rows (four directions each)
ROWS = {"idle": 4, "walk": 4, "attack": 7}
DEATH_FRAMES = 6
# The three sheets draw the figure at different sizes.
SCALE = {"idle": 0.62, "walk": 0.55, "attack": 0.665}


def flood(passable, seeds):
    """Every passable pixel connected to a seed."""
    h, w = passable.shape
    seen = np.zeros_like(passable)
    stack = [(y, x) for y, x in seeds if passable[y, x]]
    for y, x in stack:
        seen[y, x] = True
    while stack:
        y, x = stack.pop()
        for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 0 <= ny < h and 0 <= nx < w and passable[ny, nx] and not seen[ny, nx]:
                seen[ny, nx] = True
                stack.append((ny, nx))
    return seen


def border(mask):
    h, w = mask.shape
    return [(y, x) for x in range(w) for y in (0, h - 1)] + [(y, x) for y in range(h) for x in (0, w - 1)]


def parts(mask, smallest):
    """Connected pieces with at least `smallest` pixels, as masks."""
    left = mask.copy()
    found = []
    for y, x in zip(*np.nonzero(mask)):
        if left[y, x]:
            piece = flood(left, [(y, x)])
            left &= ~piece
            if piece.sum() >= smallest:
                found.append(piece)
    return found


def cut_idle(image):
    rgba = np.array(image.convert("RGBA"))
    rgba[..., 3] = np.where(rgba[..., 3] >= 170, 255, 0)
    return rgba


def cut_walk(image):
    """Dark, smooth background; the figures have a black outline."""
    rgba = np.array(image.convert("RGBA"))
    rgb = rgba[..., :3].astype(int)
    light = rgb.max(axis=2)
    step = np.zeros(light.shape, int)
    for axis in (0, 1):
        d = np.abs(np.diff(rgb, axis=axis)).max(axis=2)
        pad = [(0, 0), (0, 0)]
        pad[axis] = (0, 1)
        step = np.maximum(step, np.pad(d, pad))
        pad[axis] = (1, 0)
        step = np.maximum(step, np.pad(d, pad))
    smooth = (light > 26) & (light < 90) & (step < 12) & (rgb[..., 2] - rgb[..., 0] < 8)
    back = flood(smooth, border(smooth))
    # Closed gaps between legs and tail.
    for piece in parts(smooth & ~back, 40):
        back |= piece
    rgba[..., 3] = np.where(back, 0, 255)
    return rgba


def cut_attack(image):
    """White and light grey checkers; the sparks fade into them."""
    rgba = np.array(image.convert("RGBA"))
    rgb = rgba[..., :3].astype(int)
    low, high = rgb.min(axis=2), rgb.max(axis=2)
    paper = (low > 190) & (high - low < 22)
    back = flood(paper, border(paper))
    for piece in parts(paper & ~back, 12):
        back |= piece
    rgba[..., 3] = np.where(back, 0, 255)
    # Pink edges are red over white: keep the red, let the white go.
    pink = ~back & (low > 110) & (rgb[..., 0] - rgb[..., 1] > 25) & (rgb[..., 2] >= rgb[..., 1] - 5)
    # Only the ones that reach the background; the horns have pink shading too.
    touching = np.zeros_like(back)
    touching[1:] |= back[:-1]
    touching[:-1] |= back[1:]
    touching[:, 1:] |= back[:, :-1]
    touching[:, :-1] |= back[:, 1:]
    pink = flood(pink, list(zip(*np.nonzero(pink & touching))))
    rgba[pink] = np.stack([np.full(pink.sum(), 225), np.full(pink.sum(), 40), np.full(pink.sum(), 70),
                           np.where(low[pink] < 185, 255, 0)], axis=1)
    return rgba


def figure(rgba, box, scale):
    """The biggest piece in the box and the sparks around it, on a game cell."""
    x0, y0, x1, y1 = box
    crop = rgba[y0:y1, x0:x1].copy()
    pieces = parts(crop[..., 3] > 0, 6)
    body = max(pieces, key=lambda p: p.sum())
    edge = np.zeros_like(body)
    edge[:, :2] = edge[:, -2:] = True
    keep = body.copy()
    for piece in pieces:
        # A piece touching the side belongs to the neighbour.
        if piece is not body and not (piece & edge).any() and piece.sum() < 900:
            keep |= piece
    crop[~keep] = 0
    ys, xs = np.nonzero(body)
    middle, feet = xs.mean() * scale, (ys.max() + 1) * scale
    small = Image.fromarray(crop).convert("RGBa").resize(
        (round(crop.shape[1] * scale), round(crop.shape[0] * scale)), Image.LANCZOS).convert("RGBA")
    pixels = np.array(small)
    pixels[..., 3] = np.where(pixels[..., 3] >= 120, 255, 0)
    cell = Image.new("RGBA", (CELL, CELL))
    cell.alpha_composite(paste_safe(Image.fromarray(pixels), round(CELL / 2 - middle), round(GROUND - feet)))
    return cell


def paste_safe(picture, x, y):
    full = Image.new("RGBA", (CELL, CELL))
    full.paste(picture, (x, y))
    return full


def boxes_by_figure(rgba, band, x_range, count):
    """The figures in a band overlap in x, so each comes from its own piece."""
    y0, y1 = band
    area = rgba[y0:y1, x_range[0]:x_range[1], 3] > 0
    pieces = sorted(parts(area, 3000), key=lambda p: np.nonzero(p)[1].mean())
    assert len(pieces) == count, (band, x_range, len(pieces))
    return pieces


def row_of(rgba, band, x_range, scale, count=4):
    cells = []
    for piece in boxes_by_figure(rgba, band, x_range, count):
        alone = np.zeros(rgba.shape, np.uint8)
        view = alone[band[0]:band[1], x_range[0]:x_range[1]]
        source = rgba[band[0]:band[1], x_range[0]:x_range[1]]
        view[piece] = source[piece]
        ys, xs = np.nonzero(piece)
        cells.append(figure(alone, (x_range[0] + xs.min() - 3, band[0] + ys.min(), x_range[0] + xs.max() + 4, band[0] + ys.max() + 1), scale))
    return cells


def death_row(cell):
    """The front view turns to embers from the top down and sinks."""
    random.seed(7)
    noise = np.array([[random.random() for _ in range(CELL // 2)] for _ in range(CELL // 2)]).repeat(2, 0).repeat(2, 1)
    base = np.array(cell)
    ys = np.nonzero(base[..., 3])[0]
    height = (np.arange(CELL)[:, None] - ys.min()) / max(1, ys.max() - ys.min())
    cells = []
    for i in range(DEATH_FRAMES):
        done = i / (DEATH_FRAMES - 1)
        frame = base.copy().astype(float)
        burn = noise * 0.6 + height * 0.6
        limit = done * 1.25
        glow = (burn < limit + 0.16) & (i > 0)
        frame[glow, :3] = frame[glow, :3] * 0.35 + np.array([255, 70, 40]) * 0.65
        frame[..., :3] *= 1.0 - done * 0.35
        frame[burn < limit] = 0
        if i == 0:
            frame[..., :3] = frame[..., :3] * 0.5 + 127
        cells.append(Image.fromarray(frame.clip(0, 255).astype(np.uint8)))
    return cells


def main(idle_path, walk_path, attack_path):
    idle, walk, attack = cut_idle(Image.open(idle_path)), cut_walk(Image.open(walk_path)), cut_attack(Image.open(attack_path))
    left = (0, 768)
    rows = {}
    for name, sheet, bands, x_range in (
        ("idle", idle, {"up": (45, 230), "right": (283, 450), "down": (533, 725), "left": (788, 960)}, left),
        ("walk", walk, {"up": (35, 238), "right": (285, 475), "down": (530, 732), "left": (770, 965)}, (128, 792)),
    ):
        for side, band in bands.items():
            if name == "walk" and side == "right":
                rows[name, side] = row_of(sheet, band, (121, 792), SCALE[name])
            else:
                rows[name, side] = row_of(sheet, band, x_range, SCALE[name])
    stops = (0, 197, 400, 599, 805, 1018, 1250, 1536)
    for side, (y0, y1) in {"up": (0, 176), "right": (178, 338), "down": (340, 505), "left": (628, 788)}.items():
        rows["attack", side] = [figure(attack, (stops[i], y0, stops[i + 1], y1), SCALE["attack"]) for i in range(7)]
    lines = [rows[name, side] for name in ROWS for side in DIRS] + [death_row(rows["idle", "down"][0])]
    sheet = Image.new("RGBA", (COLUMNS * CELL, len(lines) * CELL))
    for y, line in enumerate(lines):
        for x, cell in enumerate(line):
            sheet.paste(cell, (x * CELL, y * CELL))
    sheet.save(OUT, optimize=True)
    print("wrote", os.path.normpath(OUT), sheet.size)


if __name__ == "__main__":
    main(*sys.argv[1:4])
