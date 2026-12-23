"""Builds ten wild stages from the shared tiles and prefabs.

  Oásis das Dunas, Porto Naufragado, Forja Vulcânica, Bosque dos Cogumelos,
  Cidadela Celeste, Mina Abandonada, Caverna de Cristal, Campo de Cinzas,
  Fortaleza dos Anões and Acampamento Orc.

Each stage is a grid of terrain tiles from world/tiles/terrain_tileset.tres
(build_tileset.py) plus prefab props from world/prefabs/props/
(build_prefabs.py, which draws the PROP_ART below).  This writes only
  world/stages/wild/layouts/<id>.json   the tile grid and where each prop stands
and ChurchStage (world/stages/church/church_stage.gd) builds a TileMapLayer
and the props from it.  Water, lava and open sky are solid tiles, so they
block movement without extra walls.

Run from the repository root:  python3 tools/world/build_wild_stages.py
"""
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
import dwarf_art as dwarf  # noqa: E402
import orc_art as orc  # noqa: E402
import wild_art as art  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
LAYOUTS = os.path.join(ROOT, "world", "stages", "wild", "layouts")
TILES = os.path.join(ROOT, "world", "tiles", "terrains.json")

T = 16
COLS, ROWS = 96, 48
W, H = COLS * T, ROWS * T
ORIGIN = (-320, -176)
SPAWN = (633 - ORIGIN[0], 351 - ORIGIN[1])  # the player's start, kept clear

