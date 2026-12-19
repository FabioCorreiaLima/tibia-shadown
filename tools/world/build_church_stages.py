#!/usr/bin/env python3
"""Paints the five church stages and writes their layouts.

For each stage this writes
  world/stages/church/art/<id>_ground.png   the floor, walls and painted details
  world/stages/church/layouts/<id>.json     where each prop stands and what blocks
The props are reusable prefabs (world/prefabs/props/, written by
build_prefabs.py from PROP_ART below).  ChurchStage
(world/stages/church/church_stage.gd) reads the layout at run time.

The art is drawn from simple shapes in church_art.py, in the style of the
town square and church Fabio showed: cobbles, a white church with a blue
roof, blue carpet with gold marks, wooden pews, statues and candles.

Run from the repository root:  python3 tools/world/build_church_stages.py
"""
import json
import os
import random
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
import church_art as art  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "world", "stages", "church")
ART = os.path.join(OUT, "art")
LAYOUTS = os.path.join(OUT, "layouts")

W, H = 96 * art.T, 48 * art.T          # arena size in pixels
ORIGIN = (-320, -176)                   # where the arena's top-left sits in the world
SPAWN = (633 - ORIGIN[0], 351 - ORIGIN[1])  # the player's start, kept clear

# Props used here, turned into prefabs by build_prefabs.py:
# name -> (drawing, solid footprint (width, height, lift above the base) or None)
PROP_ART = {
    "church": (lambda: art.church_facade(), (272, 128, 22)),
    "tree": (art.tree, (18, 10, 2)),
    "lamp": (lambda: art.lamp_post(), (6, 6, 0)),
    "lamp_night": (lambda: art.lamp_post(art.NIGHT), (6, 6, 0)),
    "banner": (lambda: art.banner_pole(), (6, 6, 0)),
    "fountain": (art.fountain, (60, 22, 2)),
    "flowers": (art.flower_bed, (36, 10, 0)),
    "hedge": (lambda: art.hedge(48), (46, 14, 0)),
    "hedge_long": (lambda: art.hedge(96), (94, 14, 0)),
    "pew": (lambda: art.pew(), (70, 14, 2)),
    "pew_broken": (lambda: art.pew(art.NIGHT, True), (40, 12, 2)),
    "candelabra": (lambda: art.candelabra(), (10, 6, 0)),
    "candelabra_night": (lambda: art.candelabra(art.NIGHT), (10, 6, 0)),
    "plant": (art.potted_plant, (16, 8, 0)),
    "altar": (lambda: art.altar_basin(), (40, 20, 0)),
    "altar_night": (lambda: art.altar_basin(art.NIGHT), (40, 20, 0)),
    "column": (lambda: art.column(), (20, 10, 0)),
    "rubble": (art.rubble, None),
    "tomb": (art.coffin_tomb, (38, 16, 0)),
    "statue_broken": (art.broken_statue, (28, 12, 0)),
}
for _kind in ("sword", "axe", "bow", "staff", "shield", "book"):
    PROP_ART["statue_" + _kind] = ((lambda k=_kind: art.statue(k)), (28, 12, 0))
STATUES = ["statue_sword", "statue_axe", "statue_bow", "statue_staff", "statue_shield", "statue_book"]


