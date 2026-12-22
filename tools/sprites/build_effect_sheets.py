#!/usr/bin/env python3
"""Copies the effect sheets the game plays out of the Mira Forge packs into
effects/sprites/spells/<name>.png: one row of square frames, 12 fps.

Bolts and the pieces of a ring use the 32 px version, blasts, shields and
auras the 64 px one. Sheets that stand on the ground lose the empty rows under
their base, so SpellVisuals can put the base on the spot.

Usage: python3 tools/sprites/build_effect_sheets.py <unpacked zips dir>
"""
import glob
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "effects", "sprites", "spells")

SMALL = [
    # bolts, drawn pointing right
    "steel_projectile", "arcane_projectile", "plasma_projectile", "void_projectile",
    "fireball", "ice_shard", "spark_orb", "arcane_missile",
    # pieces of a ring
    "flame_pillar", "ice_spikes", "crackle", "acid_splash", "steel_impact", "void_impact",
]
LARGE = [
    "fire_burst", "fire_explosion", "ice_shatter", "ice_burst", "frost_nova", "thunder_burst", "storm_ring",
    "lightning_strike", "void_collapse", "rune_ring", "poison_cloud", "acid_puddle", "plasma_impact", "arcane_impact",
    "holy_hit",
]
SHIELDS = ["arcane", "frost", "holy", "nature"]
AURAS = ["heal", "haste", "strength_up"]
GROUNDED = ("flame_pillar", "ice_spikes", "acid_splash", "lightning_strike", "acid_puddle", "flame_pillar_large", "ice_spikes_large")


def main():
    zips = sys.argv[1]
    jobs = [(n, n, 32) for n in SMALL] + [(n, n, 64) for n in LARGE]
    jobs += [("flame_pillar_large", "flame_pillar", 64), ("ice_spikes_large", "ice_spikes", 64), ("steel_blast", "steel_impact", 64), ("void_blast", "void_impact", 64)]
    jobs += [(f"{s}_{part}", f"{s}_{part}", 64) for s in SHIELDS for part in ("raise", "bubble", "break")]
    jobs += [(f"{a}_{part}", f"{a}_{part}", 64) for a in AURAS for part in ("start", "loop", "end")]
    os.makedirs(OUT, exist_ok=True)
    for name, source, size in jobs:
        found = glob.glob(os.path.join(zips, "**", f"{size}x{size}", f"{source}_{size}x{size}_sheet.png"), recursive=True)
        assert len(found) == 1, (name, found)
        img = Image.open(found[0]).convert("RGBA")
        assert img.height == size and img.width % size == 0, (name, img.size)
        if name in GROUNDED:
            a = np.array(img)
            rows = np.nonzero(a[..., 3].any(axis=1))[0]
            gap = size - 1 - rows.max()
            img = Image.fromarray(np.roll(a, gap, axis=0))
        img.save(os.path.join(OUT, name + ".png"), optimize=True)
    print(len(jobs), "sheets")


if __name__ == "__main__":
    main()
