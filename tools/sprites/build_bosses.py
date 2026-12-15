#!/usr/bin/env python3
"""Draws the four new bosses as original pixel art and writes their animations.

Each boss gets a sheet (entities/bosses/sprites/<id>.png) with one row per
animation (idle, walk, attack, death), a SpriteFrames resource
(entities/bosses/animations/<id>.tres) and a portrait for the bestiary
(entities/bosses/portraits/<id>.png).  Everything is drawn here from simple
shapes, so the art belongs to the project.

Run from the repository root:  python3 tools/sprites/build_bosses.py
"""
import math
import os

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SPRITES = os.path.join(ROOT, "entities", "bosses", "sprites")
FRAMES = os.path.join(ROOT, "entities", "bosses", "animations")
PORTRAITS = os.path.join(ROOT, "entities", "bosses", "portraits")
S = 96  # frame size in pixels
ROWS = [("idle", 4, 6.0, True), ("walk", 4, 8.0, True), ("attack", 4, 10.0, True), ("death", 6, 8.0, False)]
OUTLINE = (20, 14, 22, 255)


# ------------------------------------------------------------------ helpers
def canvas():
    return Image.new("RGBA", (S, S), (0, 0, 0, 0))


def outline(img, colour=OUTLINE):
    """One-pixel dark outline around everything drawn, like hand-made sprites."""
    alpha = img.split()[3].point(lambda a: 255 if a > 40 else 0)
    grown = alpha.filter(ImageFilter.MaxFilter(3))
    ring = ImageChops.subtract(grown, alpha)
    out = Image.new("RGBA", img.size, colour)
    out.putalpha(ring)
    out.alpha_composite(img)
    return out


def shade(d, box, base, light, dark):
    """Ellipse with a darker lower half and a small highlight."""
    x0, y0, x1, y1 = box
    d.ellipse(box, fill=base)
    h = (y1 - y0)
    d.chord((x0, y0 + h * 0.35, x1, y1), 0, 180, fill=dark)
    d.ellipse((x0 + (x1 - x0) * 0.22, y0 + h * 0.12, x0 + (x1 - x0) * 0.5, y0 + h * 0.34), fill=light)


def glow(img, centre, radius, colour):
    """Soft coloured light, used for eyes, cores and magic."""
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    cx, cy = centre
    for i in range(radius, 0, -1):
        a = int(colour[3] * (1 - i / radius) ** 1.6)
        d.ellipse((cx - i, cy - i, cx + i, cy + i), fill=colour[:3] + (a,))
    img.alpha_composite(layer)


def ground_shadow(d, cx, cy, w):
    d.ellipse((cx - w, cy - 5, cx + w, cy + 5), fill=(0, 0, 0, 90))


def death_frame(img, i, total):
    """Sinks and fades the last living frame for the death animation."""
    k = i / (total - 1)
    out = canvas()
    shrunk = img.resize((S, max(1, int(S * (1 - 0.45 * k)))), Image.NEAREST)
    faded = shrunk.copy()
    faded.putalpha(faded.split()[3].point(lambda a: int(a * (1 - k))))
    out.alpha_composite(faded, (0, S - shrunk.height))
    return out


