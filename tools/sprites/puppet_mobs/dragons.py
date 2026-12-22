"""The dragons walk and breathe fire. Seen from the front and from behind there
is no drawing of the fire: they draw back and lunge, and the shot does the rest."""
from puppet_mobs.mob import DrawnMob, wave


class Dragon(DrawnMob):
    SIZE = 128
    GROUND = (64, 98)
    SPEED = DrawnMob.SPEED | {"walk": 8.0}
    WALK = (0, 1, 2, 3, 0, 1, 2, 3)
    # Slide towards the viewer, size and drawing in each moment of the breath.
    BREATH = ((-1, 0.98, 0), (-3, 0.95, 1), (-4, 0.94, 1), (0, 1.0, 2), (4, 1.07, 3), (5, 1.08, 3), (3, 1.03, 3), (1, 1.0, 0))

    def facing_attack(self, side, i):
        slide, size, drawing = self.BREATH[i]
        towards = 1 if side == "down" else -1
        if towards < 0:
            size = 2 - size
        return self.poses[side][drawing].draw(self, scale=(size, size), by=(0, slide * towards))

    def walk(self, side, turn):
        pose = self.poses[side][self.WALK[int(turn * 8)]]
        return pose.draw(self, by=(0, round(wave(turn * 2))))


class BoneDragon(Dragon):
    STILL = "bone_dragon"
    MIDDLE = {"down": 38.0, "right": 36.0, "up": 38.0}
    ATTACK_MIDDLE = (34.0, 39.0, 38.0, 38.0)
    ATTACK = (0, 1, 1, 1, 2, 2, 2, 0)  # the picture cuts the fire of the last drawing


class ShadowDragon(Dragon):
    STILL = "shadow_dragon"
    MIDDLE = {"down": 46.0, "right": 47.0, "up": 46.0}
    ATTACK_MIDDLE = (44.0, 50.0, 43.0, 52.0)
    ATTACK = (0, 3, 3, 1, 2, 2, 2, 0)
