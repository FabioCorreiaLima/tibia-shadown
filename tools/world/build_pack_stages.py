#!/usr/bin/env python3
"""Builds four stages from the CraftPix packs Fabio sent.

  Bosque das Ruínas    forest objects + top-down ruins
  Templo em Ruínas     ruined temple
  Terra dos Mortos     undead tileset
  Terra Amaldiçoada    cursed land

It writes, for ChurchStage (world/stages/church/church_stage.gd):
  world/stages/wild/art/<id>.png        the floor, painted with the packs' tiles
  world/stages/wild/layouts/<id>.json   props, and walls where water or stone blocks
  world/prefabs/props/<name>.tscn       every object used, still or animated
The packs themselves stay out of the repository.

Usage: python3 tools/world/build_pack_stages.py <unpacked zips dir>
"""
import glob
import json
import math
import os
import random
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "sprites"))
from build_behemoth_sheet import parts  # noqa: E402
import build_prefabs as prefabs  # noqa: E402
from build_wild_stages import COLS, H, LAYOUTS, ORIGIN, ROOT, ROWS, T, W  # noqa: E402

ART = os.path.join(ROOT, "world", "stages", "wild", "art")
PACKS = {"undead": "e3c06921*", "cursed": "dbee3dd0*", "temple": "985e5b7d*", "ruins": "83c7468d*", "forest": "f413a55a*"}
ZIPS = ""
# Where the player stands at the start, on the map: main.tscn puts them at (313, 175).
SPAWN = (313 - ORIGIN[0], 175 - ORIGIN[1])

GREEN, GOLD, BLUE, RED = (0.45, 1.0, 0.6), (1.0, 0.72, 0.32), (0.5, 0.85, 1.0), (1.0, 0.35, 0.3)


def pack(name, path, folder="PNG"):
    """An image of a pack. Its Tiled_files folder has the same names with the
    tiles in other places; the tile positions below are from there."""
    found = [f for f in glob.glob(os.path.join(ZIPS, PACKS[name], folder, path)) if "__MACOSX" not in f]
    assert len(found) == 1, (name, path, found)
    return Image.open(found[0]).convert("RGBA")


