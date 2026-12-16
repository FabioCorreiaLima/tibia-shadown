#!/usr/bin/env python3
"""Draws the five church bosses as original pixel art and writes their animations.

Same layout as build_bosses.py: a sheet per boss with idle, walk, attack and
death rows, a SpriteFrames resource and a bestiary portrait.

Run from the repository root:  python3 tools/sprites/build_church_bosses.py
"""
import math
import os
import sys

from PIL import ImageDraw

sys.path.insert(0, os.path.dirname(__file__))
from build_bosses import (  # noqa: E402
    FRAMES, PORTRAITS, SPRITES, build, canvas, glow, ground_shadow, outline, shade,
)

GOLD, GOLD_L, GOLD_D = (230, 180, 46, 255), (252, 222, 110, 255), (164, 118, 26, 255)


def bell_gargoyle(anim, t):
    """A crouching stone gargoyle from the bell tower, wings and horns."""
    img = canvas()
    d = ImageDraw.Draw(img)
    bob = int(2 * math.sin(t * math.tau))
    flap = math.sin(t * math.tau) * (1.6 if anim == "walk" else 1.0)
    spread = 10 if anim == "attack" else 0
    ground_shadow(d, 48, 88, 26)
    st, st_d, st_l = (150, 152, 166, 255), (98, 100, 116, 255), (196, 198, 210, 255)
    # wings behind
    for side in (-1, 1):
        root = (48 + side * 10, 40 + bob)
        tipx = 48 + side * (40 + spread)
        tipy = 18 + bob - int(6 * flap) - spread
        pts = [root, (tipx, tipy), (48 + side * (36 + spread), 44 + bob), (48 + side * (30 + spread // 2), 56 + bob), (48 + side * 16, 56 + bob)]
        d.polygon(pts, fill=st_d)
        d.line((root[0], root[1], tipx, tipy), fill=st_l, width=2)
        for k in (0.45, 0.75):
            d.line((root[0], root[1], root[0] + (pts[2][0] - root[0]) * k + side * 4, pts[2][1] + 8), fill=st, width=1)
    # haunches and feet
    for side in (-1, 1):
        d.ellipse((48 + side * 14 - 10, 62 + bob, 48 + side * 14 + 10, 84), fill=st)
        d.rectangle((48 + side * 16 - 6, 82, 48 + side * 16 + 6, 88), fill=st_d)
        for c in range(3):
            d.line((48 + side * 16 - 5 + c * 5, 88, 48 + side * 16 - 6 + c * 5, 90), fill=st_l)
    # body
    shade(d, (30, 38 + bob, 66, 76 + bob), st, st_l, st_d)
    for y in (50, 56, 62):
        d.line((40, y + bob, 56, y + bob), fill=st_d)
    # arms with claws
    reach = int(8 * math.sin(t * math.pi)) if anim == "attack" else 0
    for side in (-1, 1):
        d.line((48 + side * 14, 46 + bob, 48 + side * (20 + reach), 66 + bob), fill=st, width=6)
        for c in range(3):
            d.line((48 + side * (20 + reach) - 3 + c * 3, 68 + bob, 48 + side * (20 + reach) - 4 + c * 3, 72 + bob), fill=st_l)
    # head
    shade(d, (34, 14 + bob, 62, 40 + bob), st, st_l, st_d)
    for side in (-1, 1):
        d.polygon([(48 + side * 10, 18 + bob), (48 + side * 20, 2 + bob), (48 + side * 14, 20 + bob)], fill=st_l)
    d.rectangle((40, 32 + bob, 56, 36 + bob), fill=(30, 26, 34, 255))
    for x in range(41, 56, 3):
        d.point((x, 32 + bob), fill=st_l)
    eye = (255, 150, 60, 255) if anim == "attack" else (255, 210, 90, 255)
    d.rectangle((40, 24 + bob, 44, 27 + bob), fill=eye)
    d.rectangle((52, 24 + bob, 56, 27 + bob), fill=eye)
    img = outline(img)
    glow(img, (42, 25 + bob), 6, eye[:3] + (140,))
    glow(img, (54, 25 + bob), 6, eye[:3] + (140,))
    if anim == "attack":
        glow(img, (48, 34 + bob), 12, (255, 160, 70, int(170 * math.sin(t * math.pi))))
    return img


def stained_glass_knight(anim, t):
    """A knight whose armour is church glass held by lead lines, with a big sword."""
    img = canvas()
    d = ImageDraw.Draw(img)
    bob = int(1.5 * math.sin(t * math.tau))
    step = int(4 * math.sin(t * math.tau)) if anim == "walk" else 0
    ground_shadow(d, 48, 89, 22)
    lead = (34, 34, 44, 255)
    blue, red, gold = (52, 100, 220, 255), (206, 52, 66, 255), (236, 196, 70, 255)
    # legs
    d.rectangle((38, 64 + step, 45, 88), fill=blue)
    d.rectangle((51, 64 - step, 58, 88), fill=blue)
    d.line((41, 64 + step, 41, 88), fill=lead)
    d.line((54, 64 - step, 54, 88), fill=lead)
    # torso of panes
    d.polygon([(32, 34 + bob), (64, 34 + bob), (60, 66 + bob), (36, 66 + bob)], fill=blue)
    panes = [((36, 36), red), ((48, 36), gold), ((40, 48), gold), ((52, 48), red), ((44, 58), red)]
    for (px, py), col in panes:
        d.rectangle((px, py + bob, px + 9, py + 9 + bob), fill=col)
        d.rectangle((px, py + bob, px + 9, py + 9 + bob), outline=lead)
    d.line((48, 34 + bob, 48, 66 + bob), fill=lead)
    # shield on the left arm
    d.polygon([(18, 40 + bob), (32, 40 + bob), (32, 58 + bob), (25, 66 + bob), (18, 58 + bob)], fill=red)
    d.line((25, 42 + bob, 25, 62 + bob), fill=gold, width=2)
    d.line((19, 50 + bob, 31, 50 + bob), fill=gold, width=2)
    # sword: raised then swung on attack
    if anim == "attack":
        a = -1.2 + 2.2 * t
    else:
        a = -0.25 + 0.05 * math.sin(t * math.tau)
    hx, hy = 66, 50 + bob
    tx, ty = hx + 34 * math.sin(a), hy - 34 * math.cos(a)
    d.line((hx, hy, tx, ty), fill=(210, 236, 255, 255), width=4)
    d.line((hx, hy, tx, ty), fill=(130, 200, 255, 255), width=1)
    d.line((hx - 5 * math.cos(a), hy - 5 * math.sin(a), hx + 5 * math.cos(a), hy + 5 * math.sin(a)), fill=gold, width=2)
    d.ellipse((62, 46 + bob, 70, 54 + bob), fill=blue)
    # helm with a cross visor
    d.rounded_rectangle((38, 14 + bob, 58, 34 + bob), 6, fill=gold)
    d.rectangle((40, 22 + bob, 56, 25 + bob), fill=lead)
    d.rectangle((47, 16 + bob, 49, 32 + bob), fill=lead)
    d.polygon([(44, 14 + bob), (48, 4 + bob), (52, 14 + bob)], fill=red)
    img = outline(img, lead)
    glow(img, (48, 24 + bob), 8, (140, 210, 255, 120))
    glow(img, (int(tx), int(ty)), 8 if anim != "attack" else 14, (180, 230, 255, 140))
    return img


def spectral_abbess(anim, t):
    """A floating ghost of an abbess with a lantern of cold light."""
    img = canvas()
    d = ImageDraw.Draw(img)
    fy = int(4 * math.sin(t * math.tau))
    sway = int(3 * math.sin(t * math.tau)) if anim == "walk" else 0
    ground_shadow(d, 48, 90, 16)
    robe, robe_d, robe_l = (196, 212, 236, 200), (130, 150, 190, 200), (236, 244, 255, 220)
    veil = (60, 66, 98, 220)
    hem = [(26 + sway, 82 + fy), (32, 76 + fy), (38, 84 + fy), (44, 78 + fy), (50, 85 + fy), (56, 78 + fy), (62, 84 + fy), (70 + sway, 76 + fy)]
    d.polygon([(36, 30 + fy), (60, 30 + fy)] + hem[::-1], fill=robe)
    d.polygon([(48, 30 + fy), (60, 30 + fy), (70 + sway, 76 + fy), (50, 85 + fy)], fill=robe_d)
    d.line((38, 34 + fy, 30 + sway, 78 + fy), fill=robe_l, width=2)
    # veil and face
    d.pieslice((32, 8 + fy, 64, 44 + fy), 180, 360, fill=veil)
    d.rectangle((32, 26 + fy, 64, 44 + fy), fill=veil)
    d.ellipse((39, 16 + fy, 57, 36 + fy), fill=(226, 234, 250, 230))
    d.rectangle((39, 14 + fy, 57, 19 + fy), fill=robe_l)
    d.rectangle((43, 24 + fy, 46, 27 + fy), fill=(40, 60, 120, 255))
    d.rectangle((50, 24 + fy, 53, 27 + fy), fill=(40, 60, 120, 255))
    d.line((45, 32 + fy, 51, 32 + fy), fill=(150, 160, 200, 255))
    # gold rosary
    for k in range(6):
        d.point((42 + k * 2, 44 + fy + abs(k - 2.5)), fill=GOLD)
    d.rectangle((47, 48 + fy, 49, 54 + fy), fill=GOLD)
    d.rectangle((45, 50 + fy, 51, 51 + fy), fill=GOLD)
    # lantern on a raised arm
    lift = -14 if anim == "attack" else 0
    lx, ly = 70, 46 + fy + lift
    d.line((58, 40 + fy, lx, ly - 6), fill=robe, width=4)
    d.line((lx, ly - 10, lx, ly - 4), fill=GOLD_D)
    d.rectangle((lx - 5, ly - 4, lx + 5, ly + 8), fill=GOLD_D)
    d.rectangle((lx - 3, ly - 2, lx + 3, ly + 6), fill=(170, 230, 255, 255))
    img = outline(img, (30, 34, 60, 255))
    glow(img, (lx, ly + 2), 10 if anim != "attack" else 18, (150, 220, 255, 170))
    glow(img, (44, 25 + fy), 5, (120, 180, 255, 120))
    glow(img, (52, 25 + fy), 5, (120, 180, 255, 120))
    return img


def awakened_statue(anim, t):
    """A great hall statue come to life: stone, a tower shield and blue cracks."""
    img = canvas()
    d = ImageDraw.Draw(img)
    bob = int(1 * math.sin(t * math.tau))
    step = int(3 * math.sin(t * math.tau)) if anim == "walk" else 0
    slam = int(12 * math.sin(t * math.pi)) if anim == "attack" else 0
    ground_shadow(d, 48, 90, 28)
    st, st_d, st_l = (172, 176, 188, 255), (116, 120, 136, 255), (210, 214, 224, 255)
    crack = (110, 200, 255, 255)
    # base plinth stuck to the feet
    d.rectangle((26, 80, 70, 90), fill=st_d)
    d.rectangle((26, 80, 70, 82), fill=st)
    d.rectangle((32, 84, 64, 86), fill=GOLD_D)
    # legs
    d.rectangle((34, 60 + step, 45, 80), fill=st)
    d.rectangle((51, 60 - step, 62, 80), fill=st_d)
    # body
    d.polygon([(28, 30 + bob), (68, 30 + bob), (64, 62 + bob), (32, 62 + bob)], fill=st)
    d.polygon([(48, 30 + bob), (68, 30 + bob), (64, 62 + bob), (48, 62 + bob)], fill=st_d)
    d.line((30, 32 + bob, 46, 32 + bob), fill=st_l, width=2)
    d.line((40, 38 + bob, 46, 46 + bob, 42, 54 + bob), fill=crack, width=1)
    d.line((56, 34 + bob, 52, 44 + bob), fill=crack, width=1)
    # tower shield on the left
    d.rectangle((14, 36 + bob, 30, 70 + bob), fill=st_l)
    d.rectangle((14, 36 + bob, 30, 70 + bob), outline=st_d)
    d.rectangle((21, 40 + bob, 23, 66 + bob), fill=GOLD)
    d.rectangle((16, 50 + bob, 28, 52 + bob), fill=GOLD)
    # sword arm comes down on attack
    hx, hy = 70, 40 + bob + slam // 2
    d.line((62, 34 + bob, hx, hy), fill=st, width=7)
    d.line((hx, hy, hx + 2, hy - 34 + slam * 2), fill=st_l, width=4)
    d.line((hx - 5, hy - 2, hx + 6, hy - 2), fill=st_d, width=2)
    # helm
    d.rounded_rectangle((38, 10 + bob, 58, 32 + bob), 5, fill=st)
    d.rectangle((48, 10 + bob, 58, 32 + bob), fill=st_d)
    d.rectangle((40, 20 + bob, 56, 23 + bob), fill=(20, 24, 40, 255))
    d.polygon([(46, 10 + bob), (48, 2 + bob), (50, 10 + bob)], fill=GOLD)
    img = outline(img)
    glow(img, (44, 21 + bob), 5, (120, 210, 255, 170))
    glow(img, (52, 21 + bob), 5, (120, 210, 255, 170))
    glow(img, (44, 46 + bob), 9, (110, 200, 255, 90))
    if anim == "attack" and t > 0.4:
        glow(img, (hx, 86), 16, (160, 220, 255, 150))
    return img


def profane_archbishop(anim, t):
    """A fallen archbishop in a torn robe and tall mitre, with green fire."""
    img = canvas()
    d = ImageDraw.Draw(img)
    fy = int(2 * math.sin(t * math.tau))
    sway = int(3 * math.sin(t * math.tau)) if anim == "walk" else 0
    ground_shadow(d, 48, 90, 20)
    robe, robe_d, robe_l = (96, 34, 96, 255), (60, 18, 62, 255), (140, 64, 140, 255)
    trim = GOLD
    fire = (150, 255, 120, 255)
    hem = [(24 + sway, 86), (30, 80), (36, 88), (42, 81), (48, 88), (54, 81), (60, 88), (66, 80), (72 + sway, 86)]
    d.polygon([(34, 36 + fy), (62, 36 + fy)] + hem[::-1], fill=robe)
    d.polygon([(48, 36 + fy), (62, 36 + fy), (72 + sway, 86), (48, 88)], fill=robe_d)
    d.line((36, 38 + fy, 26 + sway, 84), fill=robe_l, width=2)
    # stole with crosses
    d.rectangle((44, 36 + fy, 52, 84), fill=trim)
    for y in (46, 60, 74):
        d.rectangle((47, y + fy, 49, y + 7 + fy), fill=robe_d)
        d.rectangle((45, y + 2 + fy, 51, y + 3 + fy), fill=robe_d)
    # face, pale and hollow
    d.ellipse((38, 20 + fy, 58, 40 + fy), fill=(206, 200, 186, 255))
    d.rectangle((41, 28 + fy, 45, 31 + fy), fill=(20, 12, 20, 255))
    d.rectangle((51, 28 + fy, 55, 31 + fy), fill=(20, 12, 20, 255))
    d.line((44, 36 + fy, 52, 36 + fy), fill=(90, 60, 70, 255))
    # tall mitre
    d.polygon([(38, 22 + fy), (58, 22 + fy), (56, 6 + fy), (48, -2 + fy), (40, 6 + fy)], fill=robe_l)
    d.line((48, 0 + fy, 48, 22 + fy), fill=trim, width=2)
    d.line((40, 20 + fy, 56, 20 + fy), fill=trim, width=2)
    # crozier, raised on attack
    raise_ = -10 if anim == "attack" else 0
    cx = 72
    d.line((66, 44 + fy, cx, 48 + fy + raise_), fill=robe, width=5)
    d.line((cx, 20 + fy + raise_, cx, 86 + raise_ // 2), fill=GOLD_D, width=3)
    d.arc((cx - 2, 10 + fy + raise_, cx + 12, 26 + fy + raise_), 180, 450, fill=trim, width=3)
    # other hand with green fire
    d.line((32, 44 + fy, 22, 56 + fy), fill=robe, width=5)
    img = outline(img, (26, 10, 28, 255))
    glow(img, (43, 29 + fy), 5, fire[:3] + (180,))
    glow(img, (53, 29 + fy), 5, fire[:3] + (180,))
    flicker = 0.7 + 0.3 * math.sin(t * math.tau * 2)
    glow(img, (20, 56 + fy), int(9 + 4 * flicker) if anim != "attack" else 18, fire[:3] + (190,))
    glow(img, (cx + 5, 18 + fy + raise_), 8, (200, 90, 220, 150))
    return img


BOSSES = {
    "bell_gargoyle": bell_gargoyle,
    "stained_glass_knight": stained_glass_knight,
    "spectral_abbess": spectral_abbess,
    "awakened_statue": awakened_statue,
    "profane_archbishop": profane_archbishop,
}


def main():
    for folder in (SPRITES, FRAMES, PORTRAITS):
        os.makedirs(folder, exist_ok=True)
    for boss_id, draw in BOSSES.items():
        build(boss_id, draw)
    print("church bosses written:", sorted(BOSSES))


if __name__ == "__main__":
    main()
