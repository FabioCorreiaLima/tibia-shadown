"""An ant as big as a man."""
from puppet_mobs.mob import DrawnMob


class GiantAnt(DrawnMob):
    STILL = "giantant"
    SIZE, GROUND = 144, (72, 104)
    CRUMB = 0  # the thin antennae are drawn in dots
    SPEED = DrawnMob.SPEED | {"walk": 14.0}
    MIDDLE = {"down": 36.0, "right": 40.0, "up": 35.0}
    ATTACK_MIDDLE = (40.0, 40.0, 40.0, 40.0)
    ATTACK = (0, 0, 0, 1, 2, 2, 3, 3)
