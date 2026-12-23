"""The bears of the ice stages: with an axe, with a staff and on a dragon."""
from puppet_mobs.dragons import Dragon
from puppet_mobs.mages import Mage
from puppet_mobs.mob import Axeman, with_feet, with_pointed_end


class FrostBear(Axeman):
    STILL = "frostbear"
    SIZE, GROUND = 144, (72, 104)
    SPEED = Axeman.SPEED | {"walk": 8.0}
    MIDDLE = {"down": 39.0, "right": 35.0, "up": 36.0}
    ATTACK_MIDDLE = (36.0, 30.0, 30.0, 34.0)
    ATTACK = (0, 0, 0, 2, 1, 1, 3, 3)

    @staticmethod
    def repaired(front, side, back, attack):
        # The axe changes hands from one drawing to the next: every step keeps
        # the axe of the first and takes only the feet of the second.
        step = with_feet(front[0], front[1], (20, 57, 11, 2))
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

    @staticmethod
    def repaired(front, side, back, attack):
        return front, side, back, [attack[0], *(with_pointed_end(image, 9) for image in attack[1:])]
