#!/usr/bin/env python3
"""Gives every boss a sprite that came with the project instead of drawn art.

Each boss reuses a monster sheet already in the game (the armoured golem
tank.png, the Tiny RPG orc and blood monster, the skeleton, slime,
sprites, bush mage, the hooded mage and the crowned boss), drawn bigger
(sprite_scale) and tinted (sprite_tint) for its stage. The ordinary
monsters keep their own size: only the boss data changes.

Writes:
  entities/bosses/animations/golem.tres, orc.tres, blood_monster.tres
  sprite_scale, sprite_tint and sprite_frames in entities/bosses/data/<id>.tres
  entities/bosses/portraits/<id>.png (first idle frame, tinted, for the bestiary)

Run from the repository root:  python3 tools/sprites/build_boss_frames.py
"""
import os
import re

from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
ANIMS = "res://entities/bosses/animations"
DATA = os.path.join(ROOT, "entities", "bosses", "data")
PORTRAITS = os.path.join(ROOT, "entities", "bosses", "portraits")
# How tall (in world pixels) the boss figure should look on screen.
TARGET_HEIGHT = 84.0
DIRS = ("down", "left", "right", "up")

# ------------------------------------------------------------------ sheets
# Each sheet: (res path of SpriteFrames, texture used for the portrait and
# for measuring, frame size, (column, row) of the first idle frame).
SHEETS = {
    "behemoth": (f"{ANIMS}/abyssal_behemoth.tres", "entities/bosses/sprites/abyssal_behemoth.png", 160, (0, 0)),
    "golem": (f"{ANIMS}/golem.tres", "entities/player/sprites/tank.png", 128, (0, 0)),
    "orc": (f"{ANIMS}/orc.tres", "entities/enemies/sprites/tiny_rpg/orc/idle.png", 100, (0, 0)),
    "blood_monster": (f"{ANIMS}/blood_monster.tres", "entities/enemies/sprites/tiny_rpg/blood_monster/idle.png", 100, (0, 0)),
    "crowned": (f"{ANIMS}/bossenemy.tres", "entities/bosses/sprites/boss.png", 64, (0, 0)),
    "skeleton": ("res://entities/enemies/animations/skeleton.tres", "entities/enemies/sprites/skeleton.png", 64, (0, 8)),
    "slime": ("res://entities/enemies/animations/poisonslime.tres", "entities/enemies/sprites/slime.png", 48, (0, 12)),
    "firesprite": ("res://entities/enemies/animations/firesprite.tres", "entities/enemies/sprites/firesprite.png", 128, (0, 0)),
    "electricsprite": ("res://entities/enemies/animations/electricsprite.tres", "entities/enemies/sprites/electricsprite.png", 128, (0, 0)),
    "bushmage": ("res://entities/enemies/animations/bushmage.tres", "entities/enemies/sprites/perfect bushmage.png", 150, (0, 3)),
    "mage": ("res://entities/enemies/animations/mage.tres", "entities/player/sprites/mage.png", 64, (0, 0)),
    # The sheets made by build_mob_sheets.py.
    "darkmage": ("res://entities/enemies/animations/darkmage.tres", "entities/enemies/sprites/darkmage.png", 96, (0, 0)),
    "cultleader": (f"{ANIMS}/cultleader.tres", "entities/bosses/sprites/cultleader.png", 48, (0, 0)),
    "vampirelord": (f"{ANIMS}/vampirelord.tres", "entities/bosses/sprites/vampirelord.png", 64, (0, 0)),
    "evilwizard": (f"{ANIMS}/evilwizard.tres", "entities/bosses/sprites/evilwizard.png", 250, (0, 0)),
    # Made by build_puppet_mobs.py.
    "dwarf_king": (f"{ANIMS}/dwarf_king.tres", "entities/bosses/sprites/dwarf_king.png", 160, (0, 0)),
    "orc_chief": (f"{ANIMS}/orc_chief.tres", "entities/bosses/sprites/orc_chief.png", 144, (0, 0)),
}

# The sheets made by build_front_boss_sheets.py; like the behemoth, they already
# have their size on the screen.
SHEETS |= {name: (f"{ANIMS}/{name}.tres", f"entities/bosses/sprites/{name}.png", 192, (0, 0))
           for name in ("teal_king", "violet_lord", "ice_angel", "crimson_demon", "ice_king")}
OWN_SIZE = ("behemoth", "teal_king", "violet_lord", "ice_angel", "crimson_demon", "ice_king")

