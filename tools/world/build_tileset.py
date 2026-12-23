#!/usr/bin/env python3
"""Draws the shared terrain tiles and writes a Godot TileSet that any stage
or the town can paint with.

  world/tiles/terrain_atlas.png    16x16 tiles, one row per terrain, 4 variants
  world/tiles/terrain_tileset.tres the TileSet: solid terrains (water, lava,
                                   open sky, walls) collide on layer 1 and every
                                   tile carries its terrain name as custom data
  world/tiles/terrains.json        terrain name -> atlas row, solid or not

In the Godot editor: add a TileMapLayer, pick terrain_tileset.tres and paint.

Run from the repository root:  python3 tools/world/build_tileset.py
"""
import json
import os
import random
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
import church_art as church  # noqa: E402
import wild_art as art  # noqa: E402
import theme_art as theme  # noqa: E402
import dwarf_art as dwarf  # noqa: E402
import orc_art as orc  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "world", "tiles")
RES = "res://world/tiles"
T = 16
VARIANTS = 4


def _lava_tile(img, rect, rng):
    x0, y0, x1, y1 = rect
    art.paint_noise(img, rect, [(236, 92, 24), (248, 128, 32), (222, 70, 20)], rng, 4, 6)
    from PIL import ImageDraw
    d = ImageDraw.Draw(img)
    for _ in range(2):
        x, y = rng.randint(x0, x1 - 6), rng.randint(y0, y1 - 4)
        d.ellipse((x, y, x + rng.randint(3, 6), y + 2), fill=(255, 214, 90, 255))
    if rng.random() < 0.5:
        x, y = rng.randint(x0, x1 - 8), rng.randint(y0, y1 - 5)
        d.polygon([(x, y), (x + 7, y + 1), (x + 5, y + 4), (x + 1, y + 3)], fill=(90, 34, 26, 255))


def _planks_tile(img, rect, rng, horizontal=True):
    """Two boards per tile, so the planks line up across tiles."""
    from PIL import ImageDraw
    d = ImageDraw.Draw(img)
    woods = [(150, 104, 62), (140, 96, 56), (160, 112, 68), (132, 90, 52)]
    d.rectangle((0, 0, T - 1, T - 1), fill=(70, 46, 28, 255))
    for k in range(2):
        c = church.jitter(rng.choice(woods), rng, 5)
        a = k * 8
        if horizontal:
            d.rectangle((0, a, T - 1, a + 6), fill=c)
            d.line((0, a, T - 1, a), fill=church.lighter(c, 1.12))
            if rng.random() < 0.35:
                j = rng.randint(3, 12)
                d.line((j, a, j, a + 6), fill=(70, 46, 28, 255))
                d.point((j + 2, a + 3), fill=(60, 50, 44, 255))
        else:
            d.rectangle((a, 0, a + 6, T - 1), fill=c)
            d.line((a, 0, a, T - 1), fill=church.lighter(c, 1.12))
            if rng.random() < 0.35:
                j = rng.randint(3, 12)
                d.line((a, j, a + 6, j), fill=(70, 46, 28, 255))
                d.point((a + 3, j + 2), fill=(60, 50, 44, 255))


def _basalt_tile(img, rect, rng):
    from PIL import ImageDraw
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, T - 1, T - 1), fill=(34, 28, 32, 255))
    c = church.jitter(rng.choice([(58, 50, 54), (64, 56, 60), (52, 44, 50), (70, 60, 62)]), rng, 4)
    d.polygon([(2, 1), (14, 1), (15, 4), (15, 13), (12, 15), (2, 15), (1, 12), (1, 3)], fill=c)
    d.line((2, 1, 14, 1), fill=church.lighter(c, 1.2))
    d.line((2, 15, 12, 15), fill=church.darker(c, 0.8))
    if rng.random() < 0.4:
        d.point((rng.randint(3, 12), rng.randint(3, 12)), fill=(255, 120, 40, 255))
    if rng.random() < 0.4:
        x = rng.randint(4, 10)
        d.line((x, 4, x + 2, 8, x + 1, 11), fill=church.darker(c, 0.7))


