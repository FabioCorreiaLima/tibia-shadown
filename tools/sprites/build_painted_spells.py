#!/usr/bin/env python3
"""Cuts the spell effects Fabio drew with GPT into the strips the game plays:
abilities/spells/<class>/effects/<name>.png, one row of eight square frames.

Each picture has the eight frames in two rows of four on magenta, with thin
lines between them. The raw pictures stay out of git.

Usage: python3 tools/sprites/build_painted_spells.py <folder with <class>_<name>.jpg>
"""
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "abilities", "spells"))
CELL = 288
COLUMNS = 4
## Bolts and what they do where they land; areas are drawn as big as the spell.
BOLT, AREA = 64, 128
## Height of the middle of the frames of each row, when the cells are tall or square.
TALL, SQUARE = (216, 648), (288, 576)
## The disc in the arrow rain: its middle in the frame and its two radii.
DISC_MIDDLE, DISC_RADII = (144, 191), (104, 75)
MAGENTA = np.array([255.0, 0.0, 255.0])
LINE = 4

## name: (class, size, middles, how the magenta comes off)
##   glow:   also out of see-through light; not for purple drawings
##   gold:   glow, and what is left of it in the light turns golden
##   disc:   so does the see-through disc under the arrow rain
##   purple: only what is as bright as the magenta itself
SHEETS = {
    "flying_sword": ("knight", BOLT, TALL, "glow"),
    "cross_cut": ("knight", BOLT, TALL, "glow"),
    "spin_slash": ("knight", AREA, TALL, "glow"),
    "blade_storm": ("knight", AREA, (283, 584), "glow"),
    "ground_break": ("knight", AREA, TALL, "glow"),
    "war_cry": ("knight", AREA, TALL, "glow"),
    "heavy_arrow": ("paladin", BOLT, TALL, "glow"),
    "arrow_break": ("paladin", BOLT, SQUARE, "glow"),
    "arrow_rain": ("paladin", AREA, (200, 632), "disc"),
    "guiding_star": ("paladin", BOLT, SQUARE, "gold"),
    "holy_blast": ("paladin", AREA, TALL, "gold"),
    "thorn_ball": ("druid", BOLT, TALL, "glow"),
    "dark_skull": ("sorcerer", BOLT, SQUARE, "purple"),
    "soul_burst": ("sorcerer", BOLT, TALL, "purple"),
    "shadow_vortex": ("sorcerer", AREA, TALL, "purple"),
    "force_fist": ("sorcerer", BOLT, TALL, "glow"),
    "storm_burst": ("sorcerer", AREA, (288, 582), "purple"),
}


def without_magenta(pixels, how):
    """RGBA from 0 to 1, from RGB over magenta."""
    excess = np.clip(np.minimum(pixels[..., 0], pixels[..., 2]) - pixels[..., 1], 0.0, 255.0)
    if how == "disc":
        # The disc is as light as the magenta; arrows and earth are darker or not pink.
        pink = (excess > 130.0) | ((excess > 30.0) & (pixels[..., 0] > 140.0)) | ((excess > 15.0) & disc_edge())
        color = pixels.copy()
        color[..., 0] -= excess
        color[..., 2] -= excess
        return np.dstack([color, np.where(pink, 0.0, 1.0)])
    if how == "purple":
        alpha = np.clip((190.0 - excess) / 70.0, 0.0, 1.0)
    else:
        alpha = 1.0 - excess / 255.0
        alpha[alpha < 0.22] = 0.0
    share = np.maximum(alpha, 0.05)[..., None]
    color = np.clip((pixels - (1.0 - share) * MAGENTA) / share, 0.0, 255.0)
    if how == "gold":
        light = excess > 12.0
        red = color[..., 0]
        color[..., 1] = np.where(light, np.maximum(color[..., 1], red * 0.8), color[..., 1])
        color[..., 2] = np.where(light, np.minimum(color[..., 2], red * 0.5), color[..., 2])
    return np.dstack([color, alpha])


def disc_edge():
    y, x = np.mgrid[0:CELL, 0:CELL]
    away = np.hypot((x - DISC_MIDDLE[0]) / DISC_RADII[0], (y - DISC_MIDDLE[1]) / DISC_RADII[1])
    return np.abs(away - 1.0) < 0.06


def frame(picture, column, middle, size, how):
    half = CELL // 2
    canvas = np.tile(MAGENTA, (CELL, CELL, 1))
    top = middle - half
    first, last = max(top, 0), min(top + CELL, picture.shape[0])
    canvas[first - top:last - top] = picture[first:last, column * CELL:(column + 1) * CELL]
    # The lines between the frames.
    canvas[:, :LINE] = canvas[:, -LINE:] = MAGENTA
    for line in lines_across(picture):
        canvas[max(line - top - LINE, 0):max(line - top + LINE, 0)] = MAGENTA
    cut = without_magenta(canvas, how)
    # Averaged with its transparency, or the edges would come out dark.
    cut[..., :3] *= cut[..., 3:]
    small = np.dstack([np.asarray(Image.fromarray(cut[..., i].astype(np.float32)).resize((size, size), Image.BOX)) for i in range(4)])
    alpha = small[..., 3:]
    small[..., :3] /= np.maximum(alpha, 1e-3)
    # Few steps of transparency, like the other effects.
    small[..., 3:] = np.where(alpha > 0.7, 1.0, np.where(alpha < 0.15, 0.0, np.round(alpha * 4.0) / 4.0)) * 255.0
    small[small[..., 3] == 0] = 0
    return Image.fromarray(np.clip(small, 0, 255).astype(np.uint8), "RGBA")


def lines_across(picture):
    """Rows of the picture that are a line from side to side."""
    darker = picture[..., 0] < 215
    return [y for y in range(picture.shape[0]) if darker[y].mean() > 0.9]


def main():
    source = sys.argv[1]
    for name, (vocation, size, middles, how) in SHEETS.items():
        picture = np.asarray(Image.open(os.path.join(source, f"{vocation}_{name}.jpg")).convert("RGB")).astype(float)
        strip = Image.new("RGBA", (size * COLUMNS * len(middles), size))
        for row, middle in enumerate(middles):
            for column in range(COLUMNS):
                strip.paste(frame(picture, column, middle, size, how), ((row * COLUMNS + column) * size, 0))
        strip.save(os.path.join(ROOT, vocation, "effects", name + ".png"))
    print(f"{len(SHEETS)} spell sheets written")


if __name__ == "__main__":
    main()