# name -> (drawing, solid footprint (width, height, lift above the base) or None)
PROP_ART = {
    "palm": (lambda: art.palm(1), (10, 8, 0)),
    "palm_b": (lambda: art.palm(4), (10, 8, 0)),
    "cactus": (lambda: art.cactus(2), (12, 8, 0)),
    "cactus_b": (lambda: art.cactus(6), (12, 8, 0)),
    "sandstone": (lambda: art.rock((206, 162, 110), 36, 26, 3), (30, 10, 0)),
    "bones": (art.bones, None),
    "tent": (lambda: art.tent((196, 82, 64)), (60, 18, 0)),
    "tent_blue": (lambda: art.tent((64, 108, 186)), (60, 18, 0)),
    "crate": (art.crate, (24, 12, 0)),
    "barrel": (art.barrel, (18, 10, 0)),
    "dock_post": (lambda: art.dock_post(False), (8, 6, 0)),
    "dock_lamp": (lambda: art.dock_post(True), (8, 6, 0)),
    "anchor": (art.anchor, (24, 8, 0)),
    "broken_mast": (art.broken_mast, (30, 12, 0)),
    "nets": (art.net_pile, None),
    "anvil": (art.anvil, (28, 10, 0)),
    "brazier": (lambda: art.brazier((255, 150, 50)), (12, 8, 0)),
    "obsidian": (lambda: art.obsidian(5), (22, 10, 0)),
    "obsidian_b": (lambda: art.obsidian(11), (22, 10, 0)),
    "basalt_rock": (lambda: art.rock((84, 72, 76), 34, 24, 12), (28, 10, 0)),
    "lava_vent": (art.lava_vent, None),
    "mushroom_red": (lambda: art.mushroom_giant((200, 70, 90), (250, 236, 220), 7), (14, 10, 0)),
    "mushroom_blue": (lambda: art.mushroom_giant((70, 110, 210), (170, 240, 255), 13), (14, 10, 0)),
    "mushroom_violet": (lambda: art.mushroom_giant((140, 80, 190), (240, 200, 255), 17), (14, 10, 0)),
    "glowcaps": (lambda: art.mushroom_cluster((110, 200, 255), 8), None),
    "glowcaps_pink": (lambda: art.mushroom_cluster((255, 140, 220), 19), None),
    "log": (art.log, (54, 10, 0)),
    "fern": (lambda: art.fern(9), None),
    "mossy_rock": (lambda: art.rock((96, 118, 96), 34, 24, 21), (28, 10, 0)),
    "crystal": (lambda: art.crystal((120, 220, 255), 10), (18, 8, 0)),
    "crystal_gold": (lambda: art.crystal((255, 214, 110), 23), (18, 8, 0)),
    "obelisk": (art.obelisk, (16, 8, 0)),
    "sky_banner": (lambda: art.sky_banner(), (6, 6, 0)),
    "wind_shrine": (art.wind_shrine, (32, 10, 0)),
    "minecart": (lambda: art.minecart(True), (30, 10, 0)),
    "minecart_empty": (lambda: art.minecart(False), (30, 10, 0)),
    "ore_gold": (lambda: art.ore_vein((240, 196, 70), 31), (32, 10, 0)),
    "ore_copper": (lambda: art.ore_vein((220, 120, 70), 37), (32, 10, 0)),
    "support_beam": (art.support_beam, None),
    "mine_lantern": (art.mine_lantern, (6, 6, 0)),
    "stalagmite": (lambda: art.stalagmite(41), (16, 8, 0)),
    "stalagmite_b": (lambda: art.stalagmite(47), (16, 8, 0)),
    "crystal_violet": (lambda: art.crystal((190, 130, 255), 29), (18, 8, 0)),
    "crystal_cluster": (lambda: art.crystal_cluster((190, 130, 255), 43), (38, 12, 0)),
    "crystal_cluster_blue": (lambda: art.crystal_cluster((120, 210, 255), 59), (38, 12, 0)),
    "charred_tree": (lambda: art.charred_tree(51), (12, 8, 0)),
    "charred_tree_b": (lambda: art.charred_tree(57), (12, 8, 0)),
    "ember_rock": (lambda: art.ember_rock(53), (28, 10, 0)),
    "fire_pillar": (art.fire_pillar, None),
    "dwarf_column": (dwarf.column, (32, 12, 2)),
    "dwarf_statue": (dwarf.king_statue, (50, 14, 2)),
    "dwarf_throne": (dwarf.throne, (54, 14, 2)),
    "dwarf_banner": (dwarf.banner, (6, 6, 0)),
    "stone_brazier": (dwarf.stone_brazier, (18, 8, 2)),
    "rune_stone": (dwarf.rune_stone, (22, 8, 2)),
    "furnace": (dwarf.furnace, (58, 16, 2)),
    "weapon_rack": (dwarf.weapon_rack, (42, 8, 2)),
    "gold_pile": (dwarf.gold_pile, (38, 10, 2)),
    "gold_pile_gems": (lambda: dwarf.gold_pile(97, True), (38, 10, 2)),
    "ale_kegs": (dwarf.ale_kegs, (50, 12, 2)),
    "feast_table": (dwarf.feast_table, (68, 14, 2)),
    "orc_tent": (orc.tent, (56, 16, 2)),
    "orc_chief_tent": (orc.chief_tent, (100, 24, 2)),
    "orc_watchtower": (orc.watchtower, (42, 14, 2)),
    "orc_banner": (orc.banner, (6, 6, 0)),
    "orc_campfire": (orc.campfire, (28, 10, 2)),
    "orc_meat_spit": (orc.meat_spit, (44, 8, 2)),
    "orc_barricade": (orc.barricade, (52, 10, 2)),
    "orc_totem": (orc.totem, (20, 8, 2)),
    "orc_skull_pike": (orc.skull_pike, (6, 6, 0)),
    "orc_war_drum": (orc.war_drum, (28, 10, 2)),
    "orc_cage": (orc.cage, (44, 12, 2)),
    "orc_throne": (orc.throne, (48, 14, 2)),
}


