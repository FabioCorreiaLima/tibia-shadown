"""The elves: two with an axe in each hand and one with a lance on a horse."""
from puppet_mobs.dragons import Dragon
from puppet_mobs.skeletons import Swordsman


class TwoAxes(Swordsman):
    """Seen from the front and from behind one of the axes gives the blow."""
    SIZE, GROUND = 144, (72, 104)
    SPEED = Swordsman.SPEED | {"walk": 9.0}
    ATTACK = (0, 0, 0, 1, 2, 2, 3, 3)
    ARM = {"down": [(-1, 0), (-1, 38), (10, 42), (13, 48), (24, 50), (26, 43), (21, 36), (18, 27), (16, 20), (16, 0)],
           "up": [(45, 50), (56, 50), (59, 42), (62, 37), (73, 37), (73, 0), (55, 0), (55, 20), (51, 27), (48, 38), (45, 44)]}
    SHOULDER = {"down": (21, 46), "up": (50, 46)}
    PAULDRON = {"down": [(14, 64), (28, 64), (28, 47), (14, 47)], "up": [(42, 64), (57, 64), (57, 47), (42, 47)]}


class ElfRaider(TwoAxes):
    STILL = "elfraider"
    MIDDLE = {"down": 36.0, "right": 31.0, "up": 35.0}
    ATTACK_MIDDLE = (30.0, 30.0, 29.0, 30.0)


class FrostElf(TwoAxes):
    STILL = "frostelf"
    MIDDLE = {"down": 36.0, "right": 26.0, "up": 35.0}
    ATTACK_MIDDLE = (31.0, 25.0, 24.0, 29.0)


class FrostLancer(Dragon):
    STILL = "frostlancer"
    SIZE, GROUND = 144, (72, 104)
    MIDDLE = {"down": 22.0, "right": 37.0, "up": 17.0}
    ATTACK_MIDDLE = (32.0, 38.0, 39.0, 37.0)
    ATTACK = (0, 0, 0, 1, 2, 2, 2, 3)
