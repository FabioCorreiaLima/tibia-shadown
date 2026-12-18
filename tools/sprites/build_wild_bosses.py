#!/usr/bin/env python3
"""Draws the five wild-stage bosses as original pixel art and writes their
animations, in the same layout as build_bosses.py (idle, walk, attack and
death rows, a SpriteFrames resource and a bestiary portrait).

Run from the repository root:  python3 tools/sprites/build_wild_bosses.py
"""
import math
import os
import sys

from PIL import ImageDraw

sys.path.insert(0, os.path.dirname(__file__))
from build_bosses import (  # noqa: E402
    FRAMES, PORTRAITS, SPRITES, build, canvas, glow, ground_shadow, outline, shade,
)


def dune_scarab(anim, t):
    """A huge sand-gold beetle with a horn and a shell that opens to strike."""
    img = canvas()
    d = ImageDraw.Draw(img)
    bob = int(1.5 * math.sin(t * math.tau))
    step = math.sin(t * math.tau * 2) if anim == "walk" else 0.0
    ground_shadow(d, 48, 86, 32)
    shell, shell_d, shell_l = (204, 150, 54, 255), (140, 96, 30, 255), (246, 206, 110, 255)
    leg = (90, 60, 30, 255)
    for k, side in ((0, -1), (1, -1), (2, -1), (0, 1), (1, 1), (2, 1)):
        x = 48 + side * 22
        y = 64 + k * 8 + bob
        lift = int(3 * step) * (1 if (k + (side > 0)) % 2 else -1)
        d.line((x, y, x + side * 14, y + 8 - lift, x + side * 18, y + 18 - lift), fill=leg, width=3)
    open_ = int(8 * math.sin(t * math.pi)) if anim == "attack" else 0
    # wings flash out when the shell opens
    if open_:
        for side in (-1, 1):
            d.polygon([(48, 52 + bob), (48 + side * (30 + open_), 40 + bob), (48 + side * (26 + open_), 70 + bob)], fill=(200, 230, 255, 150))
    shade(d, (24, 46 + bob, 72, 84 + bob), (70, 48, 24, 255), (110, 80, 40, 255), (46, 30, 14, 255))
    for side in (-1, 1):
        box = (48 - 26 if side < 0 else 48, 44 + bob, 48 if side < 0 else 48 + 26, 84 + bob)
        ox = side * open_
        d.chord((box[0] + ox - (0 if side > 0 else 0), box[1], box[2] + ox, box[3]), 90 if side < 0 else 270, 270 if side < 0 else 450, fill=shell)
    d.line((48 - open_, 46 + bob, 48 - open_, 82 + bob), fill=shell_d, width=2)
    d.line((48 + open_, 46 + bob, 48 + open_, 82 + bob), fill=shell_d, width=2)
    d.arc((26 - open_, 48 + bob, 46 - open_, 80 + bob), 200, 260, fill=shell_l, width=2)
    d.arc((50 + open_, 48 + bob, 70 + open_, 80 + bob), 280, 340, fill=shell_l, width=2)
    # head and horn
    shade(d, (34, 30 + bob, 62, 52 + bob), shell_d, shell, (100, 66, 20, 255))
    d.polygon([(44, 34 + bob), (48, 4 + bob), (54, 34 + bob)], fill=shell_l)
    d.polygon([(48, 4 + bob), (54, 34 + bob), (49, 34 + bob)], fill=shell)
    for side in (-1, 1):
        d.line((48 + side * 10, 48 + bob, 48 + side * 16, 56 + bob), fill=leg, width=3)
    d.rectangle((40, 40 + bob, 43, 43 + bob), fill=(120, 230, 255, 255))
    d.rectangle((53, 40 + bob, 56, 43 + bob), fill=(120, 230, 255, 255))
    img = outline(img, (50, 32, 14, 255))
    glow(img, (41, 41 + bob), 5, (140, 230, 255, 150))
    glow(img, (55, 41 + bob), 5, (140, 230, 255, 150))
    if anim == "attack":
        glow(img, (48, 6 + bob), 10, (255, 230, 140, int(180 * math.sin(t * math.pi))))
    return img


