#!/usr/bin/env python3
"""Draws the icons of the game on a phone: the Ossuary King over a violet glow.

icons/ has the ones of the Android app (export_presets.cfg) and web/ the ones of
the page saved to the home screen (web/manifest.json).

Usage: python3 tools/app/build_icons.py
"""
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).parent
STILL = HERE.parent / "sprites/stills/shadow_king.png"
BUST = (19, 4, 99, 84)  # head and shoulders in the first drawing
EDGE, GLOW = (18, 10, 34), (150, 92, 214)


def glow(size):
    y, x = (np.mgrid[0:size, 0:size] + 0.5) / size - 0.5
    near = np.clip(1 - np.hypot(x, y + 0.08) / 0.6, 0, 1)[..., None]
    return Image.fromarray((np.array(EDGE) + (np.array(GLOW) - EDGE) * near).round().astype(np.uint8)).convert("RGBA")


def bust(size, share):
    """The figure alone, `share` of the icon wide, standing on its lower edge."""
    side = round(size * share)
    figure = Image.open(STILL).convert("RGBA").crop(BUST).resize((side, side), Image.Resampling.NEAREST)
    layer = Image.new("RGBA", (size, size))
    layer.paste(figure, ((size - side) // 2, size - side))
    return layer


def icon(size):
    return Image.alpha_composite(glow(size), bust(size, 1.0)).convert("RGB")


def main():
    icon(192).save(HERE / "icons/main_192.png", optimize=True)
    # Android cuts these two to the phone's own shape: only the middle is always seen.
    bust(432, 0.8).save(HERE / "icons/adaptive_front_432.png", optimize=True)
    glow(432).convert("RGB").save(HERE / "icons/adaptive_back_432.png", optimize=True)
    for size in (180, 192, 512):
        icon(size).save(HERE / f"web/app-{size}.png", optimize=True)


if __name__ == "__main__":
    main()