def _sky_tile(img, rect, rng):
    from PIL import ImageDraw
    art.paint_noise(img, rect, [(138, 182, 236), (146, 190, 240), (130, 174, 230)], rng, 4, 2)
    d = ImageDraw.Draw(img)
    if rng.random() < 0.6:
        x, y = rng.randint(0, 8), rng.randint(3, 10)
        d.ellipse((x, y, x + rng.randint(6, 9), y + 4), fill=(236, 244, 255, 255))
        d.ellipse((x + 2, y + 2, x + 8, y + 5), fill=(206, 222, 246, 255))


def _cliff_tile(img, rect, rng):
    _sky_tile(img, rect, rng)
    art.paint_rock_underside(img, (rect[0], rect[1], rect[2], rect[3] - 2), rng)


def _mine_floor_tile(img, rect, rng):
    art.paint_noise(img, rect, [(104, 82, 62), (96, 76, 58), (112, 90, 68)], rng, 4, 5)
    from PIL import ImageDraw
    d = ImageDraw.Draw(img)
    for _ in range(3):
        x, y = rng.randint(1, 14), rng.randint(1, 14)
        d.point((x, y), fill=church.jitter((70, 58, 48), rng, 6))
    if rng.random() < 0.3:
        x, y = rng.randint(2, 12), rng.randint(2, 12)
        d.rectangle((x, y, x + 1, y + 1), fill=(150, 140, 130, 255))


def _rails_tile(img, rect, rng, horizontal=True):
    """Mine floor with two rails on wooden ties, lined up across tiles."""
    _mine_floor_tile(img, rect, rng)
    from PIL import ImageDraw
    d = ImageDraw.Draw(img)
    tie, tie_d = (112, 78, 46, 255), (76, 52, 30, 255)
    steel, steel_l = (120, 124, 136, 255), (186, 190, 204, 255)
    for k in (2, 10):
        if horizontal:
            d.rectangle((k, 2, k + 3, 13), fill=tie)
            d.line((k, 13, k + 3, 13), fill=tie_d)
        else:
            d.rectangle((2, k, 13, k + 3), fill=tie)
            d.line((13, k, 13, k + 3), fill=tie_d)
    for k in (4, 11):
        if horizontal:
            d.line((0, k, T - 1, k), fill=steel)
            d.line((0, k - 1, T - 1, k - 1), fill=steel_l)
        else:
            d.line((k, 0, k, T - 1), fill=steel)
            d.line((k - 1, 0, k - 1, T - 1), fill=steel_l)


def _chasm_tile(img, rect, rng):
    art.paint_noise(img, rect, [(14, 12, 14), (18, 15, 18), (10, 9, 12)], rng, 4, 2)
    from PIL import ImageDraw
    d = ImageDraw.Draw(img)
    if rng.random() < 0.35:
        x, y = rng.randint(2, 12), rng.randint(2, 12)
        d.point((x, y), fill=(60, 52, 70, 255))


def _cave_floor_tile(img, rect, rng):
    art.paint_noise(img, rect, [(70, 76, 96), (64, 70, 90), (76, 82, 102)], rng, 4, 4)
    from PIL import ImageDraw
    d = ImageDraw.Draw(img)
    if rng.random() < 0.45:
        x, y = rng.randint(2, 13), rng.randint(2, 13)
        d.point((x, y), fill=(190, 160, 255, 255))
    if rng.random() < 0.4:
        x = rng.randint(3, 10)
        d.line((x, 3, x + 3, 7), fill=(50, 54, 72, 255))


def _crystal_pool_tile(img, rect, rng):
    art.paint_water(img, rect, rng, (70, 40, 120), (170, 120, 240))
    from PIL import ImageDraw
    d = ImageDraw.Draw(img)
    if rng.random() < 0.5:
        x, y = rng.randint(2, 12), rng.randint(2, 12)
        d.point((x, y), fill=(240, 220, 255, 255))