def armored_crab(anim, t):
    """A giant crab with barnacle armour and one oversized claw."""
    img = canvas()
    d = ImageDraw.Draw(img)
    bob = int(1.5 * math.sin(t * math.tau))
    side_step = int(4 * math.sin(t * math.tau)) if anim == "walk" else 0
    ground_shadow(d, 48, 86, 32)
    red, red_d, red_l = (206, 74, 52, 255), (140, 44, 34, 255), (246, 130, 96, 255)
    for k in range(3):
        for side in (-1, 1):
            x = 48 + side * (18 + k * 6) + side_step
            d.line((48 + side * 14 + side_step, 66 + bob, x + side * 8, 76 + bob, x + side * 10, 88), fill=red_d, width=3)
    shade(d, (18 + side_step, 46 + bob, 78 + side_step, 80 + bob), red, red_l, red_d)
    for x, y in ((30, 56), (60, 54), (46, 50), (66, 64)):
        d.ellipse((x + side_step - 3, y + bob - 3, x + side_step + 3, y + bob + 3), fill=(226, 220, 196, 255))
        d.point((x + side_step, y + bob - 1), fill=(120, 110, 96, 255))
    # eyes on stalks
    for side in (-1, 1):
        ex = 48 + side * 8 + side_step
        d.line((ex, 50 + bob, ex, 40 + bob), fill=red_d, width=2)
        d.ellipse((ex - 3, 36 + bob, ex + 3, 42 + bob), fill=(20, 20, 26, 255))
        d.point((ex - 1, 38 + bob), fill=(255, 255, 255, 255))
    # small claw left, big claw right that snaps on attack
    d.line((22 + side_step, 62 + bob, 12, 52 + bob), fill=red, width=5)
    d.pieslice((2, 38 + bob, 18, 54 + bob), 200, 520, fill=red_l)
    snap = math.sin(t * math.pi) if anim == "attack" else 0.15
    cx, cy = 80, 42 + bob - int(10 * snap)
    d.line((70 + side_step, 62 + bob, cx - 4, cy + 10), fill=red, width=7)
    d.ellipse((cx - 14, cy - 10, cx + 12, cy + 14), fill=red)
    gap = int(10 * snap)
    d.polygon([(cx - 4, cy - 8), (cx + 14, cy - 18 - gap), (cx + 8, cy - 4)], fill=red_l)
    d.polygon([(cx - 4, cy + 2), (cx + 16, cy - 4 + gap // 2), (cx + 6, cy + 8)], fill=red_d)
    img = outline(img, (60, 20, 16, 255))
    if anim == "attack":
        glow(img, (cx + 12, cy - 8), 12, (180, 230, 255, int(160 * snap)))
    return img


def magma_smith(anim, t):
    """A hulking smith of cooled stone with glowing cracks and a hammer."""
    img = canvas()
    d = ImageDraw.Draw(img)
    bob = int(1.5 * math.sin(t * math.tau))
    step = int(4 * math.sin(t * math.tau)) if anim == "walk" else 0
    ground_shadow(d, 48, 88, 28)
    rock, rock_d, rock_l = (74, 62, 64, 255), (46, 38, 42, 255), (110, 96, 96, 255)
    lava = (255, 140, 40, 255)
    d.rectangle((34, 64 + step, 45, 88), fill=rock)
    d.rectangle((51, 64 - step, 62, 88), fill=rock_d)
    d.rectangle((32, 84, 47, 89), fill=rock_d)
    d.rectangle((49, 84, 64, 89), fill=rock_d)
    d.polygon([(24, 32 + bob), (72, 32 + bob), (66, 68 + bob), (30, 68 + bob)], fill=rock)
    d.polygon([(48, 32 + bob), (72, 32 + bob), (66, 68 + bob), (48, 68 + bob)], fill=rock_d)
    # leather apron
    d.polygon([(36, 46 + bob), (60, 46 + bob), (58, 74 + bob), (38, 74 + bob)], fill=(110, 70, 40, 255))
    d.line((36, 46 + bob, 60, 46 + bob), fill=(160, 110, 60, 255), width=2)
    for pts in (((30, 36), (36, 44), (33, 52)), ((64, 38), (60, 46)), ((44, 34), (50, 40), (47, 44))):
        d.line([(x, y + bob) for x, y in pts], fill=lava, width=2)
    # head with a glowing mouth
    shade(d, (36, 12 + bob, 60, 34 + bob), rock, rock_l, rock_d)
    d.rectangle((40, 20 + bob, 44, 23 + bob), fill=(255, 210, 90, 255))
    d.rectangle((52, 20 + bob, 56, 23 + bob), fill=(255, 210, 90, 255))
    d.rectangle((42, 28 + bob, 54, 30 + bob), fill=lava)
    # hammer: raised then brought down on attack
    a = (-2.2 + 2.6 * t) if anim == "attack" else -0.6 + 0.05 * math.sin(t * math.tau)
    hx, hy = 66, 40 + bob
    tx, ty = hx + 20 * math.sin(a + math.pi / 2), hy - 20 * math.cos(a + math.pi / 2)
    d.line((62, 36 + bob, hx, hy), fill=rock, width=8)
    d.line((hx, hy, tx, ty), fill=(110, 80, 50, 255), width=3)
    d.ellipse((int(tx) - 9, int(ty) - 7, int(tx) + 9, int(ty) + 7), fill=(60, 60, 70, 255))
    d.ellipse((int(tx) - 5, int(ty) - 3, int(tx) + 5, int(ty) + 3), fill=lava)
    d.line((34, 36 + bob, 22, 54 + bob), fill=rock, width=7)
    img = outline(img, (24, 16, 18, 255))
    glow(img, (48, 29 + bob), 8, (255, 140, 40, 140))
    glow(img, (int(tx), int(ty)), 12 if anim == "attack" else 8, (255, 150, 50, 150))
    if anim == "attack" and t > 0.6:
        glow(img, (int(tx), 86), 18, (255, 160, 60, 170))
    return img


def spore_queen(anim, t):
    """A mushroom queen in a gown of gills, crowned by a glowing cap."""
    img = canvas()
    d = ImageDraw.Draw(img)
    sway = int(2 * math.sin(t * math.tau)) if anim != "attack" else 0
    bob = int(1.5 * math.sin(t * math.tau))
    ground_shadow(d, 48, 88, 22)
    gown, gown_d = (150, 86, 170, 255), (100, 52, 120, 255)
    d.polygon([(30 + sway, 86), (38, 44 + bob), (58, 44 + bob), (66 + sway, 86)], fill=gown)
    for x in range(34, 64, 4):
        d.line((48, 46 + bob, x + sway, 86), fill=gown_d)
    d.rectangle((40, 38 + bob, 56, 48 + bob), fill=(226, 214, 196, 255))
    # face
    d.ellipse((40, 26 + bob, 56, 42 + bob), fill=(232, 220, 204, 255))
    d.rectangle((43, 32 + bob, 45, 34 + bob), fill=(60, 20, 70, 255))
    d.rectangle((51, 32 + bob, 53, 34 + bob), fill=(60, 20, 70, 255))
    # the big cap
    puff = int(6 * math.sin(t * math.pi)) if anim == "attack" else 0
    cap, cap_d = (210, 80, 140, 255), (150, 50, 100, 255)
    d.pieslice((18 - puff, -6 - puff, 78 + puff, 44 + puff), 180, 360, fill=cap)
    d.chord((18 - puff, 14, 78 + puff, 26), 0, 180, fill=cap_d)
    for x, y, r in ((30, 10, 4), (46, 4, 4), (62, 10, 4), (38, 15, 3), (56, 16, 3)):
        d.ellipse((x - r, y - r, x + r, y + r), fill=(255, 220, 250, 255))
    # arms holding a staff with a spore lantern
    d.line((58, 50 + bob, 70, 56 + bob), fill=gown, width=4)
    d.line((70, 30 + bob, 72, 86), fill=(96, 74, 52, 255), width=3)
    d.ellipse((64, 22 + bob, 78, 34 + bob), fill=(180, 255, 200, 255))
    d.line((38, 50 + bob, 28, 60 + bob), fill=gown, width=4)
    img = outline(img, (40, 16, 44, 255))
    glow(img, (71, 28 + bob), 10 if anim != "attack" else 16, (170, 255, 190, 160))
    glow(img, (48, 10), 16, (255, 170, 230, 70 + (90 if anim == "attack" else 0)))
    return img


def storm_griffin(anim, t):
    """A white and blue griffin crackling with lightning."""
    img = canvas()
    d = ImageDraw.Draw(img)
    fly = int(4 * math.sin(t * math.tau))
    flap = math.sin(t * math.tau * (2 if anim == "walk" else 1))
    ground_shadow(d, 48, 88, 24)
    fur, fur_d = (222, 214, 196, 255), (168, 156, 136, 255)
    feather, feather_d, feather_l = (230, 236, 248, 255), (120, 150, 200, 255), (255, 255, 255, 255)
    # wings
    for side in (-1, 1):
        rx, ry = 48 + side * 10, 44 + fly
        tip = (48 + side * 46, 14 + fly - int(14 * flap))
        mid = (48 + side * 36, 46 + fly)
        d.polygon([(rx, ry), tip, mid, (48 + side * 20, 58 + fly)], fill=feather)
        for k in range(4):
            fx = rx + (tip[0] - rx) * (0.35 + 0.18 * k)
            fy = ry + (tip[1] - ry) * (0.35 + 0.18 * k)
            d.line((fx, fy, fx + side * 4, fy + 14), fill=feather_d, width=2)
    # lion body and legs
    shade(d, (28, 46 + fly, 70, 74 + fly), fur, (240, 234, 220, 255), fur_d)
    for x in (32, 40, 56, 64):
        d.rectangle((x, 66 + fly, x + 5, 84 + fly // 2), fill=fur_d)
    d.line((68, 60 + fly, 82, 52 + fly, 86, 58 + fly), fill=fur_d, width=3)
    d.ellipse((84, 54 + fly, 90, 62 + fly), fill=feather_d)
    # eagle head and beak
    shade(d, (30, 22 + fly, 54, 46 + fly), feather, feather_l, feather_d)
    d.polygon([(30, 32 + fly), (20, 36 + fly), (30, 40 + fly)], fill=(240, 196, 60, 255))
    d.rectangle((36, 30 + fly, 39, 33 + fly), fill=(60, 140, 255, 255))
    d.polygon([(44, 22 + fly), (50, 12 + fly), (52, 24 + fly)], fill=feather_d)
    img = outline(img, (30, 40, 70, 255))
    glow(img, (37, 31 + fly), 6, (120, 190, 255, 170))
    if anim == "attack":
        k = math.sin(t * math.pi)
        dd = ImageDraw.Draw(img)
        bolt = [(22, 36 + fly), (14, 50 + fly), (20, 52 + fly), (10, 70 + fly)]
        dd.line(bolt, fill=(200, 230, 255, int(255 * k)), width=2)
        glow(img, (14, 52 + fly), 14, (160, 210, 255, int(170 * k)))
    return img


def ore_golem(anim, t):
    """A golem of mine rock studded with gold ore, a pickaxe for an arm and a lantern in its chest."""
    img = canvas()
    d = ImageDraw.Draw(img)
    bob = int(1.5 * math.sin(t * math.tau))
    step = int(4 * math.sin(t * math.tau)) if anim == "walk" else 0
    ground_shadow(d, 48, 88, 30)
    rock, rock_d, rock_l = (112, 96, 84, 255), (76, 64, 56, 255), (150, 132, 116, 255)
    gold = (240, 196, 70, 255)
    # legs
    d.rectangle((30, 62 + step, 44, 88), fill=rock_d)
    d.rectangle((52, 62 - step, 66, 88), fill=rock)
    # body: stacked boulders
    shade(d, (20, 28 + bob, 76, 72 + bob), rock, rock_l, rock_d)
    shade(d, (34, 8 + bob, 62, 34 + bob), rock, rock_l, rock_d)
    for x, y in ((28, 40), (64, 50), (40, 62), (58, 34), (46, 18)):
        d.polygon([(x, y + bob), (x + 4, y - 3 + bob), (x + 6, y + 1 + bob), (x + 2, y + 4 + bob)], fill=gold)
    # eyes
    d.rectangle((40, 18 + bob, 44, 21 + bob), fill=(255, 220, 120, 255))
    d.rectangle((52, 18 + bob, 56, 21 + bob), fill=(255, 220, 120, 255))
    # lantern in the chest
    d.rectangle((42, 42 + bob, 54, 54 + bob), fill=(50, 46, 52, 255))
    d.rectangle((44, 44 + bob, 52, 52 + bob), fill=(255, 210, 110, 255))
    # left arm: a fist of rock
    d.line((26, 42 + bob, 14, 60 + bob), fill=rock, width=9)
    d.ellipse((6, 56 + bob, 22, 70 + bob), fill=rock_d)
    # right arm: a pickaxe that swings down on attack
    a = (-2.0 + 2.4 * t) if anim == "attack" else -0.5 + 0.05 * math.sin(t * math.tau)
    hx, hy = 72, 40 + bob
    tx, ty = hx + 24 * math.sin(a + math.pi / 2), hy - 24 * math.cos(a + math.pi / 2)
    d.line((68, 40 + bob, hx, hy), fill=rock, width=9)
    d.line((hx, hy, tx, ty), fill=(120, 84, 50, 255), width=3)
    # the pick's head lies across the handle, with a point at each end
    hx2, hy2 = math.cos(a), math.sin(a)          # along the handle
    nx, ny = -math.sin(a), math.cos(a)           # across it
    head = [(tx - 15 * nx, ty - 15 * ny), (tx - 3 * nx + 4 * hx2, ty - 3 * ny + 4 * hy2),
            (tx + 3 * nx + 4 * hx2, ty + 3 * ny + 4 * hy2), (tx + 15 * nx, ty + 15 * ny),
            (tx + 3 * nx - 2 * hx2, ty + 3 * ny - 2 * hy2), (tx - 3 * nx - 2 * hx2, ty - 3 * ny - 2 * hy2)]
    d.polygon(head, fill=(164, 166, 182, 255))
    d.line((head[0], head[1], head[2], head[3]), fill=(214, 216, 230, 255))
    img = outline(img, (36, 28, 24, 255))
    glow(img, (48, 48 + bob), 12, (255, 200, 100, 150))
    glow(img, (42, 19 + bob), 5, (255, 220, 120, 140))
    glow(img, (54, 19 + bob), 5, (255, 220, 120, 140))
    if anim == "attack" and t > 0.6:
        glow(img, (int(tx), 86), 16, (255, 220, 140, 150))
    return img


def crystal_spider(anim, t):
    """A great spider whose back is a cluster of violet crystals."""
    img = canvas()
    d = ImageDraw.Draw(img)
    bob = int(1.5 * math.sin(t * math.tau))
    walk = math.sin(t * math.tau * 2) if anim == "walk" else 0.0
    ground_shadow(d, 48, 86, 34)
    body, body_d = (60, 56, 84, 255), (36, 32, 54, 255)
    crys, crys_d, crys_l = (190, 130, 255, 255), (130, 80, 200, 255), (236, 210, 255, 255)
    # eight legs
    for k in range(4):
        for side in (-1, 1):
            lift = int(4 * walk) * (1 if (k + (side > 0)) % 2 else -1)
            kx = 48 + side * (10 + k * 3)
            ky = 58 + k * 4 + bob
            knee = (48 + side * (28 + k * 4), 40 + k * 6 + bob - lift)
            foot = (48 + side * (36 + k * 3), 84 - k * 2)
            d.line((kx, ky, knee[0], knee[1], foot[0], foot[1]), fill=body_d, width=3)
            d.point(knee, fill=crys_l)
    # abdomen with crystals
    shade(d, (26, 36 + bob, 70, 70 + bob), body, (84, 80, 110, 255), body_d)
    grow = int(5 * math.sin(t * math.pi)) if anim == "attack" else 0
    for cx, top, w in ((48, 14 - grow, 6), (36, 24 - grow, 4), (60, 22 - grow, 4), (42, 30, 3), (55, 30, 3)):
        d.polygon([(cx - w, 46 + bob), (cx - w, top + w + bob), (cx, top + bob), (cx + w, top + w + bob), (cx + w, 46 + bob)], fill=crys)
        d.polygon([(cx, top + bob), (cx + w, top + w + bob), (cx + w, 46 + bob), (cx, 46 + bob)], fill=crys_d)
    # head with many eyes
    shade(d, (36, 60 + bob, 60, 78 + bob), body, (84, 80, 110, 255), body_d)
    for x, y in ((41, 66), (46, 64), (50, 64), (55, 66), (44, 70), (52, 70)):
        d.point((x, y + bob), fill=(255, 120, 220, 255))
    for side in (-1, 1):
        d.line((48 + side * 4, 76 + bob, 48 + side * 6, 82 + bob), fill=crys_l, width=2)
    img = outline(img, (24, 18, 40, 255))
    glow(img, (48, 28 + bob), 18 if anim == "attack" else 12, (200, 150, 255, 130))
    glow(img, (48, 67 + bob), 6, (255, 140, 230, 120))
    return img


def ash_phoenix(anim, t):
    """A bird of grey ash and embers that bursts into flame when it strikes."""
    img = canvas()
    d = ImageDraw.Draw(img)
    fly = int(4 * math.sin(t * math.tau))
    flap = math.sin(t * math.tau * (2 if anim == "walk" else 1))
    burn = math.sin(t * math.pi) if anim == "attack" else 0.0
    ground_shadow(d, 48, 88, 22)
    ash, ash_d, ash_l = (120, 112, 108, 255), (72, 66, 64, 255), (170, 162, 156, 255)
    fire, fire_l = (250, 120, 40, 255), (255, 214, 100, 255)
    # wings, edged with fire
    for side in (-1, 1):
        root = (48 + side * 8, 40 + fly)
        tip = (48 + side * 46, 10 + fly - int(16 * flap))
        mid = (48 + side * 38, 50 + fly)
        d.polygon([root, tip, mid, (48 + side * 16, 56 + fly)], fill=ash)
        for k in range(4):
            fx = root[0] + (tip[0] - root[0]) * (0.3 + 0.2 * k)
            fy = root[1] + (tip[1] - root[1]) * (0.3 + 0.2 * k)
            d.line((fx, fy, fx + side * 5, fy + 16), fill=fire if k % 2 else ash_d, width=2)
        d.line((tip[0], tip[1], mid[0], mid[1]), fill=fire, width=2)
    # tail of flames
    for k, dx in enumerate((-8, 0, 8)):
        d.polygon([(48 + dx - 4, 62 + fly), (48 + dx * 2, 86 - k * 3), (48 + dx + 4, 62 + fly)], fill=fire if k != 1 else fire_l)
    # body and head
    shade(d, (36, 34 + fly, 60, 66 + fly), ash, ash_l, ash_d)
    shade(d, (38, 16 + fly, 58, 36 + fly), ash, ash_l, ash_d)
    d.polygon([(58, 24 + fly), (68, 28 + fly), (58, 31 + fly)], fill=(230, 170, 60, 255))
    d.rectangle((50, 23 + fly, 53, 26 + fly), fill=fire_l)
    for x in (42, 48, 54):
        d.polygon([(x - 3, 18 + fly), (x, 6 + fly - int(6 * burn)), (x + 3, 18 + fly)], fill=fire)
    img = outline(img, (40, 22, 16, 255))
    glow(img, (51, 24 + fly), 6, (255, 200, 90, 170))
    glow(img, (48, 74 + fly // 2), 14, (255, 130, 40, 120))
    if burn:
        glow(img, (48, 44 + fly), 30, (255, 140, 40, int(150 * burn)))
    return img


BOSSES = {
    "dune_scarab": dune_scarab,
    "armored_crab": armored_crab,
    "magma_smith": magma_smith,
    "spore_queen": spore_queen,
    "storm_griffin": storm_griffin,
    "ore_golem": ore_golem,
    "crystal_spider": crystal_spider,
    "ash_phoenix": ash_phoenix,
}


def main():
    for folder in (SPRITES, FRAMES, PORTRAITS):
        os.makedirs(folder, exist_ok=True)
    for boss_id, draw in BOSSES.items():
        build(boss_id, draw)
    print("wild bosses written:", sorted(BOSSES))


if __name__ == "__main__":
    main()
