#!/usr/bin/env python3
"""Draws the game's small UI icons into ui/art/icons/ (64x64 PNG).

Run from the project root:  python3 tools/ui_art/generate_icons.py
Everything is drawn here with shapes (the Facebook f uses DejaVu Sans Bold),
so the icons are the project's own.
The three sign-in marks (Google, Facebook, X) follow the colours the
providers ask for on sign-in buttons.
"""
import math
import os
from PIL import Image, ImageDraw, ImageFont

OUT = "ui/art/icons"
S = 256          # drawing size; saved at 64 for smooth edges
FINAL = 64
INK = (20, 10, 16, 255)
PARCH = (243, 226, 181, 255)
GOLD = (226, 178, 74, 255)


def canvas():
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def save(im, name):
    im.resize((FINAL, FINAL), Image.LANCZOS).save(os.path.join(OUT, name + ".png"))


def tile(d, fill, outline=None):
    d.rounded_rectangle((12, 12, S - 12, S - 12), radius=48, fill=fill,
                        outline=outline, width=8 if outline else 0)


def google():
    im, d = canvas()
    tile(d, (255, 255, 255, 255), (218, 220, 224, 255))
    c, ro, ri = S / 2, 84, 52
    box = (c - ro, c - ro, c + ro, c + ro)
    # PIL angles: 0 = 3 o'clock, growing clockwise.
    for a0, a1, col in [(-40, 0, (66, 133, 244)), (0, 45, (66, 133, 244)),
                        (45, 135, (52, 168, 83)), (135, 210, (251, 188, 5)),
                        (210, 320, (234, 67, 53))]:
        d.pieslice(box, a0, a1, fill=col + (255,))
    d.ellipse((c - ri, c - ri, c + ri, c + ri), fill=(255, 255, 255, 255))
    # opening at the top right
    d.pieslice((c - ro - 2, c - ro - 2, c + ro + 2, c + ro + 2), -40, -1, fill=(255, 255, 255, 255))
    # the bar of the G
    d.rectangle((c - 4, c - 15, c + ro, c + 15), fill=(66, 133, 244, 255))
    save(im, "google")


def facebook():
    im, d = canvas()
    tile(d, (24, 119, 242, 255))
    font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 230)
    # the lower-case f, its right edge near the tile's right side like the mark
    d.text((152, 244), "f", font=font, fill=(255, 255, 255, 255), anchor="ms")
    save(im, "facebook")


def x_mark():
    im, d = canvas()
    tile(d, (0, 0, 0, 255))
    w = (255, 255, 255, 255)
    d.polygon([(66, 62), (106, 62), (190, 194), (150, 194)], fill=w)          # wide stroke
    d.polygon([(66, 62), (94, 62), (178, 194), (150, 194)], fill=(0, 0, 0, 255))  # hollow middle
    d.polygon([(66, 62), (82, 62), (166, 194), (150, 194)], fill=w)
    d.line([(182, 62), (74, 194)], fill=w, width=16)
    save(im, "x")


def stroke_shape(draw_fn):
    """Draws a light shape with a dark outline, the look of the game's text."""
    im, d = canvas()
    draw_fn(d, INK, 30)
    draw_fn(d, PARCH, 16)
    return im


def eye_open():
    def shape(d, col, w):
        d.arc((28, 64, 228, 248), 205, 335, fill=col, width=w)
        d.arc((28, 8, 228, 192), 25, 155, fill=col, width=w)
        r = 34 + (w - 16) / 2
        d.ellipse((128 - r, 128 - r, 128 + r, 128 + r), fill=col)
    save(stroke_shape(shape), "eye_open")


def eye_closed():
    def shape(d, col, w):
        d.arc((28, 8, 228, 192), 25, 155, fill=col, width=w)
        for x0, x1 in [(70, 58), (128, 128), (186, 198)]:
            d.line([(x0, 182), (x1, 214)], fill=col, width=w)
    save(stroke_shape(shape), "eye_closed")


def mail():
    def shape(d, col, w):
        d.rectangle((36, 64, 220, 196), outline=col, width=w)
        d.line([(40, 70), (128, 140), (216, 70)], fill=col, width=w, joint="curve")
    save(stroke_shape(shape), "mail")


def lock():
    def shape(d, col, w):
        d.arc((80, 28, 176, 140), 180, 360, fill=col, width=w)
        d.line([(80, 84), (80, 112)], fill=col, width=w)
        d.line([(176, 84), (176, 112)], fill=col, width=w)
        d.rounded_rectangle((52, 110, 204, 226), radius=16, fill=col)
    im = stroke_shape(shape)
    d = ImageDraw.Draw(im)
    d.ellipse((114, 146, 142, 174), fill=INK)
    d.rectangle((122, 160, 134, 198), fill=INK)
    save(im, "lock")


def key():
    def shape(d, col, w):
        d.ellipse((30, 80, 126, 176), outline=col, width=w)
        d.line([(124, 128), (226, 128)], fill=col, width=w)
        d.line([(196, 128), (196, 168)], fill=col, width=w)
        d.line([(220, 128), (220, 160)], fill=col, width=w)
    save(stroke_shape(shape), "key")


def back():
    def shape(d, col, w):
        d.line([(214, 128), (52, 128)], fill=col, width=w)
        d.line([(110, 70), (50, 128), (110, 186)], fill=col, width=w, joint="curve")
    save(stroke_shape(shape), "back")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for fn in (google, facebook, x_mark, eye_open, eye_closed, mail, lock, key, back):
        fn()
    print("icons written to", OUT)
