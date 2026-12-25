#!/usr/bin/env python3
"""Makes the item icons move. Reads each still icon and writes, next to it,
<id>_frames.png with its pictures side by side, and items/data/moving_icons.json
with the time each one stays. ItemDatabase.icon() plays them.

Run it again after changing an icon (needs pillow, numpy and scipy):
    python3 tools/items/animate_icons.py

moves.json says what moves in each item:
  sway   fire, smoke and souls wave, held by the item; the value is the colour
  flash  rays go on and off
  pulse  what glows gets brighter and darker; the value is the colour
  shine  a light runs over metal and gems, then rests
"""
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

from build_items import icon_folder

HERE = Path(__file__).resolve().parent
ITEMS = HERE.parents[1] / "items"
FRAMES = 6
SHINE_FRAMES = 7
# Seconds each picture stays and how much longer the first one does.
TIMES = {"sway": (0.12, 0.0), "flash": (0.1, 0.35), "pulse": (0.2, 0.0), "shine": (0.07, 2.6)}
# The most a tip of the fire moves, in pixels, and how far from the item it gets there.
SWAY, RISE, FULL_AT = 2.2, 1.6, 9.0
# Colour -> from and to in the colour wheel (0 to 1, red at both ends).
HUES = {"fire": (0.95, 0.17), "green": (0.2, 0.45), "cyan": (0.45, 0.62), "purple": (0.68, 0.86), "gold": (0.07, 0.17)}


def hue_and_strength(pixels):
    """Hue, saturation and brightness of every pixel, from 0 to 1."""
    hsv = np.asarray(Image.fromarray(pixels[..., :3]).convert("HSV")).astype(float) / 255
    return hsv[..., 0], hsv[..., 1], hsv[..., 2]


def of_colour(pixels, colour, least_saturation, least_brightness):
    hue, saturation, brightness = hue_and_strength(pixels)
    bright = (brightness >= least_brightness) & (pixels[..., 3] > 0)
    if colour == "white":
        return bright & (saturation < 0.25)
    low, high = HUES[colour]
    right = (hue >= low) & (hue <= high) if low < high else (hue >= low) | (hue <= high)
    return bright & right & (saturation >= least_saturation)


def outside(pixels, reach):
    """What is this close to the empty space around the item."""
    empty = np.pad(pixels[..., 3] < 60, 1, constant_values=True)
    return ndimage.distance_transform_edt(~empty)[1:-1, 1:-1] <= reach


def sway(pixels, colour):
    moving = of_colour(pixels, colour, 0.3, 0.55)
    if colour != "fire":
        # Bones and gems have the colour of the smoke too, but not its soft edges.
        moving &= outside(pixels, 5)
    moving = ndimage.binary_closing(moving)
    # The sparks and the soft edge belong to the fire they touch.
    soft = pixels[..., 3] < 200
    moving = (moving | (ndimage.binary_dilation(moving) & soft)) & (pixels[..., 3] > 0)
    size = pixels.shape[0]
    still = np.where(moving[..., None], 0, pixels).astype("uint8")
    # Fire next to the item holds on to it, so no gap opens between the two.
    freedom = np.clip((ndimage.distance_transform_edt(still[..., 3] <= 200) - 1) / FULL_AT, 0, 1)
    ys, xs = np.mgrid[0:size, 0:size]
    for frame in range(FRAMES):
        turn = 2 * math.pi * frame / FRAMES
        from_y = np.clip(np.rint(ys + RISE * freedom * np.sin(turn + xs / 4.0)), 0, size - 1).astype(int)
        from_x = np.clip(np.rint(xs + SWAY * freedom * np.sin(turn + ys / 5.0)), 0, size - 1).astype(int)
        moved = np.where(moving[from_y, from_x][..., None], pixels[from_y, from_x], 0).astype("uint8")
        yield Image.alpha_composite(Image.fromarray(moved, "RGBA"), Image.fromarray(still, "RGBA"))


