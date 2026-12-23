"""The jackals: the one of the desert and the one in armour that guards tombs."""
from puppet_mobs.mob import DrawnMob


class Jackal(DrawnMob):
    STILL = "jackal"
    SIZE, GROUND = 144, (72, 104)
    WALK = (0, 1, 2, 3, 0, 1, 2, 3)
    MIDDLE = {"down": 24.0, "right": 42.0, "up": 14.0}
    ATTACK_MIDDLE = (40.0, 40.0, 40.0, 38.0)
    ATTACK = (0, 0, 0, 1, 2, 2, 3, 3)

    @staticmethod
    def repaired(front, side, back, attack):
        # The tail changes side in one drawing of the front and one of the back.
        return [front[0], front[3], front[2], front[2]], side, [back[0], back[1], back[2], back[2]], attack


class ShadowJackal(Jackal):
    STILL = "shadowjackal"
    MIDDLE = {"down": 17.0, "right": 40.0, "up": 15.0}
    ATTACK_MIDDLE = (40.0, 38.0, 36.0, 38.0)

    @staticmethod
    def repaired(*rows):
        return rows
