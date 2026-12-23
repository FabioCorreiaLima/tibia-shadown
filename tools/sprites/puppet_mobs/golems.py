"""What was made of stone and walks: the golems and the king of the statues."""
import numpy as np
from PIL import Image

from puppet_mobs.horned_beasts import HornedBeast


class StoneGolem(HornedBeast):
    STILL = "stonegolem"
    MIDDLE = {"down": 36.0, "right": 27.0, "up": 36.0}
    ATTACK_MIDDLE = (38.0, 30.0, 30.0, 33.0)
    ATTACK = (0, 0, 0, 1, 1, 2, 2, 3)
    ARM = {"down": [(-1, 7), (-1, 50), (12, 50), (18, 44), (18, 34), (16, 20), (16, 7)],
           "up": [(73, 7), (73, 50), (60, 50), (54, 44), (54, 34), (56, 20), (56, 7)]}
    SHOULDER = {"down": (14, 42), "up": (58, 42)}
    PAULDRON = {"down": [(6, 54), (22, 54), (22, 38), (6, 38)], "up": [(50, 54), (66, 54), (66, 38), (50, 38)]}


class OreGolem(HornedBeast):
    """The boss of the mine."""
    SHEET = "entities/bosses/sprites/{0}.png"
    FRAMES = "entities/bosses/animations/{0}.tres"
    STILL = "ore_golem"
    MIDDLE = {"down": 40.0, "right": 32.0, "up": 40.0}
    ATTACK_MIDDLE = (36.0, 31.0, 31.0, 40.0)
    ATTACK = (0, 0, 0, 0, 1, 1, 2, 3)
    ARM = {"down": [(-1, 8), (-1, 48), (10, 50), (20, 50), (22, 40), (20, 28), (19, 8)],
           "up": [(80, 8), (80, 48), (69, 50), (59, 50), (57, 40), (59, 28), (60, 8)]}
    SHOULDER = {"down": (17, 46), "up": (62, 46)}
    PAULDRON = {"down": [(8, 68), (26, 68), (26, 42), (8, 42)], "up": [(53, 68), (71, 68), (71, 42), (53, 42)]}


class StoneKing(HornedBeast):
    """The boss of the hall of statues."""
    SHEET = "entities/bosses/sprites/{0}.png"
    FRAMES = "entities/bosses/animations/{0}.tres"
    STILL = "stone_king"
    MIDDLE = {"down": 40.0, "right": 34.0, "up": 27.0}
    ATTACK_MIDDLE = (38.0, 31.0, 31.0, 34.0)
    ATTACK = (0, 0, 0, 0, 1, 2, 2, 3)
    ARM = {"down": [(-1, -1), (-1, 20), (14, 36), (15, 50), (26, 50), (26, 42), (22, 30), (21, 14), (10, -1)],
           "up": [(45, 50), (56, 50), (58, 34), (70, 16), (70, 3), (62, 3), (50, 26), (46, 36)]}
    SHOULDER = {"down": (21, 48), "up": (49, 48)}
    PAULDRON = {"down": [(14, 64), (30, 64), (30, 45), (14, 45)], "up": [(40, 62), (55, 62), (55, 45), (40, 45)]}
    SPLIT = 84  # the last two drawings of the attack touch each other: here ends the first
    FLOOR = (43, 13)  # from this x and below this height there are loose floor stones

    @classmethod
    def repaired(cls, front, side, back, attack):
        # In the last drawing it leans on the sword, facing the other way: it rests instead.
        second = attack[3].crop((0, 0, cls.SPLIT, attack[3].height))
        strikes = [cls._on_no_floor(image) for image in (attack[1], second)]
        return front, side, back, [attack[0], *(image.crop(image.getbbox()) for image in strikes), side[0]]

    @classmethod
    def _on_no_floor(cls, image):
        """The strike without the piece of floor that came with it: only its light stays."""
        left, height = cls.FLOOR
        a = np.array(image)
        ground = a[-height:, left:]
        ground[ground[..., :3].max(axis=2) < 200] = 0
        return Image.fromarray(a)
