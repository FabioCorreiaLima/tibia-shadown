"""The bears of the ice stages: with an axe, with a staff and on a dragon."""
import numpy as np
from PIL import Image

from puppet_mobs.dragons import Dragon
from puppet_mobs.mages import Mage
from puppet_mobs.mob import Axeman


class FrostBear(Axeman):
    STILL = "frostbear"
    SIZE, GROUND = 144, (72, 104)
    SPEED = Axeman.SPEED | {"walk": 8.0}
    MIDDLE = {"down": 39.0, "right": 35.0, "up": 36.0}
    ATTACK_MIDDLE = (36.0, 30.0, 30.0, 34.0)
    ATTACK = (0, 0, 0, 2, 1, 1, 3, 3)
    FEET = (20, 57, 11, 2)  # left, right and top of the feet, and how far the second drawing is

    @classmethod
    def repaired(cls, front, side, back, attack):
        # The axe changes hands from one drawing to the next: every step keeps
        # the axe of the first and takes only the feet of the second.
        left, right, top, off = cls.FEET
        step = front[0].copy()
        feet = front[1].crop((left + off, front[1].height - top, right + off, front[1].height))
        step.paste(feet, (left, step.height - top))
        return [front[0], step, front[0], front[2]], side, [back[0], back[1], back[0], back[2]], attack


class FrostShaman(Mage):
    STILL = "frostshaman"
    SIZE, GROUND = 144, (72, 104)
    MIDDLE = {"down": 28.0, "right": 33.0, "up": 39.0}
    ATTACK_MIDDLE = (37.0, 34.0, 34.0, 35.0)
    ATTACK = (0, 0, 1, 1, 2, 2, 3, 3)
    ORB = {"down": (56, 64), "up": (10, 64)}
    BURST = (50, 28)
    SPELL = ((0, 0, 0), (0, 1, 0), (0, 2, 0), (0, 1, 0), (0, -2, 1), (0, -1, 1), (0, 0, 0), (0, 0, 0))

    @staticmethod
    def repaired(front, side, back, attack):
        # Only the first side drawing holds the staff upright.
        return front, [side[1], side[2], side[3], side[2]], back, attack


class FrostRider(Dragon):
    STILL = "frostrider"
    SIZE, GROUND = 160, (80, 112)
    MIDDLE = {"down": 41.0, "right": 40.0, "up": 40.0}
    ATTACK_MIDDLE = (39.0, 36.0, 36.0, 38.0)
    ATTACK = (0, 0, 1, 1, 2, 2, 3, 3)
    TIP = 9  # columns of the breath that end in a point

    @classmethod
    def repaired(cls, front, side, back, attack):
        return front, side, back, [attack[0], *(cls._pointed(image) for image in attack[1:])]

    @classmethod
    def _pointed(cls, image):
        """The picture cuts the breath in a straight line: here it ends in a point."""
        a = np.array(image)
        lines = np.flatnonzero(a[:, -1, 3])
        middle, half = (lines[0] + lines[-1]) / 2, max((lines[-1] - lines[0]) / 2, 1)
        for x in range(1, cls.TIP + 1):
            far = np.abs(np.arange(len(a)) - middle) > half * (x - 1) / cls.TIP
            near = np.abs(np.arange(len(a)) - middle) <= half + 2
            a[far & near, -x] = 0
        return Image.fromarray(a)