# ------------------------------------------------------------------ bosses
def thorn_matriarch(anim, t):
    """A walking tree with a crown of thorns and red berries."""
    img = canvas()
    d = ImageDraw.Draw(img)
    bob = int(2 * math.sin(t * math.tau))
    step = int(4 * math.sin(t * math.tau)) if anim == "walk" else 0
    lunge = int(6 * math.sin(t * math.pi)) if anim == "attack" else 0
    ground_shadow(d, 48, 88, 26)
    bark, bark_dark, bark_light = (104, 70, 44, 255), (68, 44, 30, 255), (146, 104, 66, 255)
    # roots as legs
    for sx, off in ((-14, step), (0, -step), (14, step)):
        d.polygon([(48 + sx - 5, 64), (48 + sx + 5, 64), (48 + sx + 8 + off, 88), (48 + sx - 8 + off, 88)], fill=bark_dark)
    # trunk
    d.rounded_rectangle((32, 34 + bob, 64, 70 + bob), 10, fill=bark)
    d.rectangle((52, 38 + bob, 62, 68 + bob), fill=bark_dark)
    for y in (44, 52, 60):
        d.line((36, y + bob, 46, y + 3 + bob), fill=bark_dark, width=1)
    d.line((36, 36 + bob, 36, 66 + bob), fill=bark_light)
    # arms of branches with thorns
    raise_ = 14 if anim == "attack" and t > 0.25 else 0
    for side in (-1, 1):
        x0 = 48 + side * 14
        tip = (48 + side * (34 + lunge // 2), 44 + bob - raise_)
        d.line((x0, 46 + bob, tip[0], tip[1]), fill=bark, width=6)
        for k in (0.4, 0.7, 1.0):
            px = x0 + (tip[0] - x0) * k
            py = 46 + bob + (tip[1] - 46 - bob) * k
            d.polygon([(px, py - 3), (px + side * 6, py - 7), (px + 2, py + 1)], fill=(190, 160, 110, 255))
    # crown of leaves
    leaf, leaf_dark, leaf_light = (52, 104, 54, 255), (30, 66, 40, 255), (96, 150, 76, 255)
    for cx, cy, r in ((48, 22, 20), (32, 28, 13), (64, 28, 13), (40, 14, 11), (58, 14, 11)):
        shade(d, (cx - r, cy - r + bob, cx + r, cy + r + bob), leaf, leaf_light, leaf_dark)
    for bx, by in ((34, 22), (58, 18), (46, 34), (66, 32), (28, 34), (50, 10)):
        d.rectangle((bx, by + bob, bx + 2, by + 2 + bob), fill=(196, 40, 52, 255))
    # face
    eye = (255, 214, 80, 255) if anim != "attack" else (255, 120, 60, 255)
    d.rectangle((39, 44 + bob, 43, 47 + bob), fill=eye)
    d.rectangle((53, 44 + bob, 57, 47 + bob), fill=eye)
    d.line((41, 55 + bob, 55, 55 + bob), fill=(30, 18, 14, 255), width=2)
    img = outline(img)
    glow(img, (41, 45 + bob), 6, (255, 210, 90, 120))
    glow(img, (55, 45 + bob), 6, (255, 210, 90, 120))
    if anim == "attack":
        glow(img, (48 + 34, 30), 10, (140, 220, 90, int(160 * math.sin(t * math.pi))))
    return img


def glacial_colossus(anim, t):
    """A giant of stacked ice blocks with a glowing heart."""
    img = canvas()
    d = ImageDraw.Draw(img)
    bob = int(1.5 * math.sin(t * math.tau))
    step = int(3 * math.sin(t * math.tau)) if anim == "walk" else 0
    slam = int(10 * math.sin(t * math.pi)) if anim == "attack" else 0
    ground_shadow(d, 48, 89, 30)
    ice, ice_dark, ice_light = (138, 196, 226, 255), (74, 124, 170, 255), (220, 244, 255, 255)
    stone = (92, 104, 128, 255)
    # legs
    d.rectangle((30, 66 + step, 44, 88), fill=ice_dark)
    d.rectangle((52, 66 - step, 66, 88), fill=ice_dark)
    d.rectangle((30, 66 + step, 44, 70 + step), fill=ice)
    d.rectangle((52, 66 - step, 66, 70 - step), fill=ice)
    # body
    d.polygon([(24, 36 + bob), (72, 36 + bob), (66, 70 + bob), (30, 70 + bob)], fill=ice)
    d.polygon([(48, 36 + bob), (72, 36 + bob), (66, 70 + bob), (48, 70 + bob)], fill=ice_dark)
    d.line((26, 38 + bob, 46, 38 + bob), fill=ice_light, width=2)
    d.polygon([(40, 44 + bob), (56, 44 + bob), (48, 62 + bob)], fill=stone)
    # arms (fists come down on attack)
    for side in (-1, 1):
        sx = 48 + side * 30
        fy = 56 + bob + slam
        d.rectangle((sx - 7, 40 + bob, sx + 7, fy), fill=ice)
        d.rectangle((sx - 9, fy - 2, sx + 9, fy + 10), fill=ice_dark)
        d.rectangle((sx - 9, fy - 2, sx + 9, fy + 1), fill=ice_light)
    # shoulder crystals
    for side in (-1, 1):
        x = 48 + side * 26
        d.polygon([(x - 6, 38 + bob), (x, 20 + bob), (x + 6, 38 + bob)], fill=ice_light)
        d.polygon([(x, 38 + bob), (x, 20 + bob), (x + 6, 38 + bob)], fill=ice)
    # head
    d.rectangle((38, 22 + bob, 58, 36 + bob), fill=ice)
    d.rectangle((48, 22 + bob, 58, 36 + bob), fill=ice_dark)
    d.rectangle((41, 28 + bob, 45, 30 + bob), fill=(30, 240, 255, 255))
    d.rectangle((51, 28 + bob, 55, 30 + bob), fill=(30, 240, 255, 255))
    img = outline(img, (16, 26, 44, 255))
    pulse = 0.6 + 0.4 * math.sin(t * math.tau)
    glow(img, (48, 52 + bob), 12, (80, 230, 255, int(200 * pulse)))
    if anim == "attack" and t > 0.5:
        glow(img, (18, 70), 14, (190, 245, 255, 150))
        glow(img, (78, 70), 14, (190, 245, 255, 150))
    return img


def ossuary_king(anim, t):
    """A floating skeleton king in a torn robe, with a crown and a sceptre."""
    img = canvas()
    d = ImageDraw.Draw(img)
    float_y = int(4 * math.sin(t * math.tau))
    sway = int(3 * math.sin(t * math.tau)) if anim == "walk" else 0
    cast = anim == "attack"
    ground_shadow(d, 48, 90, 18)
    robe, robe_dark, robe_light = (78, 44, 104, 255), (46, 24, 66, 255), (120, 74, 150, 255)
    bone, bone_dark = (232, 222, 196, 255), (168, 156, 132, 255)
    gold = (232, 186, 70, 255)
    y = float_y
    # torn robe
    hem = [(28 + sway, 80 + y), (34, 74 + y), (40, 82 + y), (46, 75 + y), (52, 83 + y), (58, 75 + y), (64, 81 + y), (68 + sway, 74 + y)]
    d.polygon([(34, 40 + y), (62, 40 + y)] + hem[::-1], fill=robe)
    d.polygon([(48, 40 + y), (62, 40 + y), (68 + sway, 74 + y), (52, 83 + y)], fill=robe_dark)
    d.line((36, 42 + y, 30 + sway, 76 + y), fill=robe_light, width=2)
    # ribs
    for i in range(4):
        d.line((41, 46 + i * 5 + y, 55, 46 + i * 5 + y), fill=bone, width=2)
    d.line((48, 44 + y, 48, 64 + y), fill=bone_dark, width=2)
    # arms
    raise_ = -12 if cast else 0
    d.line((36, 44 + y, 24, 58 + y), fill=bone, width=3)
    d.line((60, 44 + y, 72, 52 + y + raise_), fill=bone, width=3)
    # sceptre
    d.line((74, 30 + y + raise_, 70, 72 + y + raise_), fill=gold, width=3)
    d.ellipse((69, 22 + y + raise_, 79, 32 + y + raise_), fill=(150, 255, 170, 255))
    # skull
    d.ellipse((36, 18 + y, 60, 42 + y), fill=bone)
    d.chord((36, 26 + y, 60, 42 + y), 0, 180, fill=bone_dark)
    d.rectangle((41, 26 + y, 46, 31 + y), fill=(12, 8, 16, 255))
    d.rectangle((50, 26 + y, 55, 31 + y), fill=(12, 8, 16, 255))
    d.polygon([(47, 33 + y), (49, 33 + y), (48, 36 + y)], fill=(12, 8, 16, 255))
    for tx in range(42, 55, 3):
        d.line((tx, 38 + y, tx, 40 + y), fill=(60, 50, 40, 255))
    # crown
    d.polygon([(36, 20 + y), (60, 20 + y), (62, 10 + y), (56, 15 + y), (52, 6 + y), (48, 14 + y), (44, 6 + y), (40, 15 + y), (34, 10 + y)], fill=gold)
    d.rectangle((46, 16 + y, 50, 19 + y), fill=(190, 40, 60, 255))
    img = outline(img)
    eye = (150, 255, 170, 200)
    glow(img, (43, 28 + y), 6, eye)
    glow(img, (53, 28 + y), 6, eye)
    glow(img, (74, 27 + y + raise_), 9 if not cast else 16, (150, 255, 170, 170))
    return img


def mire_hydra(anim, t):
    """Three snake heads rising from a swamp body, dripping venom."""
    img = canvas()
    d = ImageDraw.Draw(img)
    ground_shadow(d, 48, 88, 32)
    scale, scale_dark, belly = (70, 120, 64, 255), (40, 78, 46, 255), (190, 190, 110, 255)
    mud = (70, 58, 40, 255)
    # swamp pool and body
    d.ellipse((14, 72, 82, 92), fill=mud)
    d.ellipse((22, 54, 74, 86), fill=scale)
    d.chord((22, 66, 74, 86), 0, 180, fill=scale_dark)
    d.ellipse((36, 62, 60, 80), fill=belly)
    # three necks and heads
    bite = math.sin(t * math.pi) if anim == "attack" else 0
    for i, (bx, phase) in enumerate(((30, 0.0), (48, 0.33), (66, 0.66))):
        sway = 5 * math.sin((t + phase) * math.tau)
        if anim == "walk":
            sway *= 1.6
        hx = bx + sway + (bx - 48) * 0.3
        hy = 22 + (8 if i != 1 else 0) - bite * (6 if i == 1 else 2) + 2 * math.sin((t + phase) * math.tau)
        pts = []
        for k in range(9):
            u = k / 8
            px = bx + (hx - bx) * u + 3 * math.sin(u * math.pi * 2 + phase * 6)
            py = 64 + (hy + 8 - 64) * u
            pts.append((px, py))
        d.line(pts, fill=scale, width=9, joint="curve")
        d.line([(p[0] + 2, p[1]) for p in pts], fill=scale_dark, width=3)
        # head
        d.ellipse((hx - 9, hy - 2, hx + 9, hy + 12), fill=scale)
        d.polygon([(hx - 7, hy + 8), (hx + 7, hy + 8), (hx, hy + 18 + bite * 6)], fill=scale_dark)
        d.rectangle((hx - 6, hy + 2, hx - 3, hy + 4), fill=(255, 226, 60, 255))
        d.rectangle((hx + 3, hy + 2, hx + 6, hy + 4), fill=(255, 226, 60, 255))
        d.polygon([(hx - 9, hy + 1), (hx - 14, hy - 5), (hx - 6, hy - 1)], fill=scale_dark)
        d.polygon([(hx + 9, hy + 1), (hx + 14, hy - 5), (hx + 6, hy - 1)], fill=scale_dark)
        if anim == "attack":
            d.line((hx, hy + 14, hx, hy + 20 + bite * 8), fill=(160, 255, 80, 255), width=2)
    img = outline(img, (14, 24, 14, 255))
    for k in range(3):
        glow(img, (30 + k * 18, 80), 8, (140, 230, 60, 70))
    if anim == "attack":
        glow(img, (48, 40), 16, (160, 255, 80, int(140 * bite)))
    return img


BOSSES = {
    "thorn_matriarch": thorn_matriarch,
    "glacial_colossus": glacial_colossus,
    "ossuary_king": ossuary_king,
    "mire_hydra": mire_hydra,
}


# ------------------------------------------------------------------ output
def build(boss_id, draw):
    cols = max(n for _, n, _, _ in ROWS)
    sheet = Image.new("RGBA", (S * cols, S * len(ROWS)), (0, 0, 0, 0))
    for row, (anim, count, _, _) in enumerate(ROWS):
        for i in range(count):
            if anim == "death":
                frame = death_frame(draw("idle", 0.0), i, count)
            else:
                frame = draw(anim, i / count)
            sheet.alpha_composite(frame, (i * S, row * S))
    sheet.save(os.path.join(SPRITES, f"{boss_id}.png"))
    portrait = draw("idle", 0.0)
    portrait.crop(portrait.getbbox()).save(os.path.join(PORTRAITS, f"{boss_id}.png"))
    write_frames(boss_id)


def write_frames(boss_id):
    subs, anims, n = [], [], 0
    for row, (anim, count, speed, loop) in enumerate(ROWS):
        ids = []
        for col in range(count):
            n += 1
            subs.append(
                f'[sub_resource type="AtlasTexture" id="Atlas_{n}"]\n'
                f'atlas = ExtResource("1_sheet")\n'
                f"region = Rect2({col * S}, {row * S}, {S}, {S})\n"
            )
            ids.append(f"Atlas_{n}")
        frames = ", ".join('{\n"duration": 1.0,\n"texture": SubResource("%s")\n}' % i for i in ids)
        anims.append('{\n"frames": [%s],\n"loop": %s,\n"name": &"%s",\n"speed": %.1f\n}'
                     % (frames, "true" if loop else "false", anim, speed))
    text = (
        f'[gd_resource type="SpriteFrames" load_steps={n + 2} format=3]\n\n'
        f'[ext_resource type="Texture2D" path="res://entities/bosses/sprites/{boss_id}.png" id="1_sheet"]\n\n'
        + "\n".join(subs)
        + "\n[resource]\nanimations = [" + ", ".join(anims) + "]\n"
    )
    with open(os.path.join(FRAMES, f"{boss_id}.tres"), "w", encoding="utf-8") as fh:
        fh.write(text)


def main():
    for folder in (SPRITES, FRAMES, PORTRAITS):
        os.makedirs(folder, exist_ok=True)
    for boss_id, draw in BOSSES.items():
        build(boss_id, draw)
    print("bosses written:", sorted(BOSSES))


if __name__ == "__main__":
    main()