class Stage:
    def __init__(self, sid, pal, seed):
        self.id = sid
        self.pal = pal
        self.rng = random.Random(seed)
        self.img = Image.new("RGBA", (W, H), (0, 0, 0, 255))
        self.props = []
        self.walls = []
        self.tint = None
        self.weather = None    # "rain": rain over the screen with its sound
        self.particles = None  # floating specks: dust, embers, fireflies, snow...

    def prop(self, name, x, y):
        # never put a prop on the player's start
        if abs(x - SPAWN[0]) < 40 and abs(y - SPAWN[1]) < 40:
            return
        self.props.append({"name": name, "x": int(x), "y": int(y)})

    def wall(self, x, y, w, h):
        self.walls.append([int(x), int(y), int(w), int(h)])

    def border(self, top=16, side=16, bottom=16):
        self.wall(0, 0, W, top)
        self.wall(0, H - bottom, W, bottom)
        self.wall(0, 0, side, H)
        self.wall(W - side, 0, side, H)

    def paste(self, sprite, x, y):
        """Paints a prop into the floor (for things on walls)."""
        self.img.alpha_composite(sprite, (int(x - sprite.width // 2), int(y - sprite.height)))

    def save(self):
        self.img.convert("RGB").save(os.path.join(ART, f"{self.id}_ground.png"), optimize=True)
        layout = {
            "id": self.id,
            "size": [W, H],
            "origin": list(ORIGIN),
            "ground": f"res://world/stages/church/art/{self.id}_ground.png",
            "props": self.props,
            "walls": self.walls,
        }
        if self.tint:
            layout["tint"] = self.tint
        if self.weather:
            layout["weather"] = self.weather
        if self.particles:
            layout["particles"] = self.particles
        with open(os.path.join(LAYOUTS, f"{self.id}.json"), "w", encoding="utf-8") as fh:
            json.dump(layout, fh, indent=1)


def interior_shell(s, top=80):
    """Floor, a tall top wall with banners, and thin side and bottom walls."""
    art.paint_floor(s.img, (0, 0, W, H), s.pal, s.rng)
    art.paint_wall(s.img, (0, 0, W, top), s.pal, s.rng)
    art.paint_wall(s.img, (0, top, 16, H), s.pal, s.rng, trim=False)
    art.paint_wall(s.img, (W - 16, top, W, H), s.pal, s.rng, trim=False)
    art.paint_wall(s.img, (0, H - 16, W, H), s.pal, s.rng, trim=False)
    s.border(top=top - 6)
    blue = (40, 72, 196) if s.pal is art.DAY else (96, 28, 90)
    for x in range(64, W - 32, 128):
        s.paste(art.wall_banner(s.pal, blue), x, top - 12)


# ------------------------------------------------------------------ stages
def praca_da_capela():
    s = Stage("praca_da_capela", art.DAY, 101)
    art.paint_grass(s.img, (0, 0, W, H), s.pal, s.rng)
    art.paint_cobble(s.img, (112, 216, W - 112, H - 48), s.pal, s.rng)
    s.border()
    cx = W // 2
    s.prop("church", cx, 238)
    for x in (100, 230, 360, W - 360, W - 230, W - 100):
        s.prop("tree", x, 150 + s.rng.randint(-14, 14))
    for y in range(300, H - 40, 130):
        s.prop("tree", 56, y + s.rng.randint(-10, 10))
        s.prop("tree", W - 56, y + s.rng.randint(-10, 10))
    for x in range(200, W - 150, 220):
        s.prop("lamp", x, 252)
        s.prop("lamp", x + 40, H - 64)
    for x in (cx - 190, cx + 190):
        s.prop("banner", x, 300)
    for x in (300, W - 300):
        s.prop("banner", x, 520)
    s.prop("fountain", cx, 560)
    for x in (cx - 120, cx + 120):
        s.prop("flowers", x, 600)
    for x, y in ((180, 420), (W - 180, 420), (420, 660), (W - 420, 660)):
        s.prop("flowers", x, y)
    s.particles = "petals"
    return s


def nave_da_catedral():
    s = Stage("nave_da_catedral", art.DAY, 202)
    interior_shell(s)
    cx = W // 2
    # the raised altar area at the top
    art.paint_floor(s.img, (cx - 240, 80, cx + 240, 176), dict(s.pal, floor=[(148, 152, 160), (156, 160, 168)]), s.rng)
    art.paint_wall(s.img, (cx - 240, 170, cx + 240, 180), s.pal, s.rng)
    art.paint_carpet(s.img, (cx - 26, 176, cx + 26, H - 16), s.pal)
    art.paint_rune(s.img, (cx, 620), 22, (90, 200, 255, 255))
    for x in (cx - 120, cx + 120):
        s.prop("altar", x, 168)
    for x in (cx - 200, cx - 40, cx + 40, cx + 200):
        s.prop("candelabra", x, 150)
    for x in (cx - 228, cx + 228):
        s.prop("plant", x, 160)
    # pews in two blocks, with aisles between rows
    for y in range(270, H - 60, 84):
        for x in (cx - 300, cx - 160, cx + 160, cx + 300):
            s.prop("pew", x, y)
    # statues and candles along the side walls
    kinds = iter(STATUES * 2)
    for y in range(250, H - 60, 150):
        s.prop(next(kinds), 56, y)
        s.prop(next(kinds), W - 56, y)
        s.prop("candelabra", 92, y + 6)
        s.prop("candelabra", W - 92, y + 6)
    for y in range(180, H - 40, 300):
        s.prop("plant", 40, y)
        s.prop("plant", W - 40, y)
    for x in (128, 384, W - 384, W - 128):
        s.prop("column", x, 112)
    s.tint = [1.0, 0.90, 0.78]
    s.particles = "dust"
    return s


def claustro_dos_monges():
    s = Stage("claustro_dos_monges", art.DAY, 303)
    interior_shell(s, top=64)
    g0, g1 = (240, 200), (W - 240, H - 150)
    art.paint_grass(s.img, (g0[0], g0[1], g1[0], g1[1]), s.pal, s.rng)
    art.paint_cobble(s.img, (W // 2 - 40, g0[1], W // 2 + 40, g1[1]), s.pal, s.rng)
    art.paint_cobble(s.img, (g0[0], (g0[1] + g1[1]) // 2 - 32, g1[0], (g0[1] + g1[1]) // 2 + 32), s.pal, s.rng)
    # arcade of columns around the garden, with gaps to walk through
    for x in range(g0[0] - 24, g1[0] + 40, 96):
        if abs(x - W // 2) > 60:
            s.prop("column", x, g0[1] - 8)
            s.prop("column", x, g1[1] + 30)
    for y in range(g0[1] + 60, g1[1], 110):
        if abs(y - (g0[1] + g1[1]) // 2) > 50:
            s.prop("column", g0[0] - 24, y)
            s.prop("column", g1[0] + 24, y)
    mid = ((g0[0] + g1[0]) // 2, (g0[1] + g1[1]) // 2)
    s.prop("fountain", mid[0], mid[1] + 24)
    for x in (g0[0] + 70, g1[0] - 70):
        for y in (g0[1] + 60, g1[1] - 20):
            s.prop("tree", x, y)
    for x in (mid[0] - 220, mid[0] + 220):
        s.prop("hedge_long", x, g0[1] + 70)
        s.prop("hedge_long", x, g1[1] - 40)
    for x in (mid[0] - 120, mid[0] + 120):
        s.prop("flowers", x, mid[1] - 60)
        s.prop("flowers", x, mid[1] + 110)
    for x in range(120, W - 80, 220):
        s.prop("plant", x, 100)
        s.prop("plant", x + 60, H - 34)
    for y in range(160, H - 60, 160):
        s.prop("statue_book", 48, y)
        s.prop("statue_staff", W - 48, y)
    s.tint = [0.80, 0.86, 0.86]
    s.weather = "rain"
    return s


def salao_das_estatuas():
    s = Stage("salao_das_estatuas", art.DAY, 404)
    interior_shell(s)
    cx, cy = W // 2, 400
    art.paint_carpet(s.img, (cx - 26, 80, cx + 26, H - 16), s.pal)
    art.paint_carpet(s.img, (16, cy - 24, W - 16, cy + 24), s.pal, vertical=False)
    art.paint_rune(s.img, (cx, cy), 30, (90, 200, 255, 255))
    for x in (cx - 380, cx + 380):
        art.paint_rune(s.img, (x, cy), 18, (120, 160, 255, 255))
    kinds = 0
    for row_y in (230, 330, 540, 650):
        for x in range(120, W - 80, 150):
            if abs(x - cx) < 90:
                continue
            s.prop(STATUES[kinds % len(STATUES)], x, row_y)
            kinds += 1
            if row_y in (230, 650):
                s.prop("candelabra", x + 44, row_y)
    for x in (128, 384, 640, W - 640, W - 384, W - 128):
        s.prop("column", x, 112)
    for x in (cx - 90, cx + 90):
        s.prop("altar", x, 150)
    s.tint = [0.80, 0.86, 1.0]
    s.particles = "dust"
    return s


def catedral_profanada():
    s = Stage("catedral_profanada", art.NIGHT, 505)
    interior_shell(s)
    s.tint = [0.82, 0.76, 0.92]
    cx = W // 2
    art.paint_carpet(s.img, (cx - 26, 176, cx + 26, H - 16), s.pal)
    for _ in range(46):
        art.paint_crack(s.img, (s.rng.randint(40, W - 40), s.rng.randint(100, H - 30)), s.rng, s.rng.randint(18, 50))
    art.paint_rune(s.img, (cx, 470), 40, (150, 255, 140, 255))
    art.paint_rune(s.img, (cx, 470), 20, (200, 90, 220, 255))
    for x in (cx - 130, cx + 130):
        s.prop("altar_night", x, 168)
    for x in (cx - 210, cx - 60, cx + 60, cx + 210):
        s.prop("candelabra_night", x, 150)
    for i, y in enumerate(range(270, H - 60, 96)):
        for j, x in enumerate((cx - 300, cx - 160, cx + 160, cx + 300)):
            if (i + j) % 3 == 0:
                continue  # some pews are gone
            s.prop("pew_broken" if (i * 3 + j) % 2 else "pew", x, y)
    for y in range(250, H - 60, 160):
        s.prop("statue_broken", 56, y)
        s.prop("tomb", W - 64, y)
        s.prop("candelabra_night", 92, y + 30)
        s.prop("candelabra_night", W - 108, y + 30)
    for _ in range(14):
        s.prop("rubble", s.rng.randint(120, W - 120), s.rng.randint(200, H - 40))
    s.particles = "souls"
    return s


STAGES = [praca_da_capela, nave_da_catedral, claustro_dos_monges, salao_das_estatuas, catedral_profanada]


def main():
    for folder in (ART, LAYOUTS):
        os.makedirs(folder, exist_ok=True)
    for build in STAGES:
        build().save()
    print("church stages written:", [b.__name__ for b in STAGES])


if __name__ == "__main__":
    main()
