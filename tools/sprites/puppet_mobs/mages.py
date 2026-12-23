"""The mages. Seen from the front and from behind, the light that the side
drawing shows bursts from the staff."""
import numpy as np
from PIL import Image

from puppet import Move
from puppet_mobs.mob import DrawnMob, Pose


class Mage(DrawnMob):
    SPEED = DrawnMob.SPEED | {"walk": 8.0}
    WALK = (0, 1, 2, 3, 0, 1, 2, 3)
    # Points are (x, height from the ground) in the front and back drawings.
    # Without the outline of a staff, only the body moves.
    STAFF = {}
    ORB = {}
    LIGHT_FROM = 0  # where the light starts in the last drawing of the attack
    # Or the light whole, from the third drawing: from this x, above this height.
    BURST = ()
    # Slide of the staff, slide of the body and whether the light shows.
    SPELL = ()

    def __init__(self):
        super().__init__()
        self.casting = {}
        for side in ("down", "up"):
            pose = self.poses[side][0]
            points = [(x, pose.image.height - height) for x, height in self.STAFF.get(side, [])]
            self.casting[side] = Pose(pose.image, pose.feet, {"staff": points} if points else {})
        self.light = self._light(self.attack_poses[3].image)

    def _light(self, image):
        """The burst at the end of the staff, alone: what is violet, blue or almost white."""
        if self.BURST:
            left, height = self.BURST
            burst = self.attack_poses[2].image
            burst = burst.crop((left, 0, burst.width, burst.height - height))
            return burst.crop(burst.getbbox())
        a = np.array(image)
        shines = (a[..., 2] > 140) & (a[..., 2].astype(int) > a[..., 1].astype(int) + 25)
        shines[:, :self.LIGHT_FROM] = False
        a[~shines] = 0
        light = Image.fromarray(a)
        return light.crop(light.getbbox())

    def facing_attack(self, side, i):
        lift, slide, shines = self.SPELL[i]
        slide = slide if side == "down" else -slide
        pose = self.casting[side]
        pieces = {"staff": Move(by=(0, lift))} if side in self.STAFF else {}
        frame = pose.draw(self, by=(0, slide), order=("body", *pieces), **pieces)
        if shines:
            x, height = self.ORB[side]
            middle = round(self.GROUND[0] - pose.feet[0] + x), self.GROUND[1] - height + slide + lift
            frame.alpha_composite(self.light, (middle[0] - self.light.width // 2, middle[1] - self.light.height // 2))
        return frame


class ReaperMage(Mage):
    STILL = "reaper_mage"
    MIDDLE = {"down": 16.0, "right": 17.0, "up": 14.0}
    ATTACK_MIDDLE = (18.0, 18.0, 17.0, 19.0)
    ATTACK = (0, 1, 1, 2, 3, 3, 2, 0)
    STAFF = {"down": [(26, 50), (38, 50), (38, 0), (26.5, 0), (26.5, 18), (25.5, 28)],
             "up": [(24.5, 50), (38, 50), (38, 0), (24, 6), (24, 18)]}
    ORB = {"down": (31, 37), "up": (29, 39)}
    LIGHT_FROM = 33
    SPELL = ((-1, 0, 0), (-4, 0, 0), (-6, -1, 0), (-6, -1, 0), (-1, 2, 1), (0, 2, 1), (0, 1, 0), (0, 0, 0))


class LichMage(Mage):
    STILL = "lich_mage"
    SIZE, GROUND = 128, (64, 98)
    MIDDLE = {"down": 30.0, "right": 28.0, "up": 19.0}
    ATTACK_MIDDLE = (33.0, 29.0, 32.0, 34.0)
    ATTACK = (0, 0, 1, 1, 2, 2, 3, 3)
    ORB = {"down": (7, 58), "up": (42, 59)}
    LIGHT_FROM = 52
    SPELL = ((0, 0, 0), (0, 1, 0), (0, 2, 0), (0, 1, 0), (0, -2, 1), (0, -1, 1), (0, 0, 0), (0, 0, 0))
