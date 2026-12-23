"""The dwarves: with a sword, with an axe, with a staff and with the hammer of the forge."""
import numpy as np
from PIL import Image

from puppet_mobs.mages import Mage
from puppet_mobs.mob import DrawnMob, with_feet
from puppet_mobs.skeletons import Swordsman


class DwarfSoldier(DrawnMob):
    """Seen from the front and from behind the sword is up in the first drawings and down in the last."""
    STILL = "dwarfsoldier"
    SIZE, GROUND = 144, (72, 104)
    SPEED = DrawnMob.SPEED | {"walk": 8.0}
    MIDDLE = {"down": 35.0, "right": 25.0, "up": 33.0}
    ATTACK_MIDDLE = (32.0, 23.0, 24.0, 23.0)
    ATTACK = (0, 0, 0, 1, 2, 2, 3, 3)
    WALK = (0, 1, 2, 1, 0, 1, 2, 1)
    LUNGE = ((-1, 0.98, 0), (-3, 0.96, 0), (-4, 0.95, 0), (0, 1.0, 0), (4, 1.06, 3), (5, 1.07, 3), (3, 1.03, 3), (1, 1.0, 0))

    @staticmethod
    def repaired(front, side, back, attack):
        return [front[0], front[1], front[0], front[2]], side, [back[0], back[1], back[0], back[2]], attack


class DwarfWarrior(Swordsman):
    STILL = "dwarfwarrior"
    SIZE, GROUND = 144, (72, 104)
    SPEED = Swordsman.SPEED | {"walk": 8.0}
    MIDDLE = {"down": 34.0, "right": 28.0, "up": 33.0}
    ATTACK_MIDDLE = (39.0, 33.0, 22.0, 28.0)
    ATTACK = (0, 0, 1, 1, 2, 2, 2, 3)
    ARM = {"down": [(-1, 0), (-1, 30), (8, 40), (12, 47), (20, 47), (21, 40), (20, 30), (18, 20), (13, 14), (13, 0)],
           "up": [(46, 48), (57, 48), (62, 40), (71, 40), (71, 0), (50, 0), (49, 14), (49, 28), (48, 36)]}
    SHOULDER = {"down": (18, 46), "up": (51, 46)}
    PAULDRON = {"down": [(13, 54), (25, 54), (25, 42), (13, 42)], "up": [(42, 52), (56, 52), (56, 42), (42, 42)]}

    @staticmethod
    def repaired(front, side, back, attack):
        # The last drawing of the attack lifts the axe again: it rests instead.
        return front, side, [back[0], back[1], back[0], back[3]], [*attack[:3], side[0]]


class ForgeDwarf(Swordsman):
    STILL = "forgedwarf"
    SIZE, GROUND = 160, (80, 112)
    SPEED = Swordsman.SPEED | {"walk": 8.0}
    MIDDLE = {"down": 41.0, "right": 25.0, "up": 35.0}
    ATTACK_MIDDLE = (42.0, 25.0, 25.0, 25.0)
    ATTACK = (0, 0, 0, 1, 2, 2, 2, 3)
    ARM = {"down": [(-1, 0), (-1, 50), (10, 48), (14, 46), (24, 46), (25, 38), (24, 28), (22, 18), (16, 8), (10, 0)],
           "up": [(50, 44), (62, 44), (62, 56), (77, 56), (77, 0), (52, 0), (53, 14), (55, 20), (52, 32)]}
    SHOULDER = {"down": (22, 46), "up": (54, 44)}
    PAULDRON = {"down": [(14, 58), (29, 58), (29, 42), (14, 42)], "up": [(47, 57), (61, 57), (61, 42), (47, 42)]}

    @staticmethod
    def repaired(front, side, back, attack):
        # Each front drawing holds the shield and the hammer in another way:
        # the steps keep the first and take only the feet of the second. The
        # last drawing of the attack changes the hammer of hand: it rests instead.
        step = with_feet(front[0], front[1], (22, 57, 11, -10))
        return [front[0], step] * 2, side, [back[0], back[3]] * 2, [*attack[:3], side[0]]


class DwarfKing(ForgeDwarf):
    """The boss of the fortress: the forge dwarf in armour of gold."""
    SHEET = "entities/bosses/sprites/{0}.png"
    FRAMES = "entities/bosses/animations/{0}.tres"

    @classmethod
    def repaired(cls, *rows):
        return super().repaired(*([cls._gilded(image) for image in row] for row in rows))

    @staticmethod
    def _gilded(image):
        """What is grey turns to gold."""
        a = np.array(image).astype(float)
        light = a[..., :3].max(axis=2)
        grey = light - a[..., :3].min(axis=2) < 0.3 * light
        for channel, (share, lift) in enumerate(((1.5, 22), (1.12, 6), (0.5, 0))):
            a[grey, channel] = np.clip(light[grey] * share + lift * (light[grey] > 40), 0, 255)
        return Image.fromarray(a.astype(np.uint8))


class DwarfGeomancer(Mage):
    STILL = "dwarfgeomancer"
    SIZE, GROUND = 144, (72, 104)
    MIDDLE = {"down": 34.0, "right": 30.0, "up": 26.0}
    ATTACK_MIDDLE = (31.0, 31.0, 31.0, 31.0)
    ATTACK = (0, 0, 1, 1, 2, 2, 3, 3)
    ORB = {"down": (8, 63), "up": (50, 64)}
    BURST = (54, 28)
    SPELL = ((0, 0, 0), (0, 1, 0), (0, 2, 0), (0, 1, 0), (0, -2, 1), (0, -1, 1), (0, 0, 0), (0, 0, 0))

    @classmethod
    def repaired(cls, *rows):
        return [[cls._golden(image) for image in row] for row in rows]

    @staticmethod
    def _golden(image):
        """The light of the crystal came mixed with the pink behind it."""
        a = np.array(image).astype(int)
        red, green, blue = a[..., 0], a[..., 1], a[..., 2]
        pink = (red > 170) & (red > green + 20) & (blue > green - 12)
        a[pink, 1] = (red[pink] * 0.9).astype(int)
        a[pink, 2] = (red[pink] * 0.62).astype(int)
        return Image.fromarray(a.astype(np.uint8))
