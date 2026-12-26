#!/usr/bin/env python3
"""Draws the field of each class (SpellOrbit), from the vortex Fabio drew for
the sorcerer: abilities/spells/<class>/effects/power_field.png, one square frame.

Usage: python3 tools/sprites/build_spell_fields.py
"""
import os

import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "abilities", "spells"))
## The frame where the vortex is whole.
WHOLE = 3
## From the darkest to the lightest part: how light, and its color there.
COLORS = {
    "knight": [(0.0, (50, 5, 10)), (0.35, (130, 15, 20)), (0.65, (220, 50, 40)), (1.0, (255, 220, 200))],
    "paladin": [(0.0, (190, 120, 20)), (0.35, (240, 180, 40)), (0.65, (255, 225, 100)), (1.0, (255, 255, 230))],
    "druid": [(0.0, (10, 40, 20)), (0.35, (30, 110, 40)), (0.65, (110, 200, 60)), (1.0, (235, 255, 190))],
}


def recolored(vortex, colors):
    light = vortex[..., :3] @ [0.3, 0.59, 0.11]
    light /= light.max()
    steps = [step for step, _ in colors]
    channels = [np.interp(light, steps, [color[i] for _, color in colors]) for i in range(3)]
    return Image.fromarray(np.dstack([*channels, vortex[..., 3]]).astype(np.uint8), "RGBA")


def main():
    sheet = Image.open(os.path.join(ROOT, "sorcerer", "effects", "shadow_vortex.png")).convert("RGBA")
    side = sheet.height
    whole = sheet.crop((WHOLE * side, 0, (WHOLE + 1) * side, side))
    fields = {"sorcerer": whole}
    for vocation, colors in COLORS.items():
        fields[vocation] = recolored(np.asarray(whole).astype(float), colors)
    for vocation, field in fields.items():
        field.save(os.path.join(ROOT, vocation, "effects", "power_field.png"))
    print(f"{len(fields)} fields written")


if __name__ == "__main__":
    main()
