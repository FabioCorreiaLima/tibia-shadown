#!/usr/bin/env python3
"""Draws the gold coin used on buttons, the same one pixel_icon.gd draws.

Writes ui/art/gold/coin.png (32x32).  Original art.
Run from the repository root:  python3 tools/ui_art/generate_coin_icon.py
"""
from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[2] / "ui" / "art" / "gold"
SIDE = 32
SMOOTH = 8
# (radius, colour) on the 16 px grid of pixel_icon.gd, from the outside in.
RINGS = ((7.0, "#5A3208"), (6.0, "#F2B632"), (4.2, "#C98518"), (3.4, "#FFD766"))
MARK = (7.2, 5.6, 8.8, 10.4)


def main() -> None:
    scale = SIDE * SMOOTH / 16
    big = Image.new("RGBA", (SIDE * SMOOTH, SIDE * SMOOTH))
    draw = ImageDraw.Draw(big)
    for radius, colour in RINGS:
        draw.ellipse([(8 - radius) * scale, (8 - radius) * scale, (8 + radius) * scale, (8 + radius) * scale], fill=colour)
    draw.rectangle([value * scale for value in MARK], fill="#A8660F")
    OUT.mkdir(parents=True, exist_ok=True)
    big.convert("RGBa").resize((SIDE, SIDE), Image.BOX).convert("RGBA").save(OUT / "coin.png")
    print("wrote ui/art/gold/coin.png")


if __name__ == "__main__":
    main()