# boss id -> (sheet, tint)
BOSSES = {
    "abyssal_behemoth": ("behemoth", "#FFFFFF"),
    "armored_crab": ("crowned", "#7DB4FF"),
    "ash_phoenix": ("firesprite", "#FFFFFF"),
    "awakened_statue": ("golem", "#D6CFC0"),
    "bell_gargoyle": ("crimson_demon", "#FFFFFF"),
    "crimson_archmage": ("darkmage", "#FFFFFF"),
    "crowned_beholder": ("crowned", "#FFFFFF"),
    "crystal_spider": ("electricsprite", "#F0B0FF"),
    "flesh_warlock": ("evilwizard", "#FFFFFF"),
    "dwarf_king": ("dwarf_king", "#FFFFFF"),
    "orc_chief": ("orc_chief", "#FFFFFF"),
    "dune_scarab": ("blood_monster", "#F2CF7A"),
    "glacial_colossus": ("ice_king", "#FFFFFF"),
    "magma_smith": ("orc", "#FF9A5C"),
    "mire_hydra": ("slime", "#7FB04A"),
    "ore_golem": ("golem", "#C9935E"),
    "ossuary_king": ("violet_lord", "#FFFFFF"),
    "profane_archbishop": ("teal_king", "#FFFFFF"),
    "spectral_abbess": ("mage", "#D8F6FFCC"),
    "spore_queen": ("bushmage", "#F09CFF"),
    "stained_glass_knight": ("ice_angel", "#FFFFFF"),
    "storm_griffin": ("electricsprite", "#FFFFFF"),
    "temple_prophet": ("cultleader", "#FFFFFF"),
    "vampire_lord": ("vampirelord", "#FFFFFF"),
    "thorn_matriarch": ("bushmage", "#FFFFFF"),
}


# ------------------------------------------------------------------ frames
def strip_frames(path, anims, frame):
    """anims: [(name, res texture, frame count, loop, speed)] laid out in one
    row each (Tiny RPG strips)."""
    textures = {}
    subs, out = [], []
    n = 0
    for name, tex, count, loop, speed in anims:
        textures.setdefault(tex, f"{len(textures) + 1}_tex")
        ids = []
        for col in range(count):
            n += 1
            subs.append(
                f'[sub_resource type="AtlasTexture" id="Atlas_{n}"]\n'
                f'atlas = ExtResource("{textures[tex]}")\n'
                f"region = Rect2({col * frame}, 0, {frame}, {frame})\n"
            )
            ids.append(f"Atlas_{n}")
        out.append(anim_entry(name, ids, loop, speed))
    write(path, textures, subs, out, n)


def grid_frames(path, tex, frame, layout):
    """layout: {anim: ({dir: row}, count, loop, speed)} on one sheet."""
    textures = {tex: "1_tex"}
    subs, out = [], []
    n = 0
    for anim, (rows, count, loop, speed) in layout.items():
        for direction in DIRS:
            ids = []
            for col in range(count):
                n += 1
                subs.append(
                    f'[sub_resource type="AtlasTexture" id="Atlas_{n}"]\n'
                    f'atlas = ExtResource("1_tex")\n'
                    f"region = Rect2({col * frame}, {rows[direction] * frame}, {frame}, {frame})\n"
                )
                ids.append(f"Atlas_{n}")
            out.append(anim_entry(anim + direction, ids, loop, speed))
    write(path, textures, subs, out, n)


def row_frames(path, tex, frame, anims):
    """anims: [(name, frame count, loop, speed)], one row each on one sheet."""
    subs, out = [], []
    n = 0
    for row, (name, count, loop, speed) in enumerate(anims):
        ids = []
        for col in range(count):
            n += 1
            subs.append(
                f'[sub_resource type="AtlasTexture" id="Atlas_{n}"]\n'
                f'atlas = ExtResource("1_tex")\n'
                f"region = Rect2({col * frame}, {row * frame}, {frame}, {frame})\n"
            )
            ids.append(f"Atlas_{n}")
        out.append(anim_entry(name, ids, loop, speed))
    write(path, {tex: "1_tex"}, subs, out, n)


def anim_entry(name, ids, loop, speed):
    frames = ", ".join('{\n"duration": 1.0,\n"texture": SubResource("%s")\n}' % i for i in ids)
    return '{\n"frames": [%s],\n"loop": %s,\n"name": &"%s",\n"speed": %.1f\n}' % (
        frames, "true" if loop else "false", name, speed)


def write(res_path, textures, subs, anims, n):
    head = f'[gd_resource type="SpriteFrames" load_steps={len(textures) + n + 1} format=3]\n\n'
    ext = "".join(f'[ext_resource type="Texture2D" path="{p}" id="{i}"]\n' for p, i in textures.items())
    body = "\n".join(subs)
    res = "[resource]\nanimations = [" + ", ".join(anims) + "]\n"
    with open(os.path.join(ROOT, res_path.replace("res://", "")), "w", encoding="utf-8") as fh:
        fh.write(head + ext + "\n" + body + "\n" + res)


