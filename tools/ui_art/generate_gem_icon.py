#!/usr/bin/env python3
"""Draws the game's gem currency icon as hard-edged pixel art.

Writes ui/art/gems/gem.png (32x32), gem_16.png and gem_64.png.  Original art:
a brilliant-cut blue gem with a dark outline, lit from the top left.
"""
from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[2] / "ui" / "art" / "gems"

OUTLINE = (24, 30, 58, 255)
DEEP = (36, 70, 140, 255)
DARK = (48, 104, 186, 255)
MID = (76, 152, 226, 255)
LIGHT = (140, 208, 246, 255)
SHINE = (226, 248, 255, 255)
CLEAR = (0, 0, 0, 0)


def draw(size: int) -> Image.Image:
    s = size / 32.0
    p = lambda pts: [(x * s, y * s) for x, y in pts]
    im = Image.new("RGBA", (size, size), CLEAR)
    d = ImageDraw.Draw(im)
    # silhouette (outline is the full shape; facets are drawn one pixel in)
    shape = [(9, 5), (22, 5), (29, 12), (15.5, 28), (2, 12)]
    d.polygon(p(shape), fill=OUTLINE)
    # crown facets
    d.polygon(p([(10, 6), (15, 6), (13, 11), (4, 11)]), fill=LIGHT)
    d.polygon(p([(15, 6), (21, 6), (19, 11), (13, 11)]), fill=MID)
    d.polygon(p([(21, 6), (27, 11), (19, 11)]), fill=DARK)
    d.polygon(p([(10, 6), (4, 11), (6, 9)]), fill=MID)
    # girdle line
    d.line(p([(4, 12), (28, 12)]), fill=DEEP, width=max(1, round(s)))
    # pavilion facets down to the point
    d.polygon(p([(4, 13), (13, 13), (15.5, 26)]), fill=MID)
    d.polygon(p([(13, 13), (19, 13), (15.5, 26)]), fill=LIGHT)
    d.polygon(p([(19, 13), (28, 13), (15.5, 26)]), fill=DARK)
    d.polygon(p([(23, 13), (28, 13), (17, 24)]), fill=DEEP)
    # shine: table glint and a small star
    d.rectangle(p([(10, 7), (12, 7)]), fill=SHINE)
    d.rectangle(p([(9, 8), (10, 8)]), fill=SHINE)
    d.rectangle(p([(14, 15), (14, 18)]), fill=SHINE)
    return im


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    big = draw(32)
    big.save(OUT / "gem.png")
    big.resize((64, 64), Image.NEAREST).save(OUT / "gem_64.png")
    draw(16).save(OUT / "gem_16.png")
    print("written", sorted(p.name for p in OUT.glob("*.png")))


if __name__ == "__main__":
    main()