class Stage:
    def __init__(self, sid, base, seed):
        with open(TILES, encoding="utf-8") as fh:
            self.terrains = json.load(fh)["terrains"]
        self.id = sid
        self.rng = random.Random(seed)
        self.grid = [[base] * COLS for _ in range(ROWS)]
        self.props = []
        self.tint = None
        self.weather = None    # "rain": rain over the screen with its sound
        self.particles = None  # floating specks: dust, embers, fireflies, snow...

    def fill(self, terrain, x0, y0, x1, y1):
        """Sets every tile whose centre is inside the rectangle (pixels)."""
        assert terrain in self.terrains, terrain
        for ty in range(ROWS):
            for tx in range(COLS):
                px, py = tx * T + 8, ty * T + 8
                if x0 <= px < x1 and y0 <= py < y1:
                    self.grid[ty][tx] = terrain

    def fill_where(self, terrain, test):
        for ty in range(ROWS):
            for tx in range(COLS):
                if test(tx * T + 8, ty * T + 8):
                    self.grid[ty][tx] = terrain

    def solid(self, tx, ty):
        return self.terrains[self.grid[ty][tx]]["solid"]

    def free(self, x, y):
        tx, ty = int(x) // T, int(y) // T
        if not (1 <= tx < COLS - 1 and 1 <= ty < ROWS - 1):
            return False
        return not self.solid(tx, ty)

    def prop(self, name, x, y):
        if abs(x - SPAWN[0]) < 48 and abs(y - SPAWN[1]) < 48:
            return
        if not self.free(x, y - 2):
            return
        self.props.append({"name": name, "x": int(x), "y": int(y)})

    def scatter(self, names, count, area, spacing=40):
        x0, y0, x1, y1 = area
        placed = tries = 0
        while placed < count and tries < count * 40:
            tries += 1
            x, y = self.rng.randint(x0, x1), self.rng.randint(y0, y1)
            if not self.free(x, y - 2) or not self.free(x - 12, y - 2) or not self.free(x + 12, y - 2):
                continue
            if any(abs(p["x"] - x) < spacing and abs(p["y"] - y) < spacing for p in self.props):
                continue
            before = len(self.props)
            self.prop(self.rng.choice(names), x, y)
            placed += len(self.props) - before

    def save(self):
        assert self.free(*SPAWN), f"{self.id}: the player's start is blocked"
        names = sorted({t for row in self.grid for t in row})
        keys = {n: chr(ord("a") + i) for i, n in enumerate(names)}
        layout = {
            "id": self.id,
            "size": [W, H],
            "origin": list(ORIGIN),
            "tiles": {
                "terrains": names,
                "rows": ["".join(keys[t] for t in row) for row in self.grid],
            },
            "props": self.props,
            # the arena's edge; water, lava and sky tiles block by themselves
            "walls": [[0, 0, W, T], [0, H - T, W, T], [0, 0, T, H], [W - T, 0, T, H]],
        }
        if self.tint:
            layout["tint"] = self.tint
        if self.weather:
            layout["weather"] = self.weather
        if self.particles:
            layout["particles"] = self.particles
        with open(os.path.join(LAYOUTS, f"{self.id}.json"), "w", encoding="utf-8") as fh:
            json.dump(layout, fh, indent=1)


def ring(stage, solid_terrain, rim_terrain):
    """Puts a rim of rim_terrain on open tiles next to solid_terrain."""
    g = stage.grid
    marks = []
    for ty in range(ROWS):
        for tx in range(COLS):
            if g[ty][tx] == solid_terrain:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = tx + dx, ty + dy
                if 0 <= nx < COLS and 0 <= ny < ROWS and g[ny][nx] == solid_terrain:
                    marks.append((tx, ty))
                    break
    for tx, ty in marks:
        g[ty][tx] = rim_terrain


def show_wall_sides(stage, wall, side):
    """The last tile of a wall above open ground shows its side."""
    g = stage.grid
    for ty in range(ROWS - 1):
        for tx in range(COLS):
            if g[ty][tx] == wall and g[ty + 1][tx] != wall:
                g[ty][tx] = side


# ------------------------------------------------------------------ stages
def oasis_das_dunas():
    s = Stage("oasis_das_dunas", "sand", 201)
    cx, cy, rx, ry = 430, 300, 170, 100
    s.fill_where("oasis_water", lambda x, y: ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 < 1.0)
    ring(s, "oasis_water", "wet_sand")
    for a in range(0, 360, 30):
        x = cx + rx * 1.22 * math.cos(math.radians(a))
        y = cy + ry * 1.22 * math.sin(math.radians(a)) + 16
        s.prop("palm" if a % 60 else "palm_b", x, y)
    s.prop("tent", 1180, 230)
    s.prop("tent_blue", 1290, 260)
    s.prop("tent", 1220, 340)
    for x, y in ((1120, 300), (1350, 330), (1260, 200)):
        s.prop("crate" if x % 2 else "barrel", x, y)
    s.scatter(["cactus", "cactus_b"], 16, (60, 420, W - 60, H - 40), 70)
    s.scatter(["sandstone"], 10, (60, 60, W - 60, H - 40), 80)
    s.scatter(["bones"], 9, (60, 60, W - 60, H - 40), 60)
    s.scatter(["cactus", "cactus_b", "sandstone"], 8, (700, 60, 1100, 300), 70)
    return s


