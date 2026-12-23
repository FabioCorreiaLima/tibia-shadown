#!/usr/bin/env python3
"""Builds the Templo Submerso from the three pictures Fabio had drawn for it.

  floor.png   a flagstone floor with worn gold mosaic, 1254x1254
  walls.png   twelve pieces on magenta, 3 rows of 4: walls, arch, columns, statue, rail
  objects.png sixteen objects on magenta, 4 rows of 4: shells, corals, chest, altar...

It writes, for ChurchStage (world/stages/church/church_stage.gd):
  world/stages/wild/art/templo_submerso.png        halls, bridges, walls and light
  world/stages/wild/layouts/templo_submerso.json   props, and walls where there is no floor
  world/prefabs/props/sunken_*.tscn                the pieces that stand on the floor
The halls float over the deep: a wall follows the northern edge of each one, a
low rail the southern edge, and what isn't floor blocks the way.
The pictures themselves stay out of the repository.

Usage: python3 tools/world/build_sunken_temple.py <folder with the three pictures>
(then build_stage_previews.gd)
"""
import json
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "sprites"))
import build_pack_stages as painted  # noqa: E402
import build_prefabs as prefabs  # noqa: E402
import native_pixels  # noqa: E402
from build_wild_stages import H, W  # noqa: E402

STAGE = "templo_submerso"
STEP = 4            # pixels of the pictures that make one of the game
CAP = 18            # height of the stone on top of a wall
SIDE = 14           # width of a wall seen from above
OUTLINE = (12, 10, 16)

GOLD, SUN = (1.0, 0.74, 0.36), (0.42, 0.86, 1.0)
BLUE = (0.35, 0.72, 1.0)
# name -> (colour, height of the light as a share of the drawing)
LIGHTS = {"sunken_pearl": (GOLD, 0.88), "sunken_clam_open": (GOLD, 0.38), "sunken_brazier": (BLUE, 0.75), "sunken_crystals": (BLUE, 0.45)}
DIM = np.array([0.58, 0.66, 0.74])   # the floor away from every light

# name -> (row, column of the picture, solid footprint (width, height, lift) or None)
WALL_PROPS = {
    "sunken_pillar": (0, 2, (44, 18, 6)),
    "sunken_column": (1, 0, (44, 18, 6)),
    "sunken_column_broken": (1, 1, (44, 14, 4)),
    "sunken_column_fallen": (1, 2, (72, 20, 6)),
    "sunken_king": (1, 3, (62, 20, 4)),
}
OBJECTS = {
    "sunken_clam_open": (0, 0, (46, 14, 3)),
    "sunken_clam": (0, 1, (46, 14, 3)),
    "sunken_coral": (0, 2, (34, 10, 3)),
    "sunken_coral_fan": (0, 3, (28, 8, 3)),
    "sunken_seaweed": (1, 0, None),
    "sunken_chest": (1, 1, (52, 16, 4)),
    "sunken_amphora": (1, 2, (24, 10, 2)),
    "sunken_shards": (1, 3, None),
    "sunken_altar": (2, 0, (64, 22, 3)),
    "sunken_brazier": (2, 1, (36, 14, 3)),
    "sunken_crystals": (2, 2, (46, 12, 3)),
    "sunken_anchor": (2, 3, (42, 12, 3)),
    "sunken_fish_bones": (3, 0, None),
    "sunken_seahorse": (3, 1, (32, 14, 3)),
    "sunken_rocks": (3, 2, (56, 16, 3)),
    "sunken_bubbles": (3, 3, (32, 10, 3)),
}

# Halls: centre, half width, half height, corner cut. Bridges: x0, y0, x1, y1.
HALLS = [(633, 392, 232, 136, 88), (208, 312, 144, 120, 64), (1200, 312, 256, 152, 104),
         (256, 640, 176, 72, 40), (1010, 652, 180, 68, 40)]
BRIDGES = [(280, 336, 416, 432), (848, 312, 960, 400), (176, 416, 288, 584), (576, 512, 688, 640),
           (416, 624, 848, 704), (1088, 448, 1184, 600)]