# name -> (pack, file, solid share of the width or 0, options)
#   box: the part of a sheet; frames, step: an animation's frames and distance
#   light: (colour, height as a share); sway
UNDEAD, CURSED = "Objects_separately/", "Objects_separetely/"
PROPS = {
    # undead land
    "undead_throne": ("undead", "Animation5.png", .7, {"box": (0, 0, 96, 112), "frames": 6, "step": (96, 0), "light": (GREEN, .55)}),
    "undead_shrine": ("undead", "Animation4.png", .7, {"box": (0, 0, 80, 112), "frames": 6, "step": (80, 0), "light": (GREEN, .4)}),
    "undead_idol": ("undead", "Animation6.png", .6, {"box": (0, 0, 48, 80), "frames": 6, "step": (48, 0), "light": (GREEN, .35)}),
    "undead_tree": ("undead", "Animation1.png", .35, {"box": (0, 0, 96, 128), "frames": 6, "step": (96, 0)}),
    "undead_lich": ("undead", UNDEAD + "Lich_shadow1.png", .55, {}),
    "undead_skulls": ("undead", UNDEAD + "Pile_sculls_shadow1.png", .7, {}),
    "undead_ribs": ("undead", UNDEAD + "Bones_shadow1_10.png", .4, {}),
    "undead_ram_skull": ("undead", UNDEAD + "Bones_shadow1_12.png", .7, {}),
    "undead_dragon_skull": ("undead", UNDEAD + "Bones_shadow1_6.png", .7, {}),
    "undead_bones": ("undead", UNDEAD + "Bones_shadow1_7.png", 0, {}),
    "undead_arm": ("undead", UNDEAD + "Dead_arm_shadow1_1.png", .3, {}),
    "undead_hand_blue": ("undead", UNDEAD + "Dead_arm_shadow1_2.png", .4, {}),
    "undead_hand_green": ("undead", UNDEAD + "Dead_arm_shadow1_3.png", .4, {}),
    "undead_white_tree": ("undead", UNDEAD + "Dead_tree_shadow1_1.png", .3, {"sway": .012}),
    "undead_white_tree_b": ("undead", UNDEAD + "Dead_tree_shadow1_2.png", .3, {"sway": .012}),
    "undead_crystal": ("undead", UNDEAD + "Crystal_shadow1_1.png", .6, {"light": (GREEN, .5)}),
    "undead_crystal_b": ("undead", UNDEAD + "Crystal_shadow1_2.png", .6, {"light": (GREEN, .5)}),
    "undead_grave": ("undead", UNDEAD + "Grave_shadow1_1.png", .8, {}),
    "undead_grave_b": ("undead", UNDEAD + "Grave_shadow1_4.png", .8, {}),
    "undead_grave_c": ("undead", UNDEAD + "Grave_shadow1_8.png", .8, {}),
    "undead_ruin": ("undead", UNDEAD + "Ruin_shadow1_1.png", .8, {}),
    "undead_ruin_arch": ("undead", UNDEAD + "Ruin_shadow1_2.png", .9, {}),
    "undead_ruin_c": ("undead", UNDEAD + "Ruin_shadow1_3.png", .8, {}),
    "undead_rock": ("undead", UNDEAD + "Rock_shadow1_1.png", .85, {}),
    "undead_rock_b": ("undead", UNDEAD + "Rock_shadow1_2.png", .85, {}),
    "undead_thorns": ("undead", UNDEAD + "Thorn_plant_shadow1_1.png", 0, {}),
    "undead_plant": ("undead", UNDEAD + "Plant_shadow1_1.png", 0, {"sway": .03}),
    "undead_hill": ("undead", "Ground_rocks.png", .8, {"box": (0, 0, 80, 106)}),
    "undead_hill_b": ("undead", "Ground_rocks.png", .8, {"box": (0, 112, 80, 218)}),
    # cursed land
    "cursed_eye": ("cursed", CURSED + "Bones_shadow1_1.png", .4, {"light": (RED, .6)}),
    "cursed_eye_plant": ("cursed", CURSED + "Eye_plant_shadow1_1.png", .4, {"sway": .04}),
    "cursed_eye_plant_b": ("cursed", CURSED + "Eye_plant_shadow1_2.png", .4, {"sway": .04}),
    "cursed_fetus": ("cursed", CURSED + "Fetus_shadow1_1.png", .6, {"light": (GREEN, .4)}),
    "cursed_fetus_b": ("cursed", CURSED + "Fetus_shadow1_2.png", .6, {"light": (GREEN, .4)}),
    "cursed_jaws": ("cursed", CURSED + "Jaws_plant_shadow1_1.png", .3, {"sway": .02}),
    "cursed_jaws_b": ("cursed", CURSED + "Jaws_plant_shadow1_2.png", .3, {"sway": .025}),
    "cursed_many_eyes": ("cursed", CURSED + "Many_eyes_plant_shadow1_1.png", .3, {"sway": .025}),
    "cursed_meat_flower": ("cursed", CURSED + "Meat_flower_shadow1_1.png", .7, {}),
    "cursed_meat_flower_b": ("cursed", CURSED + "Meat_flower_shadow1_2.png", .7, {}),
    "cursed_pustules": ("cursed", CURSED + "Pustules_shadow1_1.png", 0, {}),
    "cursed_rock": ("cursed", CURSED + "Rock1_shadow1_1.png", .8, {}),
    "cursed_rock_b": ("cursed", CURSED + "Rock1_shadow1_2.png", .8, {}),
    "cursed_rock_spiked": ("cursed", CURSED + "Rock3_shadow1_2.png", .7, {}),
    "cursed_rock_eyes": ("cursed", CURSED + "Rock_eyes_shadow1_1.png", .8, {}),
    "cursed_ruin": ("cursed", CURSED + "Ruins_shadow1_3.png", .8, {}),
    "cursed_spikes": ("cursed", CURSED + "Spike_plant_shadow1_1.png", .2, {"sway": .012}),
    "cursed_spikes_b": ("cursed", CURSED + "Spike_plant_shadow1_2.png", .3, {"sway": .02}),
    "cursed_tentacles": ("cursed", CURSED + "Tentacle_plant_shadow1_1.png", .4, {"sway": .03}),
    "cursed_tentacles_b": ("cursed", CURSED + "Tentacle_plant_shadow1_2.png", .4, {"sway": .03}),
    "cursed_veins": ("cursed", CURSED + "Veins_shadow1_2.png", .2, {}),
    "cursed_veins_b": ("cursed", CURSED + "Veins_shadow1_3.png", .2, {}),
    "cursed_bones": ("cursed", CURSED + "Bones_shadow1_2.png", 0, {}),
    "cursed_hill": ("cursed", "Ground.png", .75, {"box": (10, 0, 104, 126)}),
    # forest of ruins
    "forest_mega_tree": ("forest", "Assets/Mega_tree1.png", .3, {"light": (GOLD, .4)}),
    "forest_old_tree": ("forest", "Assets/Mega_tree2.png", .7, {"sway": .01}),
    "forest_curved": ("forest", "Assets/Curved_tree1.png", .4, {"sway": .015}),
    "forest_curved_b": ("forest", "Assets/Curved_tree2.png", .4, {"sway": .015}),
    "forest_ent": ("forest", "Assets/Ent_man.png", .5, {"sway": .012}),
    "forest_ent_b": ("forest", "Assets/Ent_woman.png", .5, {"sway": .012}),
    "forest_lights": ("forest", "Assets/Light_balls_tree1.png", .3, {"light": (GOLD, .55)}),
    "forest_luminous": ("forest", "Assets/Luminous_tree1.png", .35, {"light": (GOLD, .5)}),
    "forest_luminous_b": ("forest", "Assets/Luminous_tree2.png", .35, {"sway": .012}),
    "forest_swirl": ("forest", "Assets/Swirling tree1.png", .4, {"sway": .02}),
    "forest_willow": ("forest", "Assets/Willow1.png", .4, {"sway": .02}),
    "forest_willow_b": ("forest", "Assets/Willow2.png", .4, {"sway": .02}),
    "forest_blue_tree": ("forest", "Assets/Blue-green_balls_tree1.png", .4, {"sway": .018}),
    "forest_gazebo": ("forest", "Assets/Living gazebo1.png", .8, {"light": (BLUE, .5)}),
    "forest_idol_deer": ("forest", "Assets/Tree_idol_deer.png", .6, {"light": (BLUE, .12)}),
    "forest_idol_dragon": ("forest", "Assets/Tree_idol_dragon.png", .55, {"light": (BLUE, .4)}),
    "forest_idol_wolf": ("forest", "Assets/Tree_idol_wolf.png", .6, {"light": (BLUE, .15)}),
    "forest_mushrooms": ("forest", "Assets/White-red_mushroom1.png", .4, {}),
    "forest_mushroom_big": ("forest", "Assets/Beige_green_mushroom1.png", .25, {}),
    "forest_chanterelles": ("forest", "Assets/Chanterelles1.png", 0, {}),
    "ruins_white": ("ruins", "Assets_texture_shadow/White_ruins1.png", .8, {}),
    "ruins_white_arch": ("ruins", "Assets_texture_shadow/White_ruins2.png", .85, {}),
    "ruins_white_c": ("ruins", "Assets_texture_shadow/White_ruins3.png", .8, {}),
    "ruins_white_d": ("ruins", "Assets_texture_shadow/White_ruins4.png", .7, {}),
    "ruins_tower": ("ruins", "Assets_texture_shadow/Brown_ruins1.png", .7, {}),
    "ruins_stairs": ("ruins", "Assets_texture_shadow/Brown_ruins2.png", .8, {}),
    "ruins_column": ("ruins", "Assets_texture_shadow/Brown_ruins3.png", .7, {}),
    "ruins_circle": ("ruins", "Assets_texture_shadow/Brown-gray_ruins1.png", .8, {}),
    "ruins_stone_arch": ("ruins", "Assets_texture_shadow/Brown-gray_ruins3.png", .8, {}),
    "ruins_overgrown": ("ruins", "Assets_texture_shadow/Yellow_ruins2.png", .75, {}),
    "ruins_totem": ("ruins", "Assets_texture_shadow/Yellow_ruins3.png", .6, {}),
    "ruins_blue_tree": ("ruins", "Assets_texture_shadow/Blue-gray_ruins1.png", .7, {}),
    # temple
    "temple_gargoyle": ("temple", "Objects_interior.png", .55, {"box": (0, 0, 120, 94)}),
    "temple_statue": ("temple", "Exterior_objects.png", .85, {"box": (0, 352, 60, 458)}),
    "temple_statue_b": ("temple", "Exterior_objects.png", .85, {"box": (64, 352, 124, 458)}),
    "temple_altar": ("temple", "Objects_interior.png", .9, {"box": (178, 100, 226, 146)}),
    "temple_banner": ("temple", "Objects_interior.png", 0, {"box": (0, 98, 20, 146), "sway": .05}),
    "temple_jars": ("temple", "Objects_interior.png", .8, {"box": (254, 0, 284, 26)}),
    "temple_jar": ("temple", "Objects_interior.png", .8, {"box": (316, 64, 344, 88)}),
    "temple_rubble": ("temple", "Objects_interior.png", .8, {"box": (72, 162, 112, 194)}),
    "temple_bones": ("temple", "Objects_interior.png", 0, {"box": (170, 192, 206, 214)}),
    "temple_gold": ("temple", "Objects_interior.png", 0, {"box": (352, 134, 384, 154)}),
    "temple_chest": ("temple", "Objects_interior.png", .9, {"box": (350, 190, 384, 216)}),
    "temple_column": ("temple", "Exterior_objects.png", .8, {"box": (232, 220, 252, 256)}),
    "temple_column_b": ("temple", "Exterior_objects.png", .8, {"box": (260, 220, 284, 256)}),
    "temple_fire": ("temple", "Fire_animation.png", .4, {"box": (0, 0, 28, 40), "frames": 6, "step": (0, 80), "light": (GOLD, .5)}),
    "temple_torch": ("temple", "Fire_animation.png", 0, {"box": (98, 44, 128, 82), "frames": 6, "step": (0, 80), "light": (GOLD, .5)}),
}


