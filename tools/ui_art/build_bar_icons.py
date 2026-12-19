#!/usr/bin/env python3
"""Draws the icons of the town's button bar (Mochila, Personagem, Talentos,
Chat) as 16x16 pixel art scaled to 32x32, in the colours of the game's
interface.  Drawn here from simple shapes, so they belong to the project.

  ui/art/icons/bar_<name>.png

Run from the repository root:  python3 tools/ui_art/build_bar_icons.py
"""
import os

from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "ui", "art", "icons")
INK = (36, 24, 20, 255)
GOLD = (233, 196, 106, 255)
GOLD_D = (168, 132, 62, 255)
LEATHER = (150, 96, 54, 255)
LEATHER_D = (104, 64, 36, 255)
SKIN = (236, 196, 156, 255)
RED = (184, 64, 56, 255)
GREEN = (111, 174, 68, 255)
GREEN_L = (170, 226, 120, 255)
PAPER = (242, 228, 196, 255)
BLUE = (74, 134, 200, 255)


def outline(img):
    src = img.copy()
    px = src.load()
    out = img.load()
    for y in range(img.height):
        for x in range(img.width):
            if px[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < img.width and 0 <= ny < img.height and px[nx, ny][3]:
                    out[x, y] = INK
                    break
    return img


def bag():
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle((5, 2, 10, 4), outline=LEATHER_D)
    d.rounded_rectangle((2, 5, 13, 14), 2, fill=LEATHER)
    d.rectangle((2, 5, 13, 8), fill=LEATHER_D)
    d.rectangle((7, 7, 8, 10), fill=GOLD)
    d.line((3, 13, 12, 13), fill=LEATHER_D)
    return img


def person():
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse((5, 1, 10, 6), fill=SKIN)
    d.rectangle((5, 1, 10, 2), fill=(120, 70, 40, 255))
    d.polygon([(2, 15), (3, 9), (6, 7), (9, 7), (12, 9), (13, 15)], fill=RED)
    d.line((7, 8, 8, 14), fill=GOLD)
    return img


def talent():
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon([(8, 1), (10, 6), (15, 6), (11, 9), (13, 14), (8, 11), (3, 14), (5, 9), (1, 6), (6, 6)], fill=GREEN)
    d.polygon([(8, 3), (9, 6), (7, 6)], fill=GREEN_L)
    d.point((8, 8), fill=GREEN_L)
    return img


def chat():
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((1, 2, 14, 11), 3, fill=PAPER)
    d.polygon([(4, 11), (7, 11), (3, 14)], fill=PAPER)
    for x in (4, 7, 10):
        d.rectangle((x, 6, x + 1, 7), fill=BLUE)
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, draw in (("bag", bag), ("person", person), ("talent", talent), ("chat", chat)):
        img = outline(draw())
        img.resize((32, 32), Image.NEAREST).save(os.path.join(OUT, f"bar_{name}.png"))
    print("bar icons written to", OUT)


if __name__ == "__main__":
    main()