def _ash_tile(img, rect, rng):
    art.paint_noise(img, rect, [(92, 88, 86), (100, 96, 92), (84, 80, 80), (108, 102, 98)], rng, 4, 5)
    from PIL import ImageDraw
    d = ImageDraw.Draw(img)
    if rng.random() < 0.3:
        d.point((rng.randint(2, 13), rng.randint(2, 13)), fill=(255, 130, 50, 255))
    if rng.random() < 0.4:
        x, y = rng.randint(1, 10), rng.randint(2, 13)
        d.line((x, y, x + 4, y), fill=(130, 126, 120, 255))


def _fire_fissure_tile(img, rect, rng):
    """Burning ground: dark cracks with flames showing through."""
    art.paint_noise(img, rect, [(46, 26, 22), (56, 30, 24), (40, 22, 20)], rng, 4, 4)
    from PIL import ImageDraw
    d = ImageDraw.Draw(img)
    for _ in range(3):
        x, y = rng.randint(0, 12), rng.randint(0, 12)
        h = rng.randint(3, 6)
        d.line((x, y + h, x + 1, y, x + 3, y + h - 1), fill=(236, 96 + rng.randint(0, 50), 28, 255), width=1)
        d.point((x + 1, y + 1), fill=(255, 226, 120, 255))



# name -> (painter(img, rect, rng), solid)
TERRAINS = [
    ("sand", lambda i, r, g: art.paint_sand(i, r, g), False),
    ("wet_sand", lambda i, r, g: art.paint_shore(i, r, g, (186, 160, 104)), False),
    ("oasis_water", lambda i, r, g: art.paint_water(i, r, g, (40, 130, 170), (110, 200, 220)), True),
    ("sea_water", lambda i, r, g: art.paint_water(i, r, g, (34, 86, 150), (80, 140, 210)), True),
    ("pond_water", lambda i, r, g: art.paint_water(i, r, g, (30, 60, 80), (90, 150, 170)), True),
    ("planks_h", lambda i, r, g: _planks_tile(i, r, g, True), False),
    ("planks_v", lambda i, r, g: _planks_tile(i, r, g, False), False),
    ("basalt", _basalt_tile, False),
    ("lava", _lava_tile, True),
    ("moss", lambda i, r, g: art.paint_moss(i, r, g), False),
    ("dirt_path", lambda i, r, g: art.paint_path(i, r, g), False),
    ("mud_bank", lambda i, r, g: art.paint_shore(i, r, g, (70, 64, 52)), False),
    ("clouds", _sky_tile, True),
    ("cliff", _cliff_tile, True),
    ("sky_stone", lambda i, r, g: art.paint_sky_stone(i, r, g, rim=False), False),
    ("grass", lambda i, r, g: church.paint_grass(i, r, church.DAY, g), False),
    ("cobble", lambda i, r, g: church.paint_cobble(i, r, church.DAY, g), False),
    ("stone_floor", lambda i, r, g: church.paint_floor(i, r, church.DAY, g), False),
    ("stone_wall", lambda i, r, g: church.paint_wall(i, r, church.DAY, g, trim=False), True),
    ("dark_floor", lambda i, r, g: church.paint_floor(i, r, church.NIGHT, g), False),
    ("dark_wall", lambda i, r, g: church.paint_wall(i, r, church.NIGHT, g, trim=False), True),
    ("mine_floor", _mine_floor_tile, False),
    ("rails_h", lambda i, r, g: _rails_tile(i, r, g, True), False),
    ("rails_v", lambda i, r, g: _rails_tile(i, r, g, False), False),
    ("chasm", _chasm_tile, True),
    ("cave_floor", _cave_floor_tile, False),
    ("crystal_pool", _crystal_pool_tile, True),
    ("ash", _ash_tile, False),
    ("fire_fissure", _fire_fissure_tile, True),
    # the six stages that used to share the sand arena (theme_art.py)
    ("forest_floor", theme.paint_forest_floor, False),
    ("puddle_forest", lambda i, r, g: theme.paint_puddle(i, r, g, theme.paint_forest_floor), False),
    ("bog", theme.paint_bog, False),
    ("puddle_bog", lambda i, r, g: theme.paint_puddle(i, r, g, theme.paint_bog, (60, 84, 52)), False),
    ("swamp_water", theme.paint_swamp_water, True),
    ("snow", theme.paint_snow, False),
    ("ice", theme.paint_ice, False),
    ("frozen_water", theme.paint_frozen_water, True),
    ("ice_wall", theme.paint_ice_wall, True),
    ("ruin_floor", theme.paint_ruin_floor, False),
    ("ruin_wall", theme.paint_ruin_wall, True),
    ("crypt_floor", theme.paint_crypt_floor, False),
    ("necro_floor", theme.paint_necro_floor, False),
    ("soul_fire", theme.paint_soul_fire, True),
    ("puddle_sand", lambda i, r, g: theme.paint_puddle(i, r, g, art.paint_sand, (96, 120, 140)), False),
    ("dwarf_hall", dwarf.paint_hall, False),
    ("dwarf_road", dwarf.paint_road, False),
    ("dwarf_rampart", dwarf.paint_rampart, True),
    ("dwarf_frieze", dwarf.paint_frieze, True),
    ("camp_dirt", orc.paint_camp_dirt, False),
    ("worn_grass", orc.paint_worn_grass, False),
    ("palisade_top", orc.paint_palisade_top, True),
    ("palisade", orc.paint_palisade, True),
    ("thicket", orc.paint_thicket, True),
]


