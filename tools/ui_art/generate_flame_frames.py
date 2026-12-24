#!/usr/bin/env python3
"""Makes the fire of an item move: reads its still icon and writes, next to it,
<id>_frames.png with FRAMES pictures side by side, which ItemDatabase.icon() plays.

Run it again after changing one of these icons (needs pillow, numpy and scipy):
    python3 tools/ui_art/generate_flame_frames.py
"""
import math
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ITEMS = Path(__file__).resolve().parents[2] / "items"
FRAMES = 6
# The most a tip of the fire moves, in pixels, and how far from the item it gets there.
SWAY, RISE, FULL_AT = 2.2, 1.6, 9.0
# Icon -> whether its fire is blue.
FIRES = {
    "consumables/torch": False,
    "consumables/tocha_acesa": True,
    "weapons/machado_de_fogo": False,
    "weapons/virote_infernal": False,
    "weapons/varinha_do_fogo_infernal": False,
    "equipment/colar_de_chamas": False,
    "equipment/colar_de_chamas_forte": False,
}


def fire_in(pixels, blue):
    red, green, cyan = (pixels[..., i].astype(int) for i in range(3))
    seen = pixels[..., 3] > 0
    burning = (cyan > 150) & (cyan - red > 50) if blue else (red > 190) & (red - cyan > 70)
    # The sparks and the soft edge belong to the fire they touch.
    fire = ndimage.binary_closing(burning & seen)
    return (fire | (ndimage.binary_dilation(fire) & (pixels[..., 3] < 200))) & seen


def frames_of(pixels, blue):
    fire = fire_in(pixels, blue)
    size = pixels.shape[0]
    still = np.where(fire[..., None], 0, pixels)
    # Fire next to the item holds on to it, so no gap opens between the two.
    solid = still[..., 3] > 200
    freedom = np.clip((ndimage.distance_transform_edt(~solid) - 1) / FULL_AT, 0, 1)
    ys, xs = np.mgrid[0:size, 0:size]
    strip = Image.new("RGBA", (size * FRAMES, size))
    for frame in range(FRAMES):
        turn = 2 * math.pi * frame / FRAMES
        sway = SWAY * freedom * np.sin(turn + ys / 5.0)
        rise = RISE * freedom * np.sin(turn + xs / 4.0)
        from_y = np.clip(np.rint(ys + rise), 0, size - 1).astype(int)
        from_x = np.clip(np.rint(xs + sway), 0, size - 1).astype(int)
        moved = np.where(fire[from_y, from_x][..., None], pixels[from_y, from_x], 0).astype("uint8")
        picture = Image.alpha_composite(Image.fromarray(moved, "RGBA"), Image.fromarray(still.astype("uint8"), "RGBA"))
        strip.paste(picture, (frame * size, 0))
    return strip


def main():
    for name, blue in FIRES.items():
        pixels = np.asarray(Image.open(ITEMS / f"{name}.png").convert("RGBA"))
        frames_of(pixels, blue).save(ITEMS / f"{name}_frames.png", optimize=True)


if __name__ == "__main__":
    main()