def build_prop(name):
    source, path, share, opt = PROPS[name]
    img = pack(source, path)
    box = opt.get("box", (0, 0, img.width, img.height))
    frames = opt.get("frames", 1)
    sx, sy = opt.get("step", (0, 0))
    cut = [img.crop((box[0] + i * sx, box[1] + i * sy, box[2] + i * sx, box[3] + i * sy)) for i in range(frames)]
    # A sheet's neighbours can poke into the box: keep what belongs to the object.
    if "box" in opt and frames == 1:
        a = np.array(cut[0])
        pieces = parts(a[..., 3] > 0, 1)
        biggest = max(int(p.sum()) for p in pieces)
        for p in pieces:
            ys, xs = np.nonzero(p)
            touches = xs.min() == 0 or ys.min() == 0 or xs.max() == a.shape[1] - 1 or ys.max() == a.shape[0] - 1
            if p.sum() < biggest * .3 and touches:
                a[p] = 0
        cut = [Image.fromarray(a)]
    bounds = [f.getbbox() for f in cut]
    x0, y0 = min(b[0] for b in bounds), min(b[1] for b in bounds)
    x1, y1 = max(b[2] for b in bounds), max(b[3] for b in bounds)
    w, h = x1 - x0, y1 - y0
    strip = Image.new("RGBA", (w * frames, h))
    for i, f in enumerate(cut):
        strip.paste(f.crop((x0, y0, x1, y1)), (i * w, 0))
    strip.save(os.path.join(prefabs.ART, name + ".png"), optimize=True)
    # The art has some ground under the object: the footprint starts above it.
    foot = (max(8, round(w * share)), max(8, min(22, round(h * .2))), min(6, round(h * .08))) if share else None
    if "light" in opt:
        colour, at = opt["light"]
        prefabs.LIGHTS[name] = (colour, at, colour == GOLD and "temple" in name)
    if "sway" in opt:
        prefabs.SWAY[name] = opt["sway"]
    info = prefabs.write_scene(name, w, h, foot, frames)
    info["source"] = "CraftPix"
    return info


