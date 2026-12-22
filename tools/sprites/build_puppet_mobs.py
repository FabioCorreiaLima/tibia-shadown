#!/usr/bin/env python3
"""Builds the monsters whose drawings came as a few still poses.

The poses of each one are in tools/sprites/stills/<name>.png (native_pixels.py
makes them from the picture). puppet_mobs/ has a class for each monster, which
says how the poses follow each other and moves by hand (puppet.py) what was not
drawn. The sheets have the same layout as the ones of build_mob_sheets.py.

Usage: python3 tools/sprites/build_puppet_mobs.py [family...]
"""
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
from build_boss_frames import ROOT, grid_frames  # noqa: E402
from puppet_mobs.dragons import BoneDragon, ShadowDragon  # noqa: E402
from puppet_mobs.mages import LichMage, ReaperMage  # noqa: E402
from puppet_mobs.mob import DIRS  # noqa: E402
from puppet_mobs.shadow_mantis import ShadowMantis  # noqa: E402
from puppet_mobs.shadow_wolf import ShadowWolf  # noqa: E402
from puppet_mobs.skeletons import HornedSkeleton, SkeletonArcher, SkeletonWarrior  # noqa: E402

MOBS = {"shadowwolf": ShadowWolf, "skeletonwarrior": SkeletonWarrior, "reapermage": ReaperMage,
        "bonedragon": BoneDragon, "shadowdragon": ShadowDragon,
        "hornedskeleton": HornedSkeleton, "skeletonarcher": SkeletonArcher, "lich": LichMage, "shadowmantis": ShadowMantis}


def main():
    for name in sys.argv[1:] or MOBS:
        mob = MOBS[name]()
        rows, size = mob.rows(), mob.SIZE
        columns = max(len(frames) for sides in rows.values() for frames in sides.values())
        sheet = Image.new("RGBA", (columns * size, len(rows) * len(DIRS) * size))
        layout = {}
        for a, (anim, sides) in enumerate(rows.items()):
            lines = {side: a * len(DIRS) + d for d, side in enumerate(DIRS)}
            for side, line in lines.items():
                for i, frame in enumerate(sides[side]):
                    sheet.paste(frame, (i * size, line * size))
            layout[anim] = (lines, len(sides["down"]), anim != "hitflash", mob.SPEED[anim])
        sheet.save(Path(ROOT) / f"entities/enemies/sprites/{name}.png", optimize=True)
        grid_frames(f"res://entities/enemies/animations/{name}.tres", f"res://entities/enemies/sprites/{name}.png", size, layout)
        print(name, sheet.size)


if __name__ == "__main__":
    main()
