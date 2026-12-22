#!/usr/bin/env python3
"""Copies the effect sheets the game plays out of the Mira Forge packs into
effects/sprites/spells/<name>.png and effects/sprites/portals/<name>.png: one
row of square frames, 12 fps.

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
PORTALS_OUT = os.path.join(ROOT, "effects", "sprites", "portals")

SMALL = [
    # bolts, drawn pointing right
    "steel_projectile", "arcane_projectile", "plasma_projectile", "void_projectile",
    "fireball", "ice_shard", "spark_orb", "arcane_missile",
    "steel_charged", "arcane_charged", "plasma_charged", "void_charged",
    # the burst where a bolt leaves
    "steel_muzzle_flash", "arcane_muzzle_flash", "plasma_muzzle_flash", "void_muzzle_flash",
    # pieces of a ring
    "flame_pillar", "ice_spikes", "crackle", "acid_splash", "steel_impact", "void_impact", "flame_pillar_fade",
    # what a spell leaves on the ground
    "burning_ground", "frost_crystal", "snow_swirl", "spark_fountain", "acid_drip",
]
LARGE = [
    "fire_burst", "fire_explosion", "ice_shatter", "ice_burst", "frost_nova", "thunder_burst", "storm_ring",
    "lightning_strike", "void_collapse", "rune_ring", "poison_cloud", "acid_puddle", "plasma_impact", "arcane_impact",
    "holy_hit", "arcane_hit", "frost_hit", "nature_hit", "chain_arc",
    # power gathering, and how the big ones fade
    "fire_windup", "ice_windup", "lightning_windup", "arcane_windup",
    "frost_nova_fade", "storm_ring_fade", "rune_ring_fade",
]
SHIELDS = ["arcane", "frost", "holy", "nature"]
AURAS = ["heal", "haste", "strength_up", "burn", "freeze", "poison", "stun", "weaken"]
GROUNDED = ("flame_pillar", "flame_pillar_fade", "burning_ground", "frost_crystal", "ice_spikes", "acid_splash", "lightning_strike", "acid_puddle", "flame_pillar_large", "ice_spikes_large")

# Portals pack: <theme>_portal and the like, one file per part.
THEMES = ["arcane", "verdant", "ember", "tide"]
RIFTS = ["starlit", "abyssal", "ichor", "solar"]
WARNINGS = ["danger", "toxic", "hexed", "frostbite"]
GLYPHS = 3


def find(zips, name, size):
    found = glob.glob(os.path.join(zips, "**", f"{size}x{size}", name + ".png"), recursive=True)
    assert len(found) == 1, (name, found)
    return Image.open(found[0]).convert("RGBA")


def build_portals(zips):
    parts = [(f"{t}_portal", ("open", "idle", "close")) for t in THEMES]
    parts += [(f"{r}_rift", ("open", "idle", "close")) for r in RIFTS]
    parts += [(f"{w}_spawn", ("warning", "pop")) for w in WARNINGS]
    parts += [("prism_blink", ("blink_in",))]
    jobs = {f"{name}_{part}": find(zips, f"{name}_64x64_{part}_strip", 64) for name, among in parts for part in among}
    for t in THEMES:
        for name in (f"{t}_rune_circle", f"{t}_teleport"):
            jobs[name] = find(zips, name + "_64x64_sheet", 64)
        # One row per glyph; the countdown lights the first three.
        glyphs = find(zips, f"{t}_runes_32x32_sheet", 32)
        for i in range(GLYPHS):
            jobs[f"{t}_rune_{i + 1}"] = glyphs.crop((0, i * 32, glyphs.width, (i + 1) * 32))
    os.makedirs(PORTALS_OUT, exist_ok=True)
    for name, img in jobs.items():
        assert img.width % img.height == 0, (name, img.size)
        img.save(os.path.join(PORTALS_OUT, name + ".png"), optimize=True)
    print(len(jobs), "portal sheets")


def main():
    zips = sys.argv[1]
    jobs = [(n, n, 32) for n in SMALL] + [(n, n, 64) for n in LARGE]
    jobs += [("flame_pillar_large", "flame_pillar", 64), ("ice_spikes_large", "ice_spikes", 64), ("steel_blast", "steel_impact", 64), ("void_blast", "void_impact", 64)]
    jobs += [(f"{s}_{part}", f"{s}_{part}", 64) for s in SHIELDS for part in ("raise", "bubble", "break")]
    jobs += [(f"{a}_{part}", f"{a}_{part}", 64) for a in AURAS for part in ("start", "loop", "end")]
    os.makedirs(OUT, exist_ok=True)
    for name, source, size in jobs:
        img = find(zips, f"{source}_{size}x{size}_sheet", size)
        assert img.height == size and img.width % size == 0, (name, img.size)
        if name in GROUNDED:
            a = np.array(img)
            rows = np.nonzero(a[..., 3].any(axis=1))[0]
            gap = size - 1 - rows.max()
            img = Image.fromarray(np.roll(a, gap, axis=0))
        img.save(os.path.join(OUT, name + ".png"), optimize=True)
    print(len(jobs), "sheets")
    build_portals(zips)


if __name__ == "__main__":
    main()
