"""An insect that walks like a man and tears with its claws."""
from puppet_mobs.mob import DrawnMob


class ShadowMantis(DrawnMob):
    STILL = "shadow_mantis"
    SIZE, GROUND = 144, (72, 108)
    CRUMB = 0  # the thin antennae are drawn in dots
    SPEED = DrawnMob.SPEED | {"walk": 9.0}
    MIDDLE = {"down": 33.0, "right": 38.0, "up": 33.0}
    ATTACK_MIDDLE = (33.0, 37.0, 27.0, 31.0)
    WALK = (0, 1, 2, 3, 0, 1, 2, 3)
    ATTACK = (0, 1, 1, 1, 2, 3, 3, 0)
