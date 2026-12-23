#!/usr/bin/env python3
"""Builds the monsters, vocations and outfits whose drawings came as a few still poses.

The poses of each one are in tools/sprites/stills/<name>.png (native_pixels.py
makes them from the picture). puppet_mobs/ has a class for each monster, which
says how the poses follow each other and moves by hand (puppet.py) what was not
drawn. The sheets have the same layout as the ones of build_mob_sheets.py.

Usage: python3 tools/sprites/build_puppet_mobs.py [name...]
"""
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
from build_boss_frames import ROOT, grid_frames  # noqa: E402
from puppet_mobs.dragons import BoneDragon, ShadowDragon  # noqa: E402
from puppet_mobs.dwarves import DwarfGeomancer, DwarfKing, DwarfSoldier, DwarfWarrior, ForgeDwarf  # noqa: E402
from puppet_mobs.elves import ElfRaider, FrostElf, FrostLancer  # noqa: E402
from puppet_mobs.giant_ant import GiantAnt  # noqa: E402
from puppet_mobs.golems import OreGolem, StoneGolem, StoneKing  # noqa: E402
from puppet_mobs.great_bosses import BoneKing, CrimsonKnight, FrostKing, GlassAngel, JadeArchbishop, ShadowKing, WingedDemon  # noqa: E402
from puppet_mobs.horned_beasts import AbyssDemon, LavaBehemoth  # noqa: E402
from puppet_mobs.ice_bears import FrostBear, FrostRider, FrostShaman  # noqa: E402
from puppet_mobs.jackals import Jackal, ShadowJackal  # noqa: E402
from puppet_mobs.lords import EvilTree, ForestElder, StormLord, TwinTitan  # noqa: E402
from puppet_mobs.mages import LichMage, ReaperMage  # noqa: E402
from puppet_mobs.mob import DIRS  # noqa: E402
from puppet_mobs.orcs import FireOrcKnight, FireOrcShaman, OrcArcher, OrcChief, OrcShaman, OrcWarrior  # noqa: E402
from puppet_mobs.outfits import CelestialArcher, HoodedArcher, ShadowKnight, SpectralArcher  # noqa: E402
from puppet_mobs.sea_folk import AbyssShark, CoralCrab, DrownedKing, Fishman, Hammerhead, TidePriestess  # noqa: E402
from puppet_mobs.shadow_mantis import ShadowMantis  # noqa: E402
from puppet_mobs.shadow_wolf import ShadowWolf  # noqa: E402
from puppet_mobs.skeletons import HornedSkeleton, SkeletonArcher, SkeletonWarrior  # noqa: E402
from puppet_mobs.slimes import BloodSlime, BubbleSlime, KnightSlime  # noqa: E402

MOBS = {"shadowwolf": ShadowWolf, "skeletonwarrior": SkeletonWarrior, "reapermage": ReaperMage,
        "bonedragon": BoneDragon, "shadowdragon": ShadowDragon,
        "hornedskeleton": HornedSkeleton, "skeletonarcher": SkeletonArcher, "lich": LichMage, "shadowmantis": ShadowMantis,
        "frostbear": FrostBear, "frostshaman": FrostShaman, "frostrider": FrostRider,
        "orcwarrior": OrcWarrior, "orcarcher": OrcArcher, "orcshaman": OrcShaman, "orc_chief": OrcChief,
        "fireorcknight": FireOrcKnight, "fireorcshaman": FireOrcShaman,
        "dwarfsoldier": DwarfSoldier, "dwarfwarrior": DwarfWarrior, "dwarfgeomancer": DwarfGeomancer, "forgedwarf": ForgeDwarf, "dwarf_king": DwarfKing,
        "lavabehemoth": LavaBehemoth, "abyssdemon": AbyssDemon,
        "elfraider": ElfRaider, "frostelf": FrostElf, "frostlancer": FrostLancer, "giantant": GiantAnt,
        "bubbleslime": BubbleSlime, "bloodslime": BloodSlime, "knightslime": KnightSlime,
        "stonegolem": StoneGolem, "jackal": Jackal, "shadowjackal": ShadowJackal,
        "fishman": Fishman, "coralcrab": CoralCrab, "tidepriestess": TidePriestess, "hammerhead": Hammerhead, "abyssshark": AbyssShark,
        "drowned_king": DrownedKing,
        "ore_golem": OreGolem, "stone_king": StoneKing,
        "shadow_king": ShadowKing, "frost_king": FrostKing, "glass_angel": GlassAngel, "winged_demon": WingedDemon, "jade_archbishop": JadeArchbishop, "bone_king": BoneKing, "crimson_knight": CrimsonKnight, "storm_lord": StormLord, "twin_titan": TwinTitan, "forest_elder": ForestElder, "evil_tree": EvilTree,
        "knight": ShadowKnight, "paladin": HoodedArcher,
        "arqueiro_espectral": SpectralArcher, "arqueiro_celeste": CelestialArcher}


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
            layout[anim] = (lines, len(sides["down"]), anim in mob.LOOPS, mob.SPEED[anim])
        target = mob.SHEET.format(name)
        (Path(ROOT) / target).parent.mkdir(exist_ok=True)
        sheet.save(Path(ROOT) / target, optimize=True)
        grid_frames("res://" + mob.FRAMES.format(name), "res://" + target, size, layout)
        print(name, sheet.size)


if __name__ == "__main__":
    main()