def flash(pixels, colour):
    lit = of_colour(pixels, colour, 0.12, 0.7) | of_colour(pixels, "white", 0, 0.9)
    # Rays are thin: what stays after shaving three pixels off is a stone or a plate.
    rays = lit & ~ndimage.binary_dilation(ndimage.binary_opening(lit, np.ones((4, 4))))
    free = outside(pixels, 4)
    halo = ndimage.binary_dilation(rays, iterations=2) & (pixels[..., 3] < 200)
    # Each part of the item flashes at its own time.
    ys, xs = np.mgrid[0:pixels.shape[0], 0:pixels.shape[1]]
    part = (xs // 16 + 2 * (ys // 16)) % 3
    pattern = np.array([[1, 1, 1], [0.25, 1, 0.6], [1, 0.3, 1], [0.5, 1, 0.2], [1, 0.6, 1], [0.2, 0.25, 0.7]])
    for frame in range(FRAMES):
        power = pattern[frame][part]
        out = pixels.astype(float)
        fading = (rays & free) | halo
        out[..., 3] = np.where(fading, out[..., 3] * power, out[..., 3])
        # A ray over a plate goes dark instead of leaving a hole.
        over = rays & ~free
        out[..., :3] = np.where(over[..., None], out[..., :3] * (0.45 + 0.55 * power[..., None]), out[..., :3])
        yield Image.fromarray(out.astype("uint8"), "RGBA")


def pulse(pixels, colour):
    # Leather and wood are a dull orange: only the live one glows.
    least = (0.65, 0.65) if colour == "fire" else (0.35, 0.5)
    glowing = ndimage.gaussian_filter(of_colour(pixels, colour, *least).astype(float), 0.6)[..., None]
    for frame in range(FRAMES):
        wave = math.sin(2 * math.pi * frame / FRAMES)
        out = pixels.astype(float)
        light = out[..., :3] * (1 + 0.3 * wave) + 45 * max(0, wave)
        out[..., :3] = np.clip(out[..., :3] * (1 - glowing) + light * glowing, 0, 255)
        yield Image.fromarray(out.astype("uint8"), "RGBA")


def shine(pixels, _colour):
    size = pixels.shape[0]
    ys, xs = np.mgrid[0:size, 0:size]
    along = (xs + size - 1 - ys) / (2 * size - 2)
    yield Image.fromarray(pixels, "RGBA")
    for frame in range(1, SHINE_FRAMES):
        middle = 0.05 + 0.9 * (frame - 1) / (SHINE_FRAMES - 2)
        light = 0.65 * np.clip(1 - np.abs(along - middle) / 0.09, 0, 1)
        # Dark lines stay dark, so the drawing doesn't wash out.
        light = (light * np.clip(pixels[..., :3].max(axis=2) / 170, 0.15, 1))[..., None]
        out = pixels.astype(float)
        out[..., :3] += (255 - out[..., :3]) * light
        yield Image.fromarray(out.astype("uint8"), "RGBA")


MOVES = {"sway": sway, "flash": flash, "pulse": pulse, "shine": shine}


def main():
    items = json.loads((ITEMS / "data" / "items.json").read_text(encoding="utf-8"))["items"]
    times, paths = {}, set()
    for move, by_colour in json.loads((HERE / "moves.json").read_text(encoding="utf-8")).items():
        for colour, ids in by_colour.items():
            for item_id in ids:
                if item_id in times:
                    raise SystemExit(f"{item_id} moves in two ways")
                folder = ITEMS / icon_folder(items[item_id]["type"], items[item_id]["slot"])
                pixels = np.asarray(Image.open(folder / f"{item_id}.png").convert("RGBA"))
                pictures = list(MOVES[move](pixels, colour))
                strip = Image.new("RGBA", (pixels.shape[1] * len(pictures), pixels.shape[0]))
                for place, picture in enumerate(pictures):
                    strip.paste(picture, (place * pixels.shape[1], 0))
                path = folder / f"{item_id}_frames.png"
                # 255 colours are enough for one small icon, and the game downloads much less.
                strip.quantize(255, Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE).save(path, optimize=True)
                times[item_id] = TIMES[move]
                paths.add(path)
    for old in ITEMS.glob("*/*_frames.png"):
        if old not in paths:
            old.unlink()
            Path(f"{old}.import").unlink(missing_ok=True)
    lines = ",\n".join(f' "{k}": {{"frame": {a}, "rest": {b}}}' for k, (a, b) in sorted(times.items()))
    (ITEMS / "data" / "moving_icons.json").write_text("{\n" + lines + "\n}\n", encoding="utf-8")
    print(len(times), "moving icons")


if __name__ == "__main__":
    main()