# ----------------------------------------------------------------- painting
class Floor:
    def __init__(self, seed, width=W, height=H):
        self.rng = random.Random(seed)
        self.np = np.random.default_rng(seed)
        self.width, self.height = width, height
        self.px = np.zeros((height, width, 3), np.uint8)
        self.ys, self.xs = np.mgrid[0:height, 0:width]

    def noise(self, size, octaves=3):
        """Smooth noise from -1 to 1 with blotches about this many pixels wide."""
        wide, high = self.width, self.height
        total, weight = np.zeros((high, wide)), 0.0
        for o in range(octaves):
            step = max(2, size >> o)
            coarse = self.np.random((high // step + 3, wide // step + 3)).astype(np.float32)
            big = Image.fromarray(coarse).resize(((wide // step + 3) * step, (high // step + 3) * step), Image.BICUBIC)
            total += np.array(big)[:high, :wide] * .5 ** o
            weight += .5 ** o
        return np.clip(total / weight * 2 - 1, -1, 1)

    def tiles(self, sheet, spots):
        """The whole floor in these tiles: [(column, row, weight)]."""
        cut = [np.array(sheet.crop((c * T, r * T, c * T + T, r * T + T)))[..., :3] for c, r, _ in spots]
        out = np.zeros((H, W, 3), np.uint8)
        for ty in range(ROWS):
            for tx in range(COLS):
                out[ty * T:ty * T + T, tx * T:tx * T + T] = self.rng.choices(cut, [s[2] for s in spots])[0]
        return out

    def lay(self, mask, texture, edge=None, light=None):
        """Puts texture where mask is, with a dark line around and a lit rim."""
        self.px[mask] = texture[mask]
        if edge:
            self.px[grow(mask, 1) & ~mask] = edge
        if light:
            self.px[mask & ~shrink(mask, 1)] = light

    def pool(self, mask, water, ripple, bank, lip):
        """Water below the ground: the bank shows under its northern edge."""
        self.px[mask] = water
        wave = (self.noise(24, 2) > .38) & (self.ys % 5 == 0) & (self.np.random((H, W)) > .12)
        self.px[mask & wave] = ripple
        for depth in range(9, 0, -1):
            under = mask & ~np.roll(mask, depth, axis=0)
            shade = 1.0 - depth * .075
            self.px[under] = np.clip(np.array(bank) * shade, 0, 255)
        foot = mask & ~np.roll(mask, 10, axis=0) & np.roll(mask, 9, axis=0)
        self.px[foot] = ripple
        self.px[mask & ~shrink(mask, 1)] = np.array(bank) * .35
        self.px[grow(mask, 2) & ~mask] = lip

    def scatter(self, sheet, count, where, biggest=40, region=None):
        """Small decorations cut from a sheet, thrown where the mask allows."""
        img = np.array(sheet.crop(region) if region else sheet)
        pieces = []
        for p in parts(img[..., 3] > 0, 2):
            ys, xs = np.nonzero(p)
            one = img[ys.min():ys.max() + 1, xs.min():xs.max() + 1].copy()
            one[~p[ys.min():ys.max() + 1, xs.min():xs.max() + 1]] = 0
            if 3 < one.shape[0] <= biggest and 3 < one.shape[1] <= biggest:
                pieces.append(one)
        for _ in range(count):
            one = self.rng.choice(pieces)
            h, w = one.shape[:2]
            x, y = self.rng.randint(8, W - w - 8), self.rng.randint(8, H - h - 8)
            if not where[y:y + h, x:x + w].all():
                continue
            alpha = one[..., 3:] / 255.0
            spot = self.px[y:y + h, x:x + w]
            spot[:] = (one[..., :3] * alpha + spot * (1 - alpha)).astype(np.uint8)

    def save(self, stage_id):
        os.makedirs(ART, exist_ok=True)
        path = os.path.join(ART, stage_id + ".png")
        Image.fromarray(self.px).quantize(200, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).save(path, optimize=True)
        return "res://world/stages/wild/art/%s.png" % stage_id


def grow(mask, n):
    for _ in range(n):
        p = np.pad(mask, 1)
        mask = p[1:-1, 1:-1] | p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
    return mask


def shrink(mask, n):
    return ~grow(~mask, n)


def oval(f, cx, cy, rx, ry):
    """Below 0 inside the oval, 0 on its line."""
    return np.hypot((f.xs - cx) / rx, (f.ys - cy) / ry) - 1


class Stage:
    def __init__(self, stage_id, floor, blocked):
        self.id, self.floor = stage_id, floor
        # A tile blocks when most of it is water or wall.
        self.solid = blocked.reshape(ROWS, T, COLS, T).mean(axis=(1, 3)) > .55
        self.rng = floor.rng
        self.props, self.extra = [], {}

    def free(self, x, y, margin=14):
        for dx in (-margin, 0, margin):
            for dy in (-10, 4):
                tx, ty = int(x + dx) // T, int(y + dy) // T
                if not (1 <= tx < COLS - 1 and 1 <= ty < ROWS - 1) or self.solid[ty, tx]:
                    return False
        return True

    def prop(self, name, x, y, anywhere=False):
        assert name in CATALOG, name
        info = CATALOG[name]
        half = info["size"][0] / 2
        near_start = abs(x - SPAWN[0]) < 50 + half and -50 < y - SPAWN[1] < 44 + info["size"][1]
        if near_start or not (anywhere or self.free(x, y)):
            return False
        self.props.append({"name": name, "x": int(x), "y": int(y)})
        return True

    def scatter(self, names, count, spacing, area=(40, 60, W - 40, H - 24)):
        placed = tries = 0
        while placed < count and tries < count * 60:
            tries += 1
            name = self.rng.choice(names)
            x, y = self.rng.randint(area[0], area[2]), self.rng.randint(area[1], area[3])
            room = spacing + CATALOG[name]["size"][0] * .4
            if any(math.hypot(p["x"] - x, (p["y"] - y) * 1.3) < room + CATALOG[p["name"]]["size"][0] * .3 for p in self.props):
                continue
            placed += self.prop(name, x, y)

    def walls(self):
        """The solid tiles as few rectangles: runs in a row, joined downwards."""
        rects, open_runs = [], {}
        for ty in range(ROWS + 1):
            runs = {}
            if ty < ROWS:
                tx = 0
                while tx < COLS:
                    if self.solid[ty, tx]:
                        end = tx
                        while end < COLS and self.solid[ty, end]:
                            end += 1
                        runs[(tx, end)] = open_runs.get((tx, end), ty)
                        tx = end
                    else:
                        tx += 1
            for run, top in open_runs.items():
                if run not in runs:
                    rects.append([run[0] * T, top * T, (run[1] - run[0]) * T, (ty - top) * T])
            open_runs = runs
        return rects

    def save(self):
        assert self.free(*SPAWN), f"{self.id}: the player's start is blocked"
        layout = {
            "id": self.id, "size": [W, H], "origin": list(ORIGIN), "ground": self.floor.save(self.id), "props": self.props,
            "walls": [[0, 0, W, T], [0, H - T, W, T], [0, 0, T, H], [W - T, 0, T, H]] + self.walls(),
        }
        layout.update(self.extra)
        with open(os.path.join(LAYOUTS, self.id + ".json"), "w", encoding="utf-8") as fh:
            json.dump(layout, fh, indent=1)
        print(self.id, "props", len(self.props), "walls", len(layout["walls"]))


def border(f, width, rough=26):
    """Above 0 near the edge of the map, with an uneven line."""
    edge = np.minimum(np.minimum(f.xs, W - 1 - f.xs), np.minimum(f.ys, H - 1 - f.ys))
    return width - edge + f.noise(96) * rough


# ------------------------------------------------------------------- stages
def terra_dos_mortos():
    f = Floor(411)
    ground, details = pack("undead", "Ground_rocks.png", "Tiled_files"), pack("undead", "Details.png")
    f.px[:] = f.tiles(ground, [(2, 2, 1)])
    f.lay(f.noise(128) > .22, f.tiles(ground, [(13, 57, 1)]), light=(74, 84, 82))
    road = np.abs(f.ys - (440 + 60 * np.sin(f.xs / 150))) < 34 + f.noise(40) * 26
    road |= oval(f, 633, 370, 190, 120) + f.noise(48) * .25 < 0
    road |= oval(f, 1180, 420, 170, 110) + f.noise(48) * .3 < 0
    f.lay(road, f.tiles(ground, [(7, 20, 3), (9, 20, 3), (5, 20, 2), (3, 20, 2), (1, 20, 2)]), edge=(62, 64, 56))
    water = border(f, 20) > 0
    for cx, cy, rx, ry in ((960, 190, 120, 62), (200, 250, 100, 70), (380, 640, 130, 56), (1000, 660, 120, 44)):
        water |= oval(f, cx, cy, rx, ry) + f.noise(56) * .3 < 0
    f.scatter(details, 900, ~grow(water, 4))
    f.pool(water, (118, 188, 124), (160, 220, 150), (70, 78, 72), (50, 56, 54))
    s = Stage("terra_dos_mortos", f, water)
    for name, x, y in (("undead_throne", 633, 210), ("undead_lich", 1180, 460), ("undead_shrine", 390, 420), ("undead_shrine", 880, 430),
                       ("undead_idol", 500, 230), ("undead_idol", 766, 230), ("undead_hill", 200, 480), ("undead_hill_b", 1400, 560), ("undead_hill", 380, 190),
                       ("undead_ruin", 1380, 300), ("undead_ruin_arch", 640, 660), ("undead_ruin", 140, 680)):
        s.prop(name, x, y)
    for i in range(5):  # a small cemetery
        for j in range(3):
            s.prop(s.rng.choice(["undead_grave", "undead_grave_b", "undead_grave_c"]), 1140 + i * 40, 130 + j * 40)
    s.scatter(["undead_tree", "undead_white_tree", "undead_white_tree_b"], 16, 60)
    s.scatter(["undead_rock", "undead_rock_b", "undead_skulls", "undead_ram_skull", "undead_dragon_skull", "undead_ruin_c", "undead_ribs"], 24, 46)
    s.scatter(["undead_crystal", "undead_crystal_b", "undead_hand_blue", "undead_hand_green", "undead_arm"], 18, 40)
    s.scatter(["undead_grave", "undead_grave_b", "undead_grave_c", "undead_plant", "undead_thorns", "undead_bones"], 40, 26)
    s.extra = {"tint": [0.86, 0.92, 0.90], "particles": "souls"}
    return s


def terra_amaldicoada():
    f = Floor(412)
    ground, details, spots = pack("cursed", "Ground.png", "Tiled_files"), pack("cursed", "details.png"), pack("cursed", "spots.png")
    f.px[:] = f.tiles(ground, [(3, 2, 1)])
    f.scatter(spots, 500, np.ones((H, W), bool))
    flesh = f.noise(150) > .12
    flesh &= ~(oval(f, 633, 360, 170, 100) + f.noise(48) * .3 < 0)
    f.lay(flesh, f.tiles(ground, [(18, 51, 3), (28, 43, 2)]), edge=(120, 44, 44), light=(138, 78, 72))
    water = border(f, 18) > 0
    for cx, cy, rx, ry in ((230, 200, 110, 66), (560, 640, 150, 54), (1330, 400, 86, 96), (1010, 150, 130, 44)):
        water |= oval(f, cx, cy, rx, ry) + f.noise(56) * .32 < 0
    f.scatter(details, 1000, ~grow(water, 4))
    f.pool(water, (50, 54, 74), (74, 80, 104), (134, 48, 42), (92, 36, 36))
    s = Stage("terra_amaldicoada", f, water)
    for name, x, y in (("cursed_eye", 633, 215), ("cursed_hill", 400, 350), ("cursed_hill", 1180, 210), ("cursed_hill", 300, 560), ("cursed_jaws", 850, 420),
                       ("cursed_jaws", 1160, 430), ("cursed_spikes", 480, 520), ("cursed_spikes", 1240, 660), ("cursed_tentacles", 860, 690), ("cursed_fetus", 1080, 640),
                       ("cursed_veins", 440, 190), ("cursed_veins_b", 1420, 660), ("cursed_veins", 1400, 250)):
        s.prop(name, x, y)
    s.scatter(["cursed_jaws_b", "cursed_tentacles", "cursed_tentacles_b", "cursed_spikes_b", "cursed_many_eyes", "cursed_eye_plant", "cursed_eye_plant_b"], 26, 50)
    s.scatter(["cursed_rock", "cursed_rock_b", "cursed_rock_spiked", "cursed_rock_eyes", "cursed_ruin", "cursed_meat_flower", "cursed_meat_flower_b"], 24, 46)
    s.scatter(["cursed_fetus_b", "cursed_pustules", "cursed_bones"], 26, 30)
    s.extra = {"tint": [0.96, 0.88, 0.88], "particles": "embers"}
    return s


def bosque_das_ruinas():
    f = Floor(413)
    tiles, plants = pack("temple", "Tiles_exterior.png", "Tiled_files"), pack("temple", "Trees_grass_alternative_fit.png")
    grass = f.tiles(tiles, [(2, 2, 1)])
    f.px[:] = grass
    # Patches of lighter and darker grass, as the pack has a single green.
    patch, speck = f.noise(110), f.np.random((H, W))
    f.px[(patch > .2)] = (112, 164, 82)
    f.px[(patch > .2) & (patch < .24) & (speck > .5)] = (132, 184, 90)
    f.px[(speck > .985)] = (146, 196, 98)
    f.px[(speck < .012)] = (98, 148, 76)
    path = np.abs(f.ys - (400 + 70 * np.sin(f.xs / 170))) < 22 + f.noise(36) * 16
    path |= (np.abs(f.xs - (640 + 60 * np.sin(f.ys / 110))) < 18 + f.noise(36) * 14)
    path |= oval(f, 633, 370, 130, 74) + f.noise(40) * .3 < 0
    f.lay(path, f.tiles(tiles, [(17, 14, 1)]), edge=(92, 118, 58), light=(128, 104, 78))
    stones = path & (f.noise(10, 1) > .62)
    f.lay(stones, np.full((H, W, 3), (176, 166, 150), np.uint8), edge=(104, 82, 62))
    water = oval(f, 300, 230, 170, 80) + f.noise(60) * .28 < 0
    water |= oval(f, 1330, 660, 120, 54) + f.noise(60) * .28 < 0
    water &= ~grow(path, 8)
    f.scatter(plants, 700, ~grow(water | path, 4), 30, (0, 258, 272, 416))
    f.pool(water, (64, 116, 160), (112, 160, 196), (124, 96, 66), (84, 134, 62))
    s = Stage("bosque_das_ruinas", f, water)
    for name, x, y in (("ruins_tower", 850, 400), ("forest_gazebo", 633, 215), ("forest_mega_tree", 1250, 420), ("ruins_overgrown", 1130, 560), ("ruins_circle", 940, 640),
                       ("ruins_white", 1060, 280), ("ruins_white_arch", 800, 230), ("ruins_blue_tree", 160, 430), ("forest_idol_dragon", 480, 650), ("forest_idol_deer", 1420, 300),
                       ("forest_idol_wolf", 760, 610), ("ruins_stairs", 330, 540), ("ruins_totem", 1120, 700)):
        s.prop(name, x, y)
    big = ["forest_curved", "forest_curved_b", "forest_ent", "forest_ent_b", "forest_luminous", "forest_luminous_b", "forest_willow", "forest_swirl", "forest_blue_tree", "forest_old_tree"]
    for x in range(40, W - 20, 74):  # the woods close the clearing
        s.prop(s.rng.choice(big), x + s.rng.randint(-10, 10), 92 + s.rng.randint(-8, 14))
        s.prop(s.rng.choice(big), x + s.rng.randint(-10, 10), H - 20)
    for y in range(180, H - 60, 84):
        s.prop(s.rng.choice(big), 50, y)
        s.prop(s.rng.choice(big), W - 50, y)
    s.scatter(big + ["forest_willow_b", "forest_lights", "forest_lights"], 18, 56, (110, 150, W - 110, H - 70))
    s.scatter(["ruins_white_c", "ruins_white_d", "ruins_column", "ruins_stone_arch"], 10, 60, (110, 150, W - 110, H - 70))
    s.scatter(["forest_mushrooms", "forest_mushroom_big", "forest_chanterelles"], 22, 34, (90, 130, W - 90, H - 60))
    s.extra = {"tint": [0.94, 0.97, 0.92], "particles": "fireflies"}
    return s


def templo_em_ruinas():
    f = Floor(414)
    cracks, sheet = pack("temple", "Decorative_cracks_interior.png", "Tiled_files"), pack("temple", "Walls_floor.png")
    rooms = [(256, 176, 1024, 736), (448, 96, 832, 176), (1088, 272, 1504, 480), (1088, 560, 1504, 720), (1024, 384, 1088, 464), (1024, 624, 1088, 688),
             (1264, 480, 1360, 560), (96, 224, 192, 704), (192, 400, 256, 496)]
    floor = np.zeros((H, W), bool)
    for x0, y0, x1, y1 in rooms:
        floor[y0:y1, x0:x1] = True
    f.px[:] = (47, 40, 40)
    # Stone walls rise over the north side of every room, with a pale trim.
    face = np.zeros((H, W), bool)
    for x0, y0, x1, y1 in rooms:
        top = max(0, y0 - 48)
        part = np.zeros((H, W), bool)
        part[top:y0, x0:x1] = True
        part &= ~floor
        pattern = np.array(sheet.crop((16, 96, 80, 144)))[..., :3]
        tiled = np.tile(pattern, (1, (x1 - x0) // 64 + 1, 1))[:y0 - top, :x1 - x0]
        f.px[top:y0, x0:x1][part[top:y0, x0:x1]] = tiled[part[top:y0, x0:x1]]
        face |= part
    inside = floor | face
    f.px[grow(inside, 5) & ~grow(inside, 1)] = (214, 208, 190)
    f.px[grow(inside, 6) & ~grow(inside, 5)] = (30, 26, 26)
    f.px[grow(inside, 1) & ~inside] = (120, 112, 100)
    sand = f.tiles(pack("temple", "Walls_floor.png", "Tiled_files"), [(7, 14, 10), (8, 14, 1), (1, 14, 1), (8, 13, 1)])
    f.px[floor] = sand[floor]
    slab = np.array(pack("temple", "Walls_floor.png", "Tiled_files").crop((96, 208, 112, 224)))[..., :3]
    worn = [np.array(cracks.crop((c * T, 21 * T, c * T + T, 22 * T))) for c in (0, 1)]
    keep = f.noise(90)
    for ty in range(ROWS):
        for tx in range(COLS):
            spot = (slice(ty * T, ty * T + T), slice(tx * T, tx * T + T))
            if not floor[spot].all():
                continue
            k = keep[ty * T + 8, tx * T + 8] + f.rng.random() * .5
            if k > .3:
                f.px[spot] = slab
            elif k > .05:
                one = f.rng.choice(worn)
                on = one[..., 3] > 0
                f.px[spot][on] = one[..., :3][on]
    # A red carpet from the door to the altar.
    carpet = (abs(f.xs - 640) < 40) & (f.ys > 150) & (f.ys < 700)
    torn = f.noise(30, 2) > .5
    f.px[carpet & ~torn] = (142, 44, 40)
    f.px[carpet & ~torn & (abs(abs(f.xs - 640) - 35) < 2)] = (214, 160, 70)
    f.px[carpet & torn & grow(carpet & ~torn, 1)] = (92, 34, 32)
    # The walls' shade on the floor.
    for depth, shade in ((10, .88), (5, .78)):
        under = floor & ~np.roll(floor, depth, axis=0)
        f.px[under] = (f.px[under] * shade).astype(np.uint8)
    s = Stage("templo_em_ruinas", f, ~floor)
    for name, x, y in (("temple_gargoyle", 640, 156), ("temple_altar", 640, 232), ("temple_statue", 320, 280), ("temple_statue_b", 960, 280), ("temple_statue", 320, 580),
                       ("temple_statue_b", 960, 580), ("temple_chest", 1470, 300), ("temple_chest", 1430, 300), ("temple_chest", 144, 262)):
        s.prop(name, x, y)
    for y in (330, 440, 640):
        for x in (460, 820):
            s.prop("temple_column" if y != 440 else "temple_column_b", x, y)
    for x in (540, 740):
        for y in (190, 330, 460, 600):
            s.prop("temple_fire", x, y)
    for x0, y0, x1, y1 in rooms:  # banners and torches hang on the walls
        if x1 - x0 < 300:
            continue
        for i, x in enumerate(range(x0 + 40, x1 - 20, 84)):
            if not floor[y0 - 8, x]:
                s.prop("temple_banner" if i % 2 else "temple_torch", x, y0 + (2 if i % 2 else -6), anywhere=True)
    for x, y in ((1440, 330), (1390, 310), (1480, 340), (120, 300), (166, 284), (1340, 300)):
        s.prop("temple_gold", x, y)
    s.scatter(["temple_jars", "temple_jar"], 22, 30)
    s.scatter(["temple_rubble", "temple_column_b"], 14, 60)
    s.scatter(["temple_bones"], 18, 40)
    s.extra = {"tint": [0.88, 0.82, 0.80], "particles": "dust"}
    return s


STAGES = [bosque_das_ruinas, templo_em_ruinas, terra_dos_mortos, terra_amaldicoada]
CATALOG = {}


def main():
    global ZIPS
    ZIPS = sys.argv[1]
    for name in PROPS:
        CATALOG[name] = build_prop(name)
    path = os.path.join(prefabs.OUT, "catalog.json")
    with open(path, encoding="utf-8") as fh:
        known = json.load(fh)
    known.update(CATALOG)
    with open(path, "w", encoding="utf-8") as fh:
        json.dump(known, fh, indent=1, sort_keys=True)
    for build in STAGES:
        build().save()


if __name__ == "__main__":
    main()
