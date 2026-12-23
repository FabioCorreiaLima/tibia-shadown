"""The slimes with drawings of their own: they squash and stretch as they go."""
from puppet_mobs.mob import DrawnMob, Pose, wave, without


class Slime(DrawnMob):
    """MIDDLE has the x of the feet in each drawing, because the body of a slime
    has no still part to line them up by."""
    SIZE, GROUND = 144, (72, 104)
    SPEED = DrawnMob.SPEED | {"walk": 9.0}
    CRUMB = 0  # the drops fly loose
    WALK = (0, 1, 2, 3, 0, 1, 2, 3)
    BOUNCES = ()  # the sides with one good drawing: the hop is made here
    LUNGE = ((-1, 0.98, 0), (-3, 0.95, 0), (-4, 0.93, 0), (0, 1.0, 0), (4, 1.08, 0), (5, 1.09, 0), (3, 1.03, 0), (1, 1.0, 0))

    @staticmethod
    def aligned(row, middle):
        return [Pose(image, (x, image.height)) for image, x in zip(row, middle)]

    def walk(self, side, turn):
        if side not in self.BOUNCES:
            return super().walk(side, turn)
        hop = wave(turn * 2)
        return self.poses[side][0].draw(self, scale=(1.0 - 0.06 * hop, 1.0 + 0.08 * hop), by=(0, -round(3 * max(0.0, hop))))


class BubbleSlime(Slime):
    STILL = "bubbleslime"
    MIDDLE = {"down": (28, 26, 28, 30), "right": (28, 30, 34, 36), "up": (28, 26, 26, 28)}
    ATTACK_MIDDLE = (29.0, 26.0, 24.0, 28.0)
    ATTACK = (0, 0, 0, 1, 1, 2, 3, 3)
    LUNGE = ((-1, 1.0, 0), (-2, 1.0, 3), (-3, 0.97, 3), (0, 1.0, 1), (3, 1.05, 1), (4, 1.05, 2), (2, 1.0, 3), (0, 1.0, 0))


class BloodSlime(Slime):
    """The other drawings of the front look to the side."""
    STILL = "bloodslime"
    MIDDLE = {"down": (30,), "right": (35, 38, 38, 36), "up": (30,)}
    ATTACK_MIDDLE = (34.0, 35.0, 36.0, 35.0)
    ATTACK = (0, 0, 0, 0, 1, 1, 2, 3)
    BOUNCES = ("down", "up")


class KnightSlime(Slime):
    """The helmet has horns only in some drawings: it stays without them."""
    STILL = "knightslime"
    MIDDLE = {"down": (34,), "right": (27, 27, 27, 27), "up": (35,)}
    ATTACK_MIDDLE = (31.0, 33.0, 29.0, 29.0)
    ATTACK = (0, 0, 0, 1, 2, 2, 3, 3)
    BOUNCES = ("down", "up")
    HORNS = ((0, 22, 42, 58), (48, 70, 42, 58))

    @classmethod
    def repaired(cls, front, side, back, attack):
        whole = front[1]
        for horn in cls.HORNS:
            whole = without(whole, horn)
        return [whole], [side[0], side[1]] * 2, back, attack