def build_frames():
    # tank.png: 128 px frames; rows go down, right, left, up.
    grid_frames(SHEETS["golem"][0], "res://entities/player/sprites/tank.png", 128, {
        "idle": ({"down": 0, "right": 1, "left": 2, "up": 3}, 6, True, 6.0),
        "walk": ({"down": 4, "right": 5, "left": 6, "up": 7}, 10, True, 10.0),
        "death": ({"down": 13, "right": 14, "left": 15, "up": 16}, 6, False, 8.0),
    })
    # The sheet made by build_behemoth_sheet.py: rows go down, left, right, up.
    grid_frames(SHEETS["behemoth"][0], "res://entities/bosses/sprites/abyssal_behemoth.png", 160, {
        "idle": ({"down": 0, "left": 1, "right": 2, "up": 3}, 4, True, 5.0),
        "walk": ({"down": 4, "left": 5, "right": 6, "up": 7}, 4, True, 7.0),
        "attack": ({"down": 8, "left": 9, "right": 10, "up": 11}, 7, True, 12.0),
        "death": ({"down": 12, "left": 12, "right": 12, "up": 12}, 6, False, 7.0),
    })
    for name in ("orc", "blood_monster"):
        folder = f"res://entities/enemies/sprites/tiny_rpg/{name}"
        counts = {f: Image.open(os.path.join(ROOT, "entities/enemies/sprites/tiny_rpg", name, f + ".png")).width // 100
                  for f in ("idle", "walk", "attack01", "death")}
        strip_frames(SHEETS[name][0], [
            ("idle", f"{folder}/idle.png", counts["idle"], True, 6.0),
            ("walk", f"{folder}/walk.png", counts["walk"], True, 9.0),
            ("attack", f"{folder}/attack01.png", counts["attack01"], True, 10.0),
            ("death", f"{folder}/death.png", counts["death"], False, 7.0),
        ], 100)


# ------------------------------------------------------------------ data
def first_frame(sheet):
    _, tex, frame, (col, row) = SHEETS[sheet]
    img = Image.open(os.path.join(ROOT, tex)).convert("RGBA")
    return img.crop((col * frame, row * frame, col * frame + frame, row * frame + frame))


def tinted(img, colour):
    colour = colour.lstrip("#")
    r, g, b = (int(colour[i:i + 2], 16) for i in (0, 2, 4))
    a = int(colour[6:8], 16) if len(colour) == 8 else 255
    px = img.load()
    out = img.copy()
    po = out.load()
    for y in range(img.height):
        for x in range(img.width):
            pr, pg, pb, pa = px[x, y]
            po[x, y] = (pr * r // 255, pg * g // 255, pb * b // 255, pa * a // 255)
    return out


def godot_colour(colour):
    colour = colour.lstrip("#")
    vals = [int(colour[i:i + 2], 16) / 255 for i in range(0, len(colour), 2)]
    if len(vals) == 3:
        vals.append(1.0)
    return "Color(%s)" % ", ".join(f"{v:.4g}" for v in vals)


def update_data(boss_id, sheet, colour):
    path = os.path.join(DATA, boss_id + ".tres")
    text = open(path, encoding="utf-8").read()
    frame = first_frame(sheet)
    box = frame.getbbox()
    height = box[3] - box[1]
    scale = 1.0 if sheet in OWN_SIZE else round(min(max(TARGET_HEIGHT / height, 1.2), 4.0) * 20) / 20
    text = re.sub(r'(\[ext_resource type="SpriteFrames" path=")[^"]+(")', r"\g<1>" + SHEETS[sheet][0] + r"\2", text)
    text = re.sub(r"sprite_tint = Color\([^)]*\)\n", "", text)
    text = re.sub(r"sprite_scale = [\d.]+\n",
                  f"sprite_scale = {scale:g}\nsprite_tint = {godot_colour(colour)}\n", text)
    open(path, "w", encoding="utf-8").write(text)
    if "portraits/" in text:
        tinted(frame.crop(box), colour).save(os.path.join(PORTRAITS, boss_id + ".png"))
    return scale


def main():
    build_frames()
    for boss_id, (sheet, colour) in BOSSES.items():
        scale = update_data(boss_id, sheet, colour)
        print(f"{boss_id:22s} {sheet:15s} scale {scale:g}")


if __name__ == "__main__":
    main()
