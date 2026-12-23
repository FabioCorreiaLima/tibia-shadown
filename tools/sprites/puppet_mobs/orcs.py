"""The orcs: with an axe, with a bow, with a staff, and the two of fire."""
from puppet_mobs.mages import Mage
from puppet_mobs.mob import Archer, Axeman, dyed_metal
from puppet_mobs.skeletons import Swordsman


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


class OrcChief(OrcWarrior):
    """The boss of the camp: the warrior in armour painted red."""
    SHEET = "entities/bosses/sprites/{0}.png"
    FRAMES = "entities/bosses/animations/{0}.tres"
    WAR_PAINT = ((0.95, 14), (0.4, 0), (0.38, 0))

    @classmethod
    def repaired(cls, *rows):
        return super().repaired(*([dyed_metal(image, cls.WAR_PAINT) for image in row] for row in rows))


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


class FireOrcKnight(Swordsman):
    STILL = "fireorcknight"
    SIZE, GROUND = 160, (80, 112)
    SPEED = Swordsman.SPEED | {"walk": 9.0}
    MIDDLE = {"down": 39.0, "right": 34.0, "up": 32.0}
    ATTACK_MIDDLE = (37.0, 34.0, 34.0, 31.0)
    ATTACK = (0, 0, 0, 1, 2, 2, 3, 3)
    ARM = {"down": [(-1, 0), (-1, 30), (12, 44), (16, 50), (27, 50), (27, 40), (22, 34), (21, 20), (14, 12), (10, 0)],
           "up": [(46, 50), (58, 50), (62, 30), (75, 22), (75, 0), (66, 0), (55, 17), (53, 24), (49, 34), (46, 42)]}
    SHOULDER = {"down": (22, 48), "up": (51, 48)}
    PAULDRON = {"down": [(15, 60), (31, 60), (31, 43), (15, 43)], "up": [(43, 60), (58, 60), (58, 43), (43, 43)]}

    @staticmethod
    def repaired(front, side, back, attack):
        # The first side drawing and the last one from behind have no sword.
        return front, [side[1], side[2], side[3], side[2]], [back[0], back[2], back[0], back[2]], attack


class FireOrcShaman(Mage):
    STILL = "fireorcshaman"
    SIZE, GROUND = 144, (72, 104)
    MIDDLE = {"down": 24.0, "right": 29.0, "up": 23.0}
    ATTACK_MIDDLE = (31.0, 32.0, 31.0, 31.0)
    ATTACK = (0, 0, 1, 1, 2, 2, 3, 3)
    ORB = {"down": (49, 64), "up": (50, 64)}
    BURST = (55, 30)
    SPELL = OrcShaman.SPELL