def main():
    os.makedirs(OUT, exist_ok=True)
    atlas = Image.new("RGBA", (T * VARIANTS, T * len(TERRAINS)), (0, 0, 0, 0))
    table = {}
    for row, (name, paint, solid) in enumerate(TERRAINS):
        for v in range(VARIANTS):
            tile = Image.new("RGBA", (T, T), (0, 0, 0, 255))
            paint(tile, (0, 0, T, T), random.Random(row * 31 + v * 7 + 1))
            atlas.alpha_composite(tile, (v * T, row * T))
        table[name] = {"row": row, "solid": solid}
    atlas.save(os.path.join(OUT, "terrain_atlas.png"))
    with open(os.path.join(OUT, "terrains.json"), "w", encoding="utf-8") as fh:
        json.dump({"tileset": f"{RES}/terrain_tileset.tres", "variants": VARIANTS, "terrains": table}, fh, indent=1)

    lines = [
        '[gd_resource type="TileSet" load_steps=3 format=3]',
        "",
        f'[ext_resource type="Texture2D" path="{RES}/terrain_atlas.png" id="1_atlas"]',
        "",
        '[sub_resource type="TileSetAtlasSource" id="TileSetAtlasSource_terrain"]',
        'texture = ExtResource("1_atlas")',
        f"texture_region_size = Vector2i({T}, {T})",
    ]
    h = T // 2
    for row, (name, _, solid) in enumerate(TERRAINS):
        for v in range(VARIANTS):
            key = f"{v}:{row}/0"
            lines.append(f"{key} = 0")
            if solid:
                lines.append(f"{key}/physics_layer_0/polygon_0/points = PackedVector2Array({-h}, {-h}, {h}, {-h}, {h}, {h}, {-h}, {h})")
            lines.append(f'{key}/custom_data_0 = "{name}"')
    lines += [
        "",
        "[resource]",
        "physics_layer_0/collision_layer = 1",
        "physics_layer_0/collision_mask = 0",
        'custom_data_layer_0/name = "terrain"',
        "custom_data_layer_0/type = 4",
        'sources/0 = SubResource("TileSetAtlasSource_terrain")',
        "",
    ]
    with open(os.path.join(OUT, "terrain_tileset.tres"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(lines))
    print("tileset written:", len(TERRAINS), "terrains")


if __name__ == "__main__":
    main()
