"""The orcs: with an axe, with a bow and with a staff."""
from puppet_mobs.mages import Mage
from puppet_mobs.mob import Archer, Axeman


class OrcWarrior(Axeman):
    STILL = "orcwarrior"
    SIZE, GROUND = 144, (72, 104)
    SPEED = Axeman.SPEED | {"walk": 9.0}
    MIDDLE = {"down": 38.0, "right": 34.0, "up": 36.0}
    ATTACK_MIDDLE = (35.0, 31.0, 31.0, 35.0)
    ATTACK = (0, 0, 0, 1, 2, 2, 3, 3)

    @staticmethod
    def repaired(front, side, back, attack):
        # In two side drawings the shield hides the axe.
        return [front[0], front[1], front[0], front[2]], [side[1], side[3], side[1], side[3]], [back[0], back[1], back[0], back[2]], attack


class OrcArcher(Archer):
    STILL = "orcarcher"
    SIZE, GROUND = 144, (72, 104)
    SPEED = Archer.SPEED | {"walk": 9.0}
    MIDDLE = {"down": 30.0, "right": 34.0, "up": 37.0}
    ATTACK_MIDDLE = (32.0, 31.0, 32.0, 31.0)
    WALK = (0, 2, 1, 3, 0, 2, 1, 3)
    CRUMB = 0  # the string of the bow is drawn in dots

    @staticmethod
    def repaired(front, side, back, attack):
        # From the front and from behind two drawings make the steps.
        return [front[0], front[2], front[1], front[1]], side, [back[0], back[0], back[1], back[1]], attack


class OrcShaman(Mage):
    STILL = "orcshaman"
    SIZE, GROUND = 144, (72, 104)
    MIDDLE = {"down": 38.0, "right": 34.0, "up": 30.0}
    ATTACK_MIDDLE = (34.0, 32.0, 34.0, 37.0)
    ATTACK = (0, 0, 1, 1, 2, 2, 3, 3)
    ORB = {"down": (71, 54), "up": (66, 22)}
    BURST = (55, 12)
    SPELL = ((0, 0, 0), (0, 1, 0), (0, 2, 0), (0, 1, 0), (0, -2, 1), (0, -1, 1), (0, 0, 0), (0, 0, 0))

    @staticmethod
    def repaired(front, side, back, attack):
        # The first front drawing and the last one from behind hold the staff upright.
        return [front[1], front[2], front[1], front[2]], side, [back[0], back[1], back[0], back[1]], attack
