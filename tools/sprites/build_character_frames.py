#!/usr/bin/env python3
"""Builds 4-direction SpriteFrames for every vocation and town NPC.

Source sheets are 64x64 character sheets in entities/player/sprites/.
Every vocation uses a sheet that came with the project (see
licenses/elusion/assetlicense.md): the knight is warrior.png, the paladin
the green archer (entities/enemies/sprites/busharcher.png), the sorcerer
mage.png and the druid the haloed healer 2.png. The town NPCs are palette
swaps of warrior.png and mage.png.

Run:  python3 tools/sprites/build_character_frames.py
"""
import colorsys
import os

from PIL import Image

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
ART = os.path.join(ROOT, "entities", "player", "sprites")
OUT_FRAMES = os.path.join(ROOT, "entities", "player", "animations")
OUT_NPC = os.path.join(ROOT, "entities", "npcs", "animations")
F = 64
DIRS = ("down", "left", "right", "up")

# ------------------------------------------------------------------ layouts
# (row per direction, frame count) for each animation, per sheet family.
WARRIOR = {  # warrior.png (+ warrior3.png as "fx" for death and hit)
    "idle": ("main", {"down": 0, "left": 1, "right": 2, "up": 3}, 6),
    "attack": ("main", {"down": 5, "left": 6, "right": 7, "up": 8}, 7),
    "walk": ("main", {"down": 10, "left": 11, "right": 12, "up": 13}, 6),
    "death": ("fx", {"down": 0, "left": 1, "right": 2, "up": 3}, 9),
    "hitflash": ("fx", {"down": 5, "left": 6, "right": 7, "up": 8}, 3),
}
MAGE = {
    "idle": ("main", {"down": 0, "right": 4, "left": 8, "up": 12}, 6),
    "walk": ("main", {"down": 1, "right": 5, "left": 9, "up": 13}, 6),
    "death": ("main", {"down": 2, "right": 6, "left": 10, "up": 14}, 9),
    "hitflash": ("main", {"down": 16, "right": 17, "left": 18, "up": 19}, 3),
    "attack": ("main", {"down": 21, "right": 22, "left": 23, "up": 24}, 6),
}
HEALER = {
    "idle": ("main", {"down": 0, "right": 5, "left": 10, "up": 15}, 8),
    "walk": ("main", {"down": 1, "right": 6, "left": 11, "up": 16}, 6),
    "hitflash": ("main", {"down": 2, "right": 7, "left": 12, "up": 17}, 3),
    "death": ("main", {"down": 3, "right": 8, "left": 13, "up": 18}, 7),
    # The sheet has no attack rows: the druid casts holding the staff pose.
    "attack": ("main", {"down": 0, "right": 5, "left": 10, "up": 15}, 8),
}
BUSHARCHER = {  # entities/enemies/sprites/busharcher.png (no hit or death rows)
    "idle": ("main", {"down": 0, "right": 1, "left": 2, "up": 3}, 6),
    "walk": ("main", {"down": 5, "right": 6, "left": 7, "up": 8}, 6),
    "attack": ("main", {"down": 10, "right": 11, "left": 12, "up": 13}, 9),
}
SPEED = {"idle": 6.0, "walk": 10.0, "attack": 14.0, "hitflash": 14.0, "death": 10.0}
LOOP = {"idle": True, "walk": True, "attack": False, "hitflash": False, "death": False}


# ------------------------------------------------------------------ recolour
def hsv_recolour(img, rules):
    """rules: list of (hue_lo, hue_hi, sat_min, fn(h,s,v)->(h,s,v)).
    The first rule that matches a pixel wins; others stay as they are."""
    img = img.convert("RGBA")
    px = img.load()
    cache = {}
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            key = (r, g, b)
            if key not in cache:
                h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
                hd = h * 360
                out = key
                for lo, hi, smin, fn in rules:
                    inside = lo <= hd <= hi if lo <= hi else (hd >= lo or hd <= hi)
                    if inside and s >= smin and v > 0.04:
                        nh, ns, nv = fn(hd, s, v)
                        rr, gg, bb = colorsys.hsv_to_rgb((nh % 360) / 360, min(max(ns, 0), 1), min(max(nv, 0), 1))
                        out = (round(rr * 255), round(gg * 255), round(bb * 255))
                        break
                cache[key] = out
            px[x, y] = cache[key] + (a,)
    return img


