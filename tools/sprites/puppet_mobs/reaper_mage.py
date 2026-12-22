"""Hood and staff. Seen from the front and from behind, it lifts the staff and
the light of the side drawing bursts from it."""
import numpy as np
from PIL import Image

from puppet import Move
from puppet_mobs.mob import DrawnMob, Pose


class ReaperMage(DrawnMob):
    STILL = "reaper_mage"
    SPEED = DrawnMob.SPEED | {"walk": 8.0}
    MIDDLE = {"down": 16.0, "right": 17.0, "up": 14.0}
    ATTACK_MIDDLE = (18.0, 18.0, 17.0, 19.0)
    WALK = (0, 1, 2, 3, 0, 1, 2, 3)
    ATTACK = (0, 1, 1, 2, 3, 3, 2, 0)
    # (x, height from the ground) in the front and back drawings.
    STAFF = {"down": [(26, 50), (38, 50), (38, 0), (26.5, 0), (26.5, 18), (25.5, 28)],
             "up": [(24.5, 50), (38, 50), (38, 0), (24, 6), (24, 18)]}
    ORB = {"down": (31, 37), "up": (29, 39)}
    # Slide of the staff, slide of the body and how much of the light shows.
    SPELL = ((-1, 0, 0), (-4, 0, 0), (-6, -1, 0), (-6, -1, 0), (-1, 2, 1), (0, 2, 1), (0, 1, 0), (0, 0, 0))

    def __init__(self):
        super().__init__()
        self.casting = {}
        for side in ("down", "up"):
            pose = self.poses[side][0]
            points = [(x, pose.image.height - height) for x, height in self.STAFF[side]]
            self.casting[side] = Pose(pose.image, pose.feet, {"staff": points})
        self.light = self._light(self.attack_poses[3].image)

    @staticmethod
    def _light(image):
        """The burst at the end of the staff, alone: what is violet or almost white
        in the right part of the last drawing."""
        a = np.array(image)
        r, g, b = (a[..., i].astype(int) for i in range(3))
        violet = (b > 140) & (b > g + 25)
        violet[:, :33] = False
        a[~violet] = 0
        light = Image.fromarray(a)
        return light.crop(light.getbbox())

    def facing_attack(self, side, i):
        lift, slide, shines = self.SPELL[i]
        slide = slide if side == "down" else -slide
        pose = self.casting[side]
        frame = pose.draw(self, by=(0, slide), order=("body", "staff"), staff=Move(by=(0, lift)))
        if shines:
            x, height = self.ORB[side]
            middle = round(self.GROUND[0] - pose.feet[0] + x), self.GROUND[1] - height + slide + lift
            frame.alpha_composite(self.light, (middle[0] - self.light.width // 2, middle[1] - self.light.height // 2))
        return frame