PEARLS = [118, 208, 298, 520, 633, 746, 1000, 1130, 1270, 1400, 900, 1050]   # along the northern walls
# What stands where: the king's hall, then the others from the west.
PLACES = [("sunken_king", 1200, 212), ("sunken_altar", 1200, 272), ("sunken_brazier", 1130, 262), ("sunken_brazier", 1270, 262),
          ("sunken_column", 1060, 270), ("sunken_column", 1340, 270), ("sunken_column_broken", 1060, 410), ("sunken_column", 1340, 410),
          ("sunken_clam_open", 1410, 330), ("sunken_seahorse", 1000, 270), ("sunken_seahorse", 1420, 250), ("sunken_crystals", 1290, 440),
          ("sunken_column", 500, 330), ("sunken_column", 766, 330), ("sunken_column_broken", 500, 480), ("sunken_column", 766, 480),
          ("sunken_clam_open", 633, 290), ("sunken_brazier", 566, 288), ("sunken_brazier", 700, 288),
          ("sunken_chest", 206, 240), ("sunken_column_fallen", 270, 262), ("sunken_pillar", 108, 340), ("sunken_amphora", 150, 236), ("sunken_amphora", 126, 246),
          ("sunken_column_fallen", 176, 664), ("sunken_anchor", 340, 612), ("sunken_crystals", 110, 640), ("sunken_rocks", 380, 690),
          ("sunken_column_broken", 930, 672), ("sunken_seahorse", 1010, 612), ("sunken_clam", 1090, 680), ("sunken_anchor", 1150, 640),
          ("sunken_bubbles", 720, 650), ("sunken_bubbles", 540, 680)]
# Columns of a drowned city, far below: x, y of the foot, which piece.
SUNKEN_CITY = [(40, 90, 0), (440, 110, 1), (560, 60, 0), (770, 90, 1), (890, 190, 0), (1500, 420, 1), (1330, 600, 0), (1440, 700, 1),
               (1260, 740, 1), (480, 590, 1), (760, 600, 0), (40, 600, 1)]


def octagon(f, cx, cy, half_w, half_h, cut):
    """A hall with its corners cut, wider than it is deep."""
    dx, dy = np.abs(f.xs + 0.5 - cx), np.abs(f.ys + 0.5 - cy)
    corner = (dx - (half_w - cut)) * 0.6 + (dy - (half_h - cut * 0.6))
    return (dx < half_w) & (dy < half_h) & (corner < cut * 0.6)


def quilt(texture, rng, patch=104, overlap=28):
    """A floor as big as the map from pieces of the texture, each joined to its
    neighbours along the line where they differ least: no pattern to spot."""
    source = np.concatenate([np.concatenate([texture, texture], 1)] * 2).astype(np.int32)
    size, step = len(texture), patch - overlap
    out = np.zeros((H + patch, W + patch, 3), np.int32)
    for y in range(0, H, step):
        for x in range(0, W, step):
            old = out[y:y + patch, x:x + patch]
            tried = []
            for _ in range(260):
                sy, sx = rng.randrange(size), rng.randrange(size)
                new = source[sy:sy + patch, sx:sx + patch]
                cost = 0
                if x:
                    cost += np.square(new[::2, :overlap:2] - old[::2, :overlap:2]).sum()
                if y:
                    cost += np.square(new[:overlap:2, ::2] - old[:overlap:2, ::2]).sum()
                tried.append((cost, sy, sx))
            tried.sort()
            _, sy, sx = rng.choice(tried[:6])   # not always the best: that repeats itself
            best = source[sy:sy + patch, sx:sx + patch]
            take = np.ones((patch, patch), bool)
            gap = np.square(best - old).sum(axis=2)
            if x:
                take &= _after_seam(gap[:, :overlap], patch)
            if y:
                take &= _after_seam(gap[:overlap].T, patch).T
            old[take] = best[take]
    return out[:H, :W].astype(np.uint8)


def _after_seam(gap, patch):
    """Which pixels are past the cheapest way down this strip."""
    cost = gap.astype(float)
    for i in range(1, len(cost)):
        near = np.pad(cost[i - 1], 1, constant_values=np.inf)
        cost[i] += np.minimum(np.minimum(near[:-2], near[1:-1]), near[2:])
    at = int(cost[-1].argmin())
    take = np.ones((len(cost), patch), bool)
    for i in range(len(cost) - 1, -1, -1):
        take[i, :at] = False
        if i:
            low = max(at - 1, 0)
            at = low + int(cost[i - 1, low:at + 2].argmin())
    return take