def to(h_new, s_mul=1.0, v_mul=1.0, s_add=0.0, v_add=0.0):
    return lambda h, s, v: (h_new, s * s_mul + s_add, v * v_mul + v_add)


# warrior.png: dark plum armour (h 280-345, low sat), red cloth (h 350-8),
# copper hair (h 12-20) and skin (h 22-32).
WARRIOR_ARMOUR = (270, 350, 0.05)
WARRIOR_RED = (350, 8, 0.45)
WARRIOR_HAIR = (10, 20, 0.5)

SMITH = [  # leather apron, dark hair, green cloth
    (*WARRIOR_ARMOUR, to(28, 1.6, 1.15, 0.12)),
    (*WARRIOR_RED, to(120, 0.6, 0.85)),
    (*WARRIOR_HAIR, to(24, 0.7, 0.45)),
]
GUARD = [  # steel armour, crimson tabard kept, black hair
    (*WARRIOR_ARMOUR, to(205, 0.5, 1.3, 0.0, 0.05)),
    (*WARRIOR_HAIR, to(30, 0.4, 0.35)),
]
# mage.png: beige robe (h 30-55), purple cloth (h 255-290), cyan orb (h 170-200)
MERCHANT = [
    (255, 295, 0.2, to(8, 0.85, 1.6)),
    (28, 58, 0.02, to(32, 1.0, 0.95, 0.12)),
    (165, 205, 0.2, to(45, 1.0, 1.0)),
]
BANKER = [
    (255, 295, 0.2, to(222, 0.9, 1.5)),
    (28, 58, 0.02, to(46, 1.0, 1.0, 0.25)),
    (165, 205, 0.2, to(48, 1.0, 1.0)),
]
HUNTER = [  # dark pine leather, wine-red cloth, dark hair
    (*WARRIOR_ARMOUR, to(150, 1.2, 0.8, 0.1)),
    (*WARRIOR_RED, to(345, 0.9, 0.75)),
    (*WARRIOR_HAIR, to(26, 0.6, 0.5)),
]
TRAVELER = [  # dusty brown cloak, teal scarf, grey hair
    (*WARRIOR_ARMOUR, to(32, 1.1, 1.25, 0.1)),
    (*WARRIOR_RED, to(178, 0.8, 0.95)),
    (*WARRIOR_HAIR, to(30, 0.1, 1.4)),
]
PRIEST = [  # white robe with gold trim
    (255, 295, 0.2, to(46, 0.9, 1.5)),
    (28, 58, 0.02, to(40, 0.25, 1.35, 0.0, 0.1)),
    (165, 205, 0.2, to(52, 1.0, 1.2)),
]
ALCHEMIST = [  # teal robe, green flasks
    (255, 295, 0.2, to(168, 0.9, 1.3)),
    (28, 58, 0.02, to(170, 0.6, 0.75, 0.1)),
    (165, 205, 0.2, to(115, 1.0, 1.1)),
]


def recoloured(src, name, rules, folder="entities/player/sprites"):
    out = hsv_recolour(Image.open(os.path.join(ART, src)), rules)
    os.makedirs(os.path.join(ROOT, folder), exist_ok=True)
    out.save(os.path.join(ROOT, folder, name))
    return f"res://{folder}/{name}"


# ------------------------------------------------------------------ .tres
def write_frames(path, textures, layout):
    """textures: {"main": res_path, "fx": res_path}"""
    ext_ids = {k: f"{i + 1}_tex" for i, k in enumerate(textures)}
    subs, anims = [], []
    n = 0
    for anim in ("idle", "walk", "attack", "hitflash", "death"):
        if anim not in layout:
            continue
        tex_key, rows, count = layout[anim]
        for direction in DIRS:
            ids = []
            for col in range(count):
                n += 1
                sid = f"Atlas_{n}"
                subs.append(
                    f'[sub_resource type="AtlasTexture" id="{sid}"]\n'
                    f'atlas = ExtResource("{ext_ids[tex_key]}")\n'
                    f"region = Rect2({col * F}, {rows[direction] * F}, {F}, {F})\n"
                )
                ids.append(sid)
            frames = ", ".join('{\n"duration": 1.0,\n"texture": SubResource("%s")\n}' % i for i in ids)
            anims.append(
                '{\n"frames": [%s],\n"loop": %s,\n"name": &"%s%s",\n"speed": %.1f\n}'
                % (frames, "true" if LOOP[anim] else "false", anim, direction, SPEED[anim])
            )
    head = f'[gd_resource type="SpriteFrames" load_steps={len(textures) + n + 1} format=3]\n\n'
    ext = "".join(f'[ext_resource type="Texture2D" path="{p}" id="{ext_ids[k]}"]\n' for k, p in textures.items())
    body = "\n".join(subs)
    res = "[resource]\nanimations = [" + ", ".join(anims) + "]\n"
    with open(path, "w", encoding="utf-8") as fh:
        fh.write(head + ext + "\n" + body + "\n" + res)


