"""The big beasts that fight with their claws. Seen from the front and from
behind, the blow is the arm turning around the shoulder, as with a sword."""
from puppet_mobs.skeletons import Swordsman


class HornedBeast(Swordsman):
    SIZE, GROUND = 160, (80, 112)
    SPEED = Swordsman.SPEED | {"walk": 8.0}


class LavaBehemoth(HornedBeast):
    STILL = "lavabehemoth"
    MIDDLE = {"down": 36.0, "right": 42.0, "up": 36.0}
    ATTACK_MIDDLE = (40.0, 39.0, 36.0, 39.0)
    ATTACK = (0, 0, 0, 1, 2, 2, 3, 3)
    ARM = {"down": [(-1, 8), (-1, 47), (8, 47), (12, 44), (20, 44), (20, 36), (16, 28), (17, 8)],
           "up": [(73, 13), (73, 47), (64, 47), (60, 44), (52, 44), (52, 36), (56, 28), (56, 13)]}
    SHOULDER = {"down": (15, 43), "up": (57, 43)}
    PAULDRON = {"down": [(8, 66), (24, 66), (24, 41), (8, 41)], "up": [(48, 66), (64, 66), (64, 41), (48, 41)]}


class AbyssDemon(HornedBeast):
    STILL = "abyssdemon"
    MIDDLE = {"down": 35.0, "right": 39.0, "up": 33.0}
    ATTACK_MIDDLE = (38.0, 32.0, 38.0, 37.0)
    ATTACK = (0, 0, 0, 0, 1, 1, 2, 3)
    ARM = {"down": [(-1, 10), (-1, 44), (6, 46), (10, 44), (18, 44), (18, 34), (15, 26), (15, 10)],
           "up": [(69, 14), (69, 44), (62, 46), (57, 44), (49, 44), (49, 34), (52, 26), (52, 14)]}
    SHOULDER = {"down": (14, 44), "up": (54, 44)}
    PAULDRON = {"down": [(6, 62), (21, 62), (21, 42), (6, 42)], "up": [(46, 62), (61, 62), (61, 42), (46, 42)]}