def deep(f, columns):
    """The dark water under the halls, with the drowned city lost in it."""
    depth = f.noise(260, 4) * 0.55 + f.noise(30, 2) * 0.12 + f.np.random((H, W)) * 0.05 + 0.45
    # Light falls in slanted shafts from the surface.
    shaft = np.clip(np.sin((f.xs + f.ys * 0.45) / 61.0) + np.sin((f.xs + f.ys * 0.45) / 23.0) * 0.5 - 0.7, 0, 1)
    depth += shaft * np.clip(1 - f.ys / 620, 0, 1) * 0.35
    low, high = np.array((4, 10, 22)), np.array((15, 42, 66))
    px = (low + (np.clip(depth, 0, 1) * 9).round()[..., None] / 9 * (high - low)).astype(np.uint8)
    for x, y, which in SUNKEN_CITY:
        art = np.array(columns[which])
        faint = art.copy()
        faint[..., :3] = art[..., :3].mean(axis=2, keepdims=True) * (0.10, 0.22, 0.30) + (6, 16, 30)
        for c in range(art.shape[1]):
            put(px, faint[:, c], min(max(x + c - art.shape[1] // 2, 0), W - 1), y)
    return px


def put(px, column, x, bottom):
    """One column of a piece, standing on this line."""
    top = bottom - len(column)
    column = column[max(0, -top):]
    top = max(top, 0)
    spot = px[top:min(bottom, H), x]
    column = column[:len(spot)]
    solid = column[:, 3] > 0
    spot[solid] = column[solid, :3]


def runs(line):
    """Where each stretch of floor of a column begins and ends."""
    edges = np.flatnonzero(np.diff(np.concatenate([[0], line.astype(np.int8), [0]])))
    return zip(edges[::2], edges[1::2])


def raise_walls(px, floor, bridge, pieces):
    """The stone around the floor: what hangs below it, its sides, and the walls
    behind it. Each column of a wall stands on the edge, so walls follow the shape."""
    tall = np.concatenate([np.array(one)[:95, 4:-4] for one in pieces[0][:2]], axis=1)
    low = np.array(pieces[2][0])[:, 16:84]
    slab = np.rot90(np.array(pieces[0][1])[:CAP, 4:-4])[:, 2:2 + SIDE]
    ground = px.copy()
    edges = [(x, y0, y1) for x in range(W) for y0, y1 in runs(floor[:, x])]
    for x, _, y1 in edges:                                      # below the southern edge
        column = low[:, x % low.shape[1]]
        under = np.repeat(column[CAP + 6:-10], 2, axis=0).copy()
        fade = np.linspace(0.5, 0.06, len(under))[:, None]
        under[:, :3] = under[:, :3] * fade + np.array((6, 15, 31)) * (1 - fade)
        put(px, under, x, y1 + CAP + 20 + len(under))
        put(px, column[:CAP + 22], x, y1 + CAP + 22)
    px[floor] = ground[floor]                                   # it never hangs over another floor
    for x, y0, _ in sorted(edges, key=lambda e: e[1]):          # behind the northern edge
        low_here = bridge[y0, x]
        put(px, low[:, x % low.shape[1]] if low_here else tall[:, x % tall.shape[1]], x, y0 + 4)
    for y in range(H):                                          # the sides, seen from above
        for x0, x1 in runs(floor[y]):
            row = slab[y % len(slab)]
            for left, one in ((x0 - SIDE, row), (x1, row[::-1])):
                if left < 0 or left + SIDE > W or floor[y, left:left + SIDE].any():
                    continue
                px[y, left:left + SIDE] = one[:, :3]
                px[y, left] = px[y, left + SIDE - 1] = OUTLINE


def corner_pillars(px, floor, pillar):
    """A pillar where the wall of each hall turns to its side."""
    for cx, cy, half_w, half_h, cut in HALLS:
        for side in (-1, 1):
            x, y = cx + side * (half_w + 2), round(cy - half_h + cut * 0.6) + 16
            if floor[y - 8, x + side * 14]:
                continue
            for c in range(pillar.shape[1]):
                put(px, pillar[:, c], x - pillar.shape[1] // 2 + c, y)


def light(f, floor, spots):
    """How bright each pixel is: the dim of the deep plus every light on it."""
    total = np.ones((H, W, 3)) * DIM
    for x, y, reach, colour, power in spots:
        far = np.hypot(f.xs - x, (f.ys - y) * 1.35) / reach
        total += (np.clip(1 - far, 0, 1) ** 1.6)[..., None] * np.array(colour) * power
    # The sun through moving water: a net of bright lines on the floor.
    waves = np.abs(f.noise(70, 2)) + np.abs(f.noise(46, 2)) * 0.6
    net = np.clip(1 - waves * 9, 0, 1) * floor
    total += (net * 0.16)[..., None] * np.array(SUN)
    return total


def main():
    folder = sys.argv[1]
    pieces = native_pixels.figures(os.path.join(folder, "walls.png"), 3, 4, STEP)
    objects = native_pixels.figures(os.path.join(folder, "objects.png"), 4, 4, STEP)
    flags = native_pixels.native(np.array(Image.open(os.path.join(folder, "floor.png")).convert("RGB")), STEP).convert("RGB")
    flags = flags.crop((2, 2, flags.width - 2, flags.height - 2))   # the picture has a dark frame
    with open(os.path.join(prefabs.OUT, "catalog.json"), encoding="utf-8") as fh:
        catalog = json.load(fh)
    prefabs.LIGHTS.update({name: (colour, at, name == "sunken_brazier") for name, (colour, at) in LIGHTS.items()})
    prefabs.SWAY["sunken_seaweed"] = 0.05
    drawn = [(name, pieces[row][column], foot) for name, (row, column, foot) in WALL_PROPS.items()]
    drawn += [(name, objects[row][column], foot) for name, (row, column, foot) in OBJECTS.items()]
    for name, art, foot in drawn:
        art.save(os.path.join(prefabs.ART, name + ".png"), optimize=True)
        catalog[name] = prefabs.write_scene(name, art.width, art.height, foot)
        catalog[name]["source"] = "Fabio"
    # A pearl of the arch, hung this high on the walls.
    pearl = Image.new("RGBA", (15, 62))
    pearl.paste(pieces[0][3].crop((8, 15, 23, 30)), (0, 0))
    pearl.save(os.path.join(prefabs.ART, "sunken_pearl.png"), optimize=True)
    catalog["sunken_pearl"] = {**prefabs.write_scene("sunken_pearl", *pearl.size, None), "source": "Fabio"}
    with open(os.path.join(prefabs.OUT, "catalog.json"), "w", encoding="utf-8") as fh:
        json.dump(catalog, fh, indent=1, sort_keys=True)
    painted.CATALOG = catalog

    f = painted.Floor(413)
    halls = np.zeros((H, W), bool)
    for hall in HALLS:
        halls |= octagon(f, *hall)
    bridge = np.zeros((H, W), bool)
    for x0, y0, x1, y1 in BRIDGES:
        bridge[y0:y1, x0:x1] = True
    bridge &= ~halls
    floor = halls | bridge
    px = deep(f, pieces[1][:2])
    water = px.copy()
    px[floor] = quilt(np.array(flags), f.rng)[floor]
    raise_walls(px, floor, bridge, pieces)
    corner_pillars(px, floor, np.array(pieces[0][2]))
    on_floor = {x: [y0 for y0, _ in runs(floor[:, x])] for x in PEARLS}
    hung = [(x, y0) for x in PEARLS for y0 in on_floor[x] if not bridge[y0, x] and not floor[y0 - 90:y0, x].any()]
    spots = [(cx, cy + 10, half_w * 1.1, SUN, 0.55) for cx, cy, half_w, _, _ in HALLS]
    spots += [(x, y0 + 4, 120, GOLD, 0.95) for x, y0 in hung]
    spots += [(x, y, 90, LIGHTS[name][0], 0.6) for name, x, y in PLACES if name in LIGHTS]
    built = (px != water).any(axis=2)
    lit = px * np.where(built[..., None], light(f, floor, spots), 1.0)
    for x, y0 in hung:     # the pearls' own gold, or their light would look green on this stone
        far = np.hypot(f.xs - x, (f.ys - y0 + 10) * 1.2) / 110
        lit += (np.clip(1 - far, 0, 1) ** 2 * built)[..., None] * (74, 40, 4)
    f.px[:] = np.clip(lit, 0, 255)

    s = painted.Stage(STAGE, f, ~floor)
    for name, x, y in PLACES:
        s.prop(name, x, y)
    for x, y0 in hung:
        s.prop("sunken_pearl", x, y0 + 1, anywhere=True)
    s.scatter(["sunken_seaweed", "sunken_seaweed", "sunken_shards", "sunken_fish_bones"], 22, 34)
    s.scatter(["sunken_coral", "sunken_coral_fan", "sunken_amphora", "sunken_rocks", "sunken_bubbles"], 12, 52)
    s.extra = {"tint": [0.86, 0.96, 1.0], "particles": "bubbles"}
    s.save()


if __name__ == "__main__":
    main()
