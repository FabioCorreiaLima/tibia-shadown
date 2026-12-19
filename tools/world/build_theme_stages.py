"""Builds the six stages that used to share the plain sand arena, each with
its own ground, props, light and weather:

  Floresta Sombria (dark_forest)       dark woods in the rain
  Pântano Venenoso (poison_swamp)      toxic pools and drowned trees in the rain
  Cavernas de Gelo (ice_caverns)       frozen lakes between walls of ice
  Ruínas Antigas (ancient_ruins)       broken courtyards in the grass
  Cripta Esquecida (forgotten_crypt)   burial halls with graves and candles
  Inferno do Lich (lich_inferno)       the lich's hall of green soul fire

Same format as build_wild_stages.py: this writes
  world/stages/wild/layouts/<id>.json
and ChurchStage (world/stages/church/church_stage.gd) builds the stage.

Run from the repository root:  python3 tools/world/build_theme_stages.py
(then build_prefabs.py if a drawing changed).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import theme_art as art  # noqa: E402
from build_wild_stages import COLS, H, LAYOUTS, ROWS, SPAWN, Stage, W, ring  # noqa: E402,F401

PROP_ART = {
    "dark_tree": (lambda: art.dark_tree(61), (12, 8, 0)),
    "dark_tree_b": (lambda: art.dark_tree(62, ((30, 62, 50), (24, 52, 42), (38, 74, 58))), (12, 8, 0)),
    "bush": (lambda: art.bush(63), None),
    "bush_b": (lambda: art.bush(64), None),
    "swamp_tree": (lambda: art.swamp_tree(65), (12, 8, 0)),
    "swamp_tree_b": (lambda: art.swamp_tree(66), (12, 8, 0)),
    "reeds": (lambda: art.reeds(67), None),
    "toxic_bubbles": (lambda: art.toxic_bubbles(69), None),
    "snow_pine": (lambda: art.snow_pine(71), (12, 8, 0)),
    "ice_block": (lambda: art.ice_block(73), (28, 10, 0)),
    "snow_rock": (lambda: art.snow_rock(75), (28, 10, 0)),
    "ice_spike": (lambda: __import__("wild_art").crystal((200, 240, 255), 76), (18, 8, 0)),
    "ruin_column": (lambda: art.ruin_column(77, 56), (16, 8, 0)),
    "ruin_column_b": (lambda: art.ruin_column(78, 40), (16, 8, 0)),
    "vine_rock": (lambda: art.vine_rock(87), (28, 10, 0)),
    "gravestone": (lambda: art.gravestone(79, False), (16, 6, 0)),
    "gravestone_cross": (lambda: art.gravestone(80, True), (14, 6, 0)),
    "skull_pile": (lambda: art.skull_pile(81), None),
    "candles": (lambda: art.candles(83), None),
    "soul_brazier": (art.soul_brazier, (12, 8, 0)),
    "necro_obelisk": (art.necro_obelisk, (16, 8, 0)),
    "bone_spikes": (lambda: art.bone_spikes(85), (26, 8, 0)),
}


def blob(cx, cy, rx, ry, wobble=0.18, seed=0):
    """A soft, uneven oval: a test for fill_where."""
    def inside(x, y):
        a = math.atan2(y - cy, x - cx)
        k = 1.0 + wobble * math.sin(3 * a + seed) + wobble * 0.6 * math.sin(5 * a + seed * 2)
        return ((x - cx) / (rx * k)) ** 2 + ((y - cy) / (ry * k)) ** 2 < 1.0
    return inside


def dark_forest():
    s = Stage("dark_forest", "forest_floor", 301)
    s.fill_where("dirt_path", lambda x, y: abs(y - (470 + 70 * math.sin(x / 170.0))) < 20)
    s.fill_where("dirt_path", lambda x, y: abs(x - (520 + 40 * math.sin(y / 70.0))) < 16 and y < 470)
    s.fill_where("pond_water", blob(1240, 180, 150, 80, seed=1))
    s.fill_where("pond_water", blob(220, 640, 120, 60, seed=2))
    ring(s, "pond_water", "mud_bank")
    for _ in range(40):  # rain puddles
        x, y = s.rng.randint(40, W - 40), s.rng.randint(40, H - 40)
        tx, ty = x // 16, y // 16
        if s.grid[ty][tx] in ("forest_floor", "dirt_path"):
            s.grid[ty][tx] = "puddle_forest"
    s.scatter(["dark_tree", "dark_tree_b"], 46, (30, 40, W - 30, H - 20), 72)
    s.scatter(["bush", "bush_b", "fern"], 40, (30, 40, W - 30, H - 20), 46)
    s.scatter(["log", "mossy_rock", "glowcaps"], 14, (60, 60, W - 60, H - 40), 90)
    s.tint = [0.76, 0.84, 0.82]
    s.weather = "rain"
    s.particles = "fireflies"
    return s


def poison_swamp():
    s = Stage("poison_swamp", "bog", 302)
    pools = [(260, 200, 190, 100, 1), (1180, 560, 230, 110, 2), (760, 140, 150, 70, 3),
             (420, 620, 130, 70, 4), (1440, 200, 110, 90, 5)]
    for cx, cy, rx, ry, seed in pools:
        s.fill_where("swamp_water", blob(cx, cy, rx, ry, 0.22, seed))
    s.fill("planks_h", 400, 192, 640, 224)        # a boardwalk across the west pools
    s.fill("planks_v", 1168, 448, 1200, 672)      # and one through the big east pool
    for _ in range(46):
        x, y = s.rng.randint(40, W - 40), s.rng.randint(40, H - 40)
        tx, ty = x // 16, y // 16
        if s.grid[ty][tx] == "bog":
            s.grid[ty][tx] = "puddle_bog"
    s.scatter(["swamp_tree", "swamp_tree_b"], 22, (40, 40, W - 40, H - 30), 90)
    s.scatter(["reeds", "toxic_bubbles", "reeds"], 44, (30, 40, W - 30, H - 20), 40)
    s.scatter(["bones", "mossy_rock", "log"], 12, (60, 60, W - 60, H - 40), 90)
    s.tint = [0.84, 0.92, 0.78]
    s.weather = "rain"
    s.particles = "spores"
    return s


def ice_caverns():
    s = Stage("ice_caverns", "snow", 303)
    for r in ((0, 0, W, 80), (0, H - 64, W, H), (0, 0, 64, H), (W - 64, 0, W, H)):
        s.fill("ice_wall", *r)
    s.fill_where("ice_wall", blob(460, 180, 120, 70, 0.2, 1))
    s.fill_where("ice_wall", blob(1300, 640, 110, 50, 0.2, 2))
    s.fill_where("ice_wall", blob(1100, 160, 70, 50, 0.2, 3))
    for cx, cy, rx, ry, seed in ((300, 560, 170, 90, 4), (1220, 330, 180, 90, 5), (780, 640, 110, 50, 6)):
        s.fill_where("ice", blob(cx, cy, rx * 1.35, ry * 1.45, 0.08, seed))
        s.fill_where("frozen_water", blob(cx, cy, rx, ry, 0.08, seed))
    s.scatter(["ice_spike", "ice_block"], 26, (80, 100, W - 80, H - 80), 70)
    s.scatter(["snow_pine", "snow_rock", "stalagmite"], 22, (80, 100, W - 80, H - 80), 70)
    s.scatter(["crystal_cluster_blue"], 5, (100, 120, W - 100, H - 100), 200)
    s.tint = [0.86, 0.92, 1.0]
    s.particles = "snow"
    return s


def ancient_ruins():
    s = Stage("ancient_ruins", "grass", 304)
    courts = [(160, 120, 560, 400), (880, 80, 1360, 320), (720, 480, 1200, 720), (160, 520, 480, 720)]
    for r in courts:
        s.fill("ruin_floor", *r)
    s.fill("ruin_floor", 560, 240, 880, 288)   # old roads between the courts
    s.fill("ruin_floor", 944, 320, 992, 480)
    s.fill("ruin_floor", 480, 592, 720, 640)
    # broken walls around each court, with gaps to walk through
    for x0, y0, x1, y1 in courts:
        for x in range(x0, x1, 16):
            for y in (y0, y1 - 16):
                if s.rng.random() < 0.55 and not (abs(x - (x0 + x1) // 2) < 64):
                    s.fill("ruin_wall", x, y, x + 16, y + 16)
        for y in range(y0 + 16, y1 - 16, 16):
            for x in (x0, x1 - 16):
                if s.rng.random() < 0.45 and not (abs(y - (y0 + y1) // 2) < 48):
                    s.fill("ruin_wall", x, y, x + 16, y + 16)
    for x0, y0, x1, y1 in courts:
        for x in range(x0 + 48, x1 - 32, 96):
            s.prop("ruin_column" if (x // 96) % 2 else "ruin_column_b", x, y0 + 56)
            s.prop("ruin_column_b" if (x // 96) % 2 else "ruin_column", x, y1 - 40)
    s.prop("obelisk", 1120, 200)
    s.prop("statue_broken", 960, 600)
    s.prop("statue_broken", 360, 260)
    s.scatter(["rubble", "vine_rock", "fern"], 30, (40, 40, W - 40, H - 30), 60)
    s.scatter(["tree", "bush"], 14, (40, 40, W - 40, H - 30), 110)
    s.tint = [1.0, 0.96, 0.86]
    s.particles = "dust"
    return s


def forgotten_crypt():
    s = Stage("forgotten_crypt", "crypt_floor", 305)
    for r in ((0, 0, W, 96), (0, H - 80, W, H), (0, 0, 80, H), (W - 80, 0, W, H)):
        s.fill("dark_wall", *r)
    # burial chambers off a long central hall
    for x in (240, 560, 1040, 1360):
        s.fill("dark_wall", x, 96, x + 32, 272)
        s.fill("dark_wall", x, 496, x + 32, H - 80)
    s.fill("dark_wall", 80, 272, 240, 304)
    s.fill("dark_wall", 1392, 272, W - 80, 304)
    s.fill("dark_wall", 80, 464, 240, 496)
    s.fill("dark_wall", 1392, 464, W - 80, 496)
    for cx in (160, 400, 720, 1200, 1460):
        for y in (150, 210):
            s.prop("tomb", cx, y)
        for y in (560, 640):
            s.prop("gravestone" if (cx // 80) % 2 else "gravestone_cross", cx - 30, y)
            s.prop("gravestone_cross" if (cx // 80) % 2 else "gravestone", cx + 30, y)
    for x in range(160, W - 120, 160):
        s.prop("candelabra_night", x, 330)
        s.prop("candelabra_night", x + 80, 450)
    s.scatter(["skull_pile", "bones", "candles"], 30, (100, 110, W - 100, H - 100), 56)
    s.tint = [0.76, 0.74, 0.88]
    s.particles = "dust"
    return s


def lich_inferno():
    s = Stage("lich_inferno", "necro_floor", 306)
    cx, cy = SPAWN
    # a broken ring of soul fire around the hall, with gaps to cross
    def on_ring(x, y, r, width):
        d = math.hypot(x - cx, (y - cy) * 1.6)
        a = math.degrees(math.atan2(y - cy, x - cx)) % 360
        return abs(d - r) < width and int(a // 30) % 3 != 0
    s.fill_where("soul_fire", lambda x, y: on_ring(x, y, 300, 14))
    s.fill_where("soul_fire", lambda x, y: on_ring(x, y, 560, 16))
    s.fill_where("dark_wall", lambda x, y: x < 48 or x > W - 48 or y < 48 or y > H - 48)
    for k in range(8):
        a = math.radians(k * 45 + 22)
        s.prop("necro_obelisk", cx + 200 * math.cos(a), cy + 125 * math.sin(a) + 20)
    for k in range(12):
        a = math.radians(k * 30)
        s.prop("soul_brazier", cx + 430 * math.cos(a), cy + 270 * math.sin(a) + 12)
    s.scatter(["bone_spikes", "skull_pile", "bones"], 34, (70, 70, W - 70, H - 60), 64)
    s.tint = [0.92, 0.84, 1.0]
    s.particles = "souls"
    return s


STAGES = [dark_forest, poison_swamp, ice_caverns, ancient_ruins, forgotten_crypt, lich_inferno]


def main():
    os.makedirs(LAYOUTS, exist_ok=True)
    for build in STAGES:
        stage = build()
        stage.save()
        print(build.__name__, "props", len(stage.props))


if __name__ == "__main__":
    main()