def porto_naufragado():
    s = Stage("porto_naufragado", "sea_water", 202)
    beach_top = 640
    s.fill("sand", 0, beach_top, W, H)
    s.fill("wet_sand", 0, beach_top, W, beach_top + 16)
    s.fill("planks_h", 32, 432, W - 32, 624)
    piers = [(176, 112), (688, 112), (1184, 112)]
    for px, top in piers:
        s.fill("planks_v", px, top, px + 144, 432)
    s.fill("planks_v", 560, 624, 704, beach_top + 16)
    s.fill("planks_v", 1040, 624, 1184, beach_top + 16)
    for px, top in piers:
        for y in range(top + 24, 432, 72):
            s.prop("dock_lamp" if (y // 72) % 2 else "dock_post", px + 8, y)
            s.prop("dock_post", px + 136, y + 30)
        s.prop("crate", px + 60, top + 60)
        s.prop("barrel", px + 92, top + 70)
        s.prop("nets", px + 72, top + 170)
    for x in range(64, W - 64, 96):
        s.prop("dock_post" if (x // 96) % 3 else "dock_lamp", x, 446)
    for x, y in ((300, 520), (360, 540), (330, 590), (1400, 520), (1440, 580), (520, 560)):
        s.prop(s.rng.choice(["crate", "barrel", "crate"]), x, y)
    s.prop("anchor", 1300, 600)
    s.prop("broken_mast", 240, 730)
    s.prop("broken_mast", 1380, 720)
    s.scatter(["crate", "barrel", "nets"], 8, (60, beach_top + 30, W - 60, H - 30), 70)
    for _ in range(26):  # rain puddles on the beach
        x, y = s.rng.randint(40, W - 40), s.rng.randint(beach_top + 32, H - 40)
        if s.grid[y // T][x // T] == "sand":
            s.grid[y // T][x // T] = "puddle_sand"
    s.tint = [0.74, 0.80, 0.90]
    s.weather = "rain"
    return s


def forja_vulcanica():
    s = Stage("forja_vulcanica", "basalt", 203)
    for r in ((352, 0, 416, 288), (352, 400, 416, H), (1008, 176, W, 224),
              (1088, 224, 1136, 400), (1232, 560, 1472, 704), (96, 96, 240, 176)):
        s.fill("lava", *r)
    for x, y in ((700, 420), (1200, 470), (560, 640), (820, 690)):
        s.prop("anvil", x, y)
        s.prop("brazier", x - 34, y - 6)
        s.prop("brazier", x + 34, y - 6)
    for x in range(500, 1000, 120):
        s.prop("brazier", x, 120)
    s.scatter(["obsidian", "obsidian_b", "basalt_rock"], 22, (40, 40, W - 40, H - 40), 70)
    s.scatter(["lava_vent"], 10, (40, 40, W - 40, H - 40), 80)
    s.tint = [0.95, 0.86, 0.82]
    s.particles = "embers"
    return s


def bosque_dos_cogumelos():
    s = Stage("bosque_dos_cogumelos", "moss", 204)
    s.fill_where("dirt_path", lambda x, y: abs(y - (520 + 60 * math.sin(x / 140.0))) < 22)
    s.fill_where("dirt_path", lambda x, y: abs(x - (960 + 50 * math.sin(y / 90.0))) < 18)
    s.fill("pond_water", 128, 96, 384, 240)
    ring(s, "pond_water", "mud_bank")
    big = ["mushroom_red", "mushroom_blue", "mushroom_violet"]
    s.scatter(big, 26, (50, 60, W - 50, H - 40), 90)
    s.scatter(["glowcaps", "glowcaps_pink", "fern"], 40, (40, 40, W - 40, H - 30), 44)
    s.scatter(["log", "mossy_rock"], 12, (60, 60, W - 60, H - 40), 90)
    s.tint = [0.78, 0.84, 0.92]
    s.particles = "fireflies"
    return s


def cidadela_celeste():
    s = Stage("cidadela_celeste", "clouds", 205)
    platforms = [
        (560, 352, 1376, 704),   # the great court, where the player starts
        (80, 160, 432, 544),     # west terrace
        (688, 48, 1216, 272),    # north sanctum
        (1424, 288, 1520, 640),  # east lookout
    ]
    for x0, y0, x1, y1 in platforms:
        s.fill("cliff", x0, y1, x1, y1 + 16)
    for r in platforms:
        s.fill("sky_stone", *r)
    s.fill("planks_h", 432, 432, 560, 480)
    s.fill("planks_v", 912, 272, 976, 352)
    s.fill("planks_h", 1376, 448, 1424, 496)
    for x0, y0, x1, y1 in platforms:
        for x in range(x0 + 24, x1 - 16, 96):
            s.prop("sky_banner", x, y0 + 30)
    s.prop("wind_shrine", 952, 140)
    s.prop("crystal_gold", 820, 150)
    s.prop("crystal_gold", 1090, 150)
    s.prop("obelisk", 250, 330)
    s.prop("wind_shrine", 1472, 560)
    for x, y in ((640, 440), (1300, 440), (640, 680), (1300, 680)):
        s.prop("obelisk", x, y)
    s.scatter(["crystal", "crystal_gold"], 10, (100, 200, W - 100, H - 80), 90)
    s.particles = "sparkles"
    return s


def mina_abandonada():
    """Old mine galleries: rails between rock walls, carts and ore veins."""
    s = Stage("mina_abandonada", "mine_floor", 206)
    # rock walls with galleries cut through them
    for r in ((0, 0, W, 112), (0, H - 96, W, H), (0, 0, 96, H), (W - 96, 0, W, H)):
        s.fill("stone_wall", *r)
    for r in ((96, 112, 560, 288), (1040, 112, 1440, 256), (176, 512, 480, 672), (1120, 496, 1440, 672)):
        s.fill("stone_wall", *r)
    s.fill("chasm", 640, 576, 848, 672)
    s.fill("chasm", 1200, 300, 1296, 420)
    # rails along the main galleries
    s.fill("rails_h", 96, 336, W - 96, 368)
    s.fill("rails_v", 896, 112, 928, H - 96)
    s.fill("rails_h", 480, 448, 896, 480)
    for x, y in ((300, 346), (1340, 346), (910, 200)):
        s.prop("minecart", x, y + 10)
    s.prop("minecart_empty", 700, 470)
    for x in range(160, W - 120, 160):
        s.prop("support_beam", x, 118)
        s.prop("mine_lantern", x + 40, 128)
    for x, y in ((620, 300), (1000, 300), (560, 520), (1060, 460), (1000, 640), (600, 400)):
        s.prop("mine_lantern", x, y)
    s.scatter(["ore_gold", "ore_copper", "basalt_rock"], 22, (110, 130, W - 110, H - 110), 70)
    s.scatter(["crate", "barrel", "bones"], 12, (110, 130, W - 110, H - 110), 70)
    s.tint = [0.82, 0.78, 0.74]
    s.particles = "dust"
    return s


def caverna_de_cristal():
    """A glowing cave of violet crystals around still crystal pools."""
    s = Stage("caverna_de_cristal", "cave_floor", 207)
    for r in ((0, 0, W, 80), (0, H - 64, W, H), (0, 0, 64, H), (W - 64, 0, W, H)):
        s.fill("dark_wall", *r)
    s.fill_where("crystal_pool", lambda x, y: ((x - 300) / 170) ** 2 + ((y - 230) / 110) ** 2 < 1)
    s.fill_where("crystal_pool", lambda x, y: ((x - 1240) / 190) ** 2 + ((y - 560) / 100) ** 2 < 1)
    s.fill_where("crystal_pool", lambda x, y: ((x - 420) / 120) ** 2 + ((y - 600) / 70) ** 2 < 1)
    s.fill_where("dark_wall", lambda x, y: ((x - 1180) / 120) ** 2 + ((y - 200) / 80) ** 2 < 1)
    s.fill_where("dark_wall", lambda x, y: ((x - 760) / 70) ** 2 + ((y - 640) / 60) ** 2 < 1)
    for x, y in ((300, 140), (1240, 450), (420, 520), (1000, 170), (180, 420), (1420, 300)):
        s.prop("crystal_cluster", x, y)
    for x, y in ((560, 220), (1340, 660), (860, 180)):
        s.prop("crystal_cluster_blue", x, y)
    s.scatter(["stalagmite", "stalagmite_b"], 24, (80, 100, W - 80, H - 80), 64)
    s.scatter(["crystal_violet", "crystal", "glowcaps"], 26, (80, 100, W - 80, H - 80), 56)
    s.tint = [0.72, 0.74, 0.92]
    s.particles = "sparkles"
    return s


def campo_de_cinzas():
    """A burnt plain: ash, dead trees, fire columns and burning cracks."""
    s = Stage("campo_de_cinzas", "ash", 208)
    s.fill_where("fire_fissure", lambda x, y: abs(y - (200 + 70 * math.sin(x / 120.0))) < 18 and not (560 < x < 700))
    s.fill_where("fire_fissure", lambda x, y: abs(x - (1240 + 60 * math.sin(y / 80.0))) < 16 and y > 300 and not (520 < y < 600))
    s.fill_where("fire_fissure", lambda x, y: ((x - 330) / 130) ** 2 + ((y - 590) / 70) ** 2 < 1)
    s.fill_where("dirt_path", lambda x, y: abs(y - (460 + 30 * math.sin(x / 160.0))) < 14)
    s.scatter(["charred_tree", "charred_tree_b"], 30, (40, 40, W - 40, H - 30), 70)
    s.scatter(["ember_rock", "basalt_rock", "bones"], 22, (40, 40, W - 40, H - 30), 64)
    s.scatter(["fire_pillar"], 12, (60, 60, W - 60, H - 40), 110)
    s.tint = [0.96, 0.84, 0.78]
    s.particles = "embers"
    return s


def fortaleza_dos_anoes():
    """The dwarf fortress: the throne behind two pools of lava, the forges to the
    west, the treasure and the feast to the east."""
    s = Stage("fortaleza_dos_anoes", "dwarf_hall", 209)
    s.fill("dwarf_road", 768, 96, 864, H - 48)       # from the gate to the throne
    s.fill("dwarf_road", 48, 352, W - 48, 400)       # and across the three halls
    for r in ((0, 0, W, 96), (0, H - 48, W, H), (0, 0, 48, H), (W - 48, 0, W, H),
              (496, 96, 528, 224), (496, 512, 528, 576), (1104, 96, 1136, 224), (1104, 512, 1136, 576),
              (1168, 416, 1360, 448)):
        s.fill("dwarf_rampart", *r)
    show_wall_sides(s, "dwarf_rampart", "dwarf_frieze")
    # the throne
    for r in ((608, 208, 736, 240), (896, 208, 1024, 240)):
        s.fill("lava", *r)
    s.prop("dwarf_throne", 816, 176)
    for side in (-1, 1):
        s.prop("dwarf_banner", 816 + side * 56, 150)
        s.prop("dwarf_statue", 816 + side * 118, 196)
        s.prop("stone_brazier", 816 + side * 64, 276)
        for y in (290, 500, 660):
            s.prop("dwarf_column", 816 + side * 170, y)
        for y in (460, 600):
            s.prop("stone_brazier", 816 + side * 72, y)
        s.prop("dwarf_banner", 816 + side * 250, 340)
        s.prop("rune_stone", 816 + side * 250, 680)
    # the forges
    for x in (112, 304):
        s.fill("lava", x, 288, x + 112, 320)
    for x in (110, 230, 350, 450):
        s.prop("furnace", x, 172)
    for x in (170, 290, 400):
        s.prop("anvil", x, 236)
    for x, y in ((80, 260), (460, 270)):
        s.prop("barrel", x, y)
    s.fill("rails_h", 48, 592, 768, 624)
    s.fill("rails_v", 208, 400, 240, 592)
    for name, x, y in (("minecart", 380, 616), ("minecart_empty", 560, 616), ("minecart", 224, 500),
                       ("ore_gold", 90, 480), ("ore_copper", 130, 540), ("ore_gold", 420, 690), ("ore_copper", 330, 480),
                       ("crate", 440, 480), ("crate", 466, 500), ("weapon_rack", 120, 680), ("weapon_rack", 200, 690)):
        s.prop(name, x, y)
    # the treasure
    for name, x, y in (("gold_pile_gems", 1310, 170), ("gold_pile", 1250, 190), ("gold_pile", 1372, 196), ("gold_pile", 1306, 222),
                       ("gold_pile_gems", 1200, 250), ("gold_pile", 1420, 266), ("rune_stone", 1180, 150), ("rune_stone", 1450, 150),
                       ("weapon_rack", 1190, 320), ("weapon_rack", 1420, 330), ("stone_brazier", 1250, 300), ("stone_brazier", 1366, 300)):
        s.prop(name, x, y)
    # the feast
    for x, y in ((1230, 550), (1370, 550), (1230, 640), (1370, 640)):
        s.prop("feast_table", x, y)
    for x in (1180, 1250, 1320):
        s.prop("ale_kegs", x, 498)
    for x, y in ((1300, 560), (1300, 660), (1450, 600)):
        s.prop("stone_brazier", x, y)
    s.prop("dwarf_banner", 1420, 500)
    s.tint = [0.95, 0.89, 0.88]
    s.particles = "embers"
    return s


def acampamento_orc():
    """The orc camp inside its palisade: the chief to the north, the tents
    around the fires to the west, the war yard and the cages to the east."""
    s = Stage("acampamento_orc", "camp_dirt", 210)
    s.fill_where("worn_grass", lambda x, y: math.sin(x / 90.0) + math.sin(y / 60.0) + math.sin((x + y) / 130.0) > 1.35)
    s.fill_where("dirt_path", lambda x, y: abs(x - (816 + 14 * math.sin(y / 70.0))) < 34 and y > 230)
    s.fill_where("dirt_path", lambda x, y: abs(y - (400 + 16 * math.sin(x / 110.0))) < 24)
    for r in ((0, 0, W, 64), (0, H - 32, W, H), (0, 0, 32, H), (W - 32, 0, W, H)):
        s.fill("thicket", *r)
    for r in ((32, 64, W - 32, 96), (32, H - 48, W - 32, H - 32), (32, 64, 48, H - 32), (W - 48, 64, W - 32, H - 32),
              (560, 96, 576, 208), (1056, 96, 1072, 208)):
        s.fill("palisade_top", *r)
    show_wall_sides(s, "palisade_top", "palisade")
    # the chief
    s.prop("orc_chief_tent", 816, 206)
    s.prop("orc_throne", 720, 226)
    s.prop("orc_war_drum", 912, 220)
    for side in (-1, 1):
        s.prop("orc_banner", 816 + side * 72, 200)
        s.prop("orc_totem", 816 + side * 190, 226)
        for k in range(3):
            s.prop("orc_skull_pike", 816 + side * 52, 290 + k * 150)
        s.prop("orc_campfire", 816 + side * 110, 300)
    # the tents, in two rings around the fires
    for cx, cy in ((290, 250), (330, 580)):
        s.prop("orc_meat_spit" if cy < 400 else "orc_campfire", cx, cy)
        for x, y in ((-150, -70), (0, -100), (150, -70), (-170, 60), (160, 70)):
            s.prop("orc_tent", cx + x, cy + y)
        s.prop("log", cx - 64, cy + 34)
        s.prop("log", cx + 64, cy + 34)
        s.prop("orc_banner", cx + 76, cy - 90)
    # the war yard
    for x, y in ((1180, 180), (1420, 180)):
        s.prop("orc_watchtower", x, y)
    for x, y in ((1250, 160), (1330, 160), (1140, 330), (1450, 330)):
        s.prop("weapon_rack", x, y)
    for x, y in ((1200, 270), (1390, 270), (1296, 340)):
        s.prop("orc_barricade", x, y)
    s.prop("orc_war_drum", 1296, 230)
    s.prop("orc_banner", 1240, 230)
    s.prop("orc_banner", 1352, 230)
    # the cages and the stores
    for x, y in ((1180, 520), (1260, 505), (1340, 520)):
        s.prop("orc_cage", x, y)
    for name, x, y in (("orc_meat_spit", 1280, 610), ("bones", 1200, 580), ("bones", 1350, 640), ("crate", 1430, 490), ("crate", 1456, 510),
                       ("barrel", 1434, 540), ("barrel", 1460, 560), ("orc_tent", 1420, 680), ("orc_totem", 1130, 600)):
        s.prop(name, x, y)
    # the gate
    for side in (-1, 1):
        s.prop("orc_watchtower", 816 + side * 100, 690)
        s.prop("orc_barricade", 816 + side * 190, 680)
    s.scatter(["bush", "fern", "mossy_rock"], 16, (70, 130, W - 70, H - 70), 64)
    s.tint = [0.98, 0.90, 0.82]
    s.particles = "embers"
    return s


STAGES = [oasis_das_dunas, porto_naufragado, forja_vulcanica, bosque_dos_cogumelos, cidadela_celeste,
          mina_abandonada, caverna_de_cristal, campo_de_cinzas, fortaleza_dos_anoes, acampamento_orc]


def main():
    os.makedirs(LAYOUTS, exist_ok=True)
    for build in STAGES:
        stage = build()
        stage.save()
        print(build.__name__, "props", len(stage.props))


if __name__ == "__main__":
    main()
