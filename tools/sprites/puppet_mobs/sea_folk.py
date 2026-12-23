"""Who lives in the Templo Submerso, and the king they follow."""
from puppet_mobs.lords import Lord
from puppet_mobs.mages import Mage
from puppet_mobs.mob import DrawnMob, wave, without


class Fishman(DrawnMob):
    STILL = "fishman"
    SIZE, GROUND = 160, (80, 112)
    WALK = (0, 1, 3, 2)
    MIDDLE = {"down": 27.0, "right": 26.0, "up": 26.0}
    ATTACK_MIDDLE = (46.0, 32.0, 42.0, 24.0)
    ATTACK = (0, 0, 0, 1, 2, 2, 3, 3)


class CoralCrab(DrawnMob):
    STILL = "coralcrab"
    SIZE, GROUND = 144, (72, 104)
    WALK = (0, 1, 2, 3, 0, 1, 2, 3)
    MIDDLE = {"down": 40.0, "right": 38.0, "up": 40.0}
    ATTACK_MIDDLE = (40.0, 38.0, 40.0, 38.0)
    ATTACK = (0, 0, 0, 1, 1, 2, 2, 3)


class TidePriestess(Mage):
    STILL = "tidepriestess"
    SIZE, GROUND = 144, (72, 104)
    WALK = (0, 1, 2, 3)
    CRUMB = 0  # drops fly from the staff
    MIDDLE = {"down": 30.0, "right": 32.0, "up": 36.0}
    ATTACK_MIDDLE = (31.0, 30.0, 35.0, 32.0)
    ATTACK = (0, 0, 1, 1, 2, 2, 3, 3)
    ORB = {"down": (58, 59), "up": (62, 68)}
    BURST = (78, 0)
    SPELL = ((0, 0, 0), (0, -1, 0), (0, -2, 0), (0, -1, 0), (0, 2, 1), (0, 2, 1), (0, 1, 0), (0, 0, 0))
    # From behind she was drawn with a staff in each hand: the one she has to
    # the right in the other rows stays.
    SECOND_STAFF = ((0, 17, 42, 75), (0, 18, 20, 30))

    @classmethod
    def repaired(cls, front, side, back, attack):
        back = back[:2]  # in the other two the staff that stays has no orb
        for box in cls.SECOND_STAFF:
            back = [without(image, box) for image in back]
        return front, side, back * 2, [*attack[:3], side[0]]


class Hammerhead(DrawnMob):
    STILL = "hammerhead"
    SIZE, GROUND = 160, (80, 112)
    CRUMB = 0  # drops fly from the blow
    MIDDLE = {"down": 35.0, "right": 42.0, "up": 35.0}
    ATTACK_MIDDLE = (41.0, 33.0, 35.0, 31.0)
    ATTACK = (0, 0, 0, 1, 2, 2, 3, 3)


class AbyssShark(DrawnMob):
    """It swims a little above the ground."""
    STILL = "abyssshark"
    SIZE, GROUND = 160, (80, 104)
    CRUMB = 0
    MIDDLE = {"down": 43.0, "right": 47.0, "up": 40.0}
    ATTACK_MIDDLE = (47.0, 46.0, 48.0, 47.0)
    ATTACK = (0, 0, 0, 1, 2, 2, 3, 3)
    WAVE = 20  # how far the wave of the bite goes below the shark

    def __init__(self):
        super().__init__()
        bite = self.attack_poses[2]
        bite.feet = (bite.feet[0], bite.feet[1] - self.WAVE)

    def walk(self, side, turn):
        return self.poses[side][int(turn * len(self.WALK))].draw(self, by=(0, round(2 * wave(turn))))


class DrownedKing(Lord):
    STILL = "drowned_king"
    HOVER = 0
    MIDDLE = {"down": 38.0, "right": 38.0, "up": 32.0}
    ATTACK_MIDDLE = (42.0, 42.0, 38.0, 38.0)
    ATTACK = (0, 0, 0, 0, 1, 2, 2, 3)

    @staticmethod
    def repaired(front, side, back, attack):
        # The last drawing of the attack has drops of the wave before it.
        return front, side, back, [*attack[:3], side[0]]
