"""The characters of the players: the look of a vocation and the outfits with
their own drawing. They are drawn bigger than the 64 pixel characters:
Outfits.DRAWN_SCALE brings them to size, and GROUND puts the feet where a 64
pixel character has them after that."""
from puppet_mobs.mob import DrawnMob, Pose, drawings
from puppet_mobs.skeletons import Swordsman


class Character:
    LOOPS = ("idle", "walk")
    SIZE, GROUND = 160, (80, 98)
    SPEED = {"idle": 6.0, "walk": 9.0, "attack": 16.0, "hitflash": 14.0}
    WALK = (0, 1, 2, 3, 0, 1, 2, 3)


class Vocation(Character):
    SHEET = "entities/player/sprites/{0}.png"
    FRAMES = "entities/player/animations/{0}.tres"


class Outfit(Character):
    SHEET = "entities/player/outfits/{0}/{0}.png"
    FRAMES = "entities/player/outfits/{0}/{0}.tres"


class ShadowKnight(Vocation, Swordsman):
    STILL = "shadow_knight"
    MIDDLE = {"down": 40.0, "right": 36.0, "up": 20.0}
    ATTACK_MIDDLE = (39.0, 40.0, 35.0, 34.0)
    ATTACK = (0, 1, 1, 2, 2, 3, 3, 0)
    ARM = {"down": [(-1, 0), (-1, 30), (20, 40), (21, 43), (30, 43), (28, 36), (25, 26), (24, 19), (16, 0)],
           "up": [(31, 43), (40, 43), (41, 30), (62, 30), (62, 0), (44, 9), (36, 18), (34, 24), (33, 32), (31, 38)]}
    SHOULDER = {"down": (27, 43), "up": (34, 43)}
    PAULDRON = {"down": [(19, 56), (32, 56), (32, 41), (19, 41)], "up": [(29, 56), (41, 56), (41, 41), (29, 41)]}

    @staticmethod
    def repaired(front, side, back, attack):
        # From behind, the plume jumps to the other side in every second drawing.
        return front, side, [back[0], back[0], back[2], back[2]], attack


class Archer(DrawnMob):
    """Seen from the front and from behind it leans back and lets go."""
    LUNGE = ((0, 1.0, 0), (-1, 0.98, 0), (-2, 0.97, 0), (-2, 0.97, 0), (2, 1.03, 0), (2, 1.02, 0), (1, 1.0, 0), (0, 1.0, 0))
    CRUMB = 0  # the string of the bow is drawn in dots


class SpectralArcher(Outfit, Archer):
    STILL = "spectral_archer"
    MIDDLE = {"down": 22.0, "right": 34.0, "up": 34.0}
    ATTACK_MIDDLE = (31.0, 32.0, 32.0, 32.0)


class CelestialArcher(Outfit, Archer):
    STILL = "celestial_archer"
    MIDDLE = {"down": 21.0, "right": 29.0, "up": 19.0}
    ATTACK_MIDDLE = (30.0, 30.0, 30.0, 30.0)


class HoodedArcher(Vocation, Archer):
    """Three drawings to each side: front, back, two rows to the right, left and
    a row bringing the bow up."""
    STILL = "hooded_archer"
    MIDDLE = {"down": 23.0, "right": 20.0, "up": 29.0}
    ATTACK_MIDDLE = (21.0, 23.0, 21.0)
    WALK = (0, 1, 1, 0, 2, 3, 3, 2)
    ATTACK = (0, 0, 1, 1, 1, 2, 2, 0)

    def __init__(self):
        front, back, side, other_side, _left, attack = drawings(self.STILL, 6, 3)
        self.poses = {name: self.aligned(row, self.MIDDLE[name]) for name, row in (
            ("down", [*front, front[1]]), ("right", [side[0], side[2], other_side[0], other_side[2]]), ("up", [*back, back[1]]))}
        self.attack_poses = [Pose(image, (x, image.height)) for image, x in zip(attack, self.ATTACK_MIDDLE)]
