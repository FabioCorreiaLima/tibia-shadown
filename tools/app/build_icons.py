#!/usr/bin/env python3
"""Draws the icons of the game: the V of the logo, with the sword and the moon,
over a violet glow.

icons/ has the ones of the Android app (export_presets.cfg), web/ the ones of
the page saved to the home screen (web/manifest.json), and icon.png and icon.ico
at the root are the ones of the desktop window.

Usage: python3 tools/app/build_icons.py
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).parent
ROOT = HERE.parent.parent
LOGO = ROOT / "ui/art/images/logo.png"
# Around the V in the logo, without the letters beside it.
SHAPE = [(623, 88), (636, 82), (671, 18), (720, 2), (820, 2), (863, 18), (890, 82), (907, 90),
         (878, 110), (782, 282), (769, 293), (756, 282), (662, 116)]
EDGE, GLOW = (18, 10, 34), (120, 70, 190)
WINDOW_SIZES = [16, 32, 48, 64, 128, 256]


def glow(size):
    y, x = (np.mgrid[0:size, 0:size] + 0.5) / size - 0.5
    near = np.clip(1 - np.hypot(x, y) / 0.62, 0, 1)[..., None]
    return Image.fromarray((np.array(EDGE) + (np.array(GLOW) - EDGE) * near).round().astype(np.uint8)).convert("RGBA")


def letter(size, share):
    """The V alone, in the middle, `share` of the icon high."""
    logo = Image.open(LOGO).convert("RGBA")
    mask = Image.new("L", logo.size)
    ImageDraw.Draw(mask).polygon(SHAPE, fill=255)
    cut = Image.composite(logo, Image.new("RGBA", logo.size), mask)
    cut = cut.crop(cut.getbbox())
    high = round(size * share)
    cut = cut.resize((round(cut.width * high / cut.height), high), Image.Resampling.LANCZOS)
    layer = Image.new("RGBA", (size, size))
    layer.paste(cut, ((size - cut.width) // 2, (size - high) // 2))
    return layer


def icon(size):
    return Image.alpha_composite(glow(size), letter(size, 0.9)).convert("RGB")


def main():
    icon(192).save(HERE / "icons/main_192.png", optimize=True)
    # Android cuts these two to the phone's own shape: only the middle is always seen.
    letter(432, 0.55).save(HERE / "icons/adaptive_front_432.png", optimize=True)
    glow(432).convert("RGB").save(HERE / "icons/adaptive_back_432.png", optimize=True)
    for size in (180, 192, 512):
        icon(size).save(HERE / f"web/app-{size}.png", optimize=True)
    icon(256).save(ROOT / "icon.png", optimize=True)
    icon(256).save(ROOT / "icon.ico", sizes=[(size, size) for size in WINDOW_SIZES])


if __name__ == "__main__":
    main()