def portrait(res_path, row, name):
    """First idle-down frame, trimmed, for dialog boxes."""
    sheet = Image.open(os.path.join(ROOT, res_path.replace("res://", ""))).convert("RGBA")
    frame = sheet.crop((0, row * F, F, row * F + F))
    frame = frame.crop(frame.getbbox())
    frame.save(os.path.join(ROOT, "entities", "npcs", "portraits", f"npc_{name}.png"))


def main():
    os.makedirs(OUT_FRAMES, exist_ok=True)
    os.makedirs(OUT_NPC, exist_ok=True)
    warrior = "res://entities/player/sprites/warrior.png"
    warrior_fx = "res://entities/player/sprites/warrior3.png"
    mage = "res://entities/player/sprites/mage.png"
    healer = "res://entities/player/sprites/2.png"

    archer = "res://entities/enemies/sprites/busharcher.png"
    vocations = {
        "knight": ({"main": warrior, "fx": warrior_fx}, WARRIOR),
        "paladin": ({"main": archer}, BUSHARCHER),
        "sorcerer": ({"main": mage}, MAGE),
        "druid": ({"main": healer}, HEALER),
    }
    for name, (tex, layout) in vocations.items():
        write_frames(os.path.join(OUT_FRAMES, f"{name}.tres"), tex, layout)

    smith = recoloured("warrior.png", "smith.png", SMITH, "entities/npcs/animations")
    smith_fx = recoloured("warrior3.png", "smith_fx.png", SMITH, "entities/npcs/animations")
    guard = recoloured("warrior.png", "guard.png", GUARD, "entities/npcs/animations")
    guard_fx = recoloured("warrior3.png", "guard_fx.png", GUARD, "entities/npcs/animations")
    merchant = recoloured("mage.png", "merchant.png", MERCHANT, "entities/npcs/animations")
    banker = recoloured("mage.png", "banker.png", BANKER, "entities/npcs/animations")
    hunter = recoloured("warrior.png", "hunter.png", HUNTER, "entities/npcs/animations")
    hunter_fx = recoloured("warrior3.png", "hunter_fx.png", HUNTER, "entities/npcs/animations")
    traveler = recoloured("warrior.png", "traveler.png", TRAVELER, "entities/npcs/animations")
    traveler_fx = recoloured("warrior3.png", "traveler_fx.png", TRAVELER, "entities/npcs/animations")
    priest = recoloured("mage.png", "priest.png", PRIEST, "entities/npcs/animations")
    alchemist = recoloured("mage.png", "alchemist.png", ALCHEMIST, "entities/npcs/animations")
    npcs = {
        "merchant": ({"main": merchant}, MAGE, 0),
        "smith": ({"main": smith, "fx": smith_fx}, WARRIOR, 10),
        "banker": ({"main": banker}, MAGE, 0),
        "mage": ({"main": mage}, MAGE, 0),
        "quest": ({"main": healer}, HEALER, 0),
        "guard": ({"main": guard, "fx": guard_fx}, WARRIOR, 0),
        "hunter": ({"main": hunter, "fx": hunter_fx}, WARRIOR, 0),
        "traveler": ({"main": traveler, "fx": traveler_fx}, WARRIOR, 0),
        "priest": ({"main": priest}, MAGE, 0),
        "alchemist": ({"main": alchemist}, MAGE, 0),
    }
    for name, (tex, layout, face_row) in npcs.items():
        write_frames(os.path.join(OUT_NPC, f"{name}.tres"), tex, layout)
        portrait(tex["main"], face_row, name)
    print("frames written:", sorted(vocations), sorted(npcs))


if __name__ == "__main__":
    main()
