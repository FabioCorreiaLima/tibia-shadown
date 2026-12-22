"""Sword and shield. The pictures only show one leg in front, so the steps of the
other are the same legs in the mirror; the blow seen from the front and from
behind is the sword arm turning around the shoulder."""
import numpy as np
from PIL import Image, ImageDraw

from puppet import Move
from puppet_mobs.mob import DrawnMob, Pose, wave


class SkeletonWarrior(DrawnMob):
    STILL = "skeleton_warrior"
    SPEED = DrawnMob.SPEED | {"walk": 10.0}
    MIDDLE = {"down": 15.5, "right": 11.0, "up": 13.5}
    ATTACK_MIDDLE = (11.0, 11.0, 11.0, 11.0)
    WALK = (2, 0, 1, 3, 2, 0, 1, 3)
    # Outlines below are (x, height from the ground) in the front and back drawings.
    LEGS = {"down": (9, 22, 14), "up": (7, 20, 13)}  # left, right and top of the legs
    SHIELD = [(19, 13), (22, 9), (30, 9), (30, 26), (19, 26)]
    PLANTED = {"down": "left", "up": "right"}
    STEPS = {"down": (0, 1, 2, 3), "up": (0, 1, 1, 2)}
    ARM = {"down": [(-1, 29), (8.5, 29), (10, 26), (10, 14), (8.5, 12), (8.5, -1), (-1, -1)],
           "up": [(19, 29), (30, 29), (30, -1), (21, -1), (20, 14)]}
    SHOULDER = {"down": (7.5, 26), "up": (21, 27)}
    PAULDRON = {"down": [(5, 30), (11, 30), (11, 24), (5, 24)], "up": [(18, 30), (24, 30), (24, 25), (18, 25)]}
    # Degrees of the arm and slide of the body in each moment of the blow.
    BLOW = ((-20, 0), (-80, -1), (-150, -2), (-160, -2), (-10, 2), (35, 3), (25, 2), (5, 0))

    def __init__(self):
        super().__init__()
        self.steps, self.standing = {}, {}
        for side in ("down", "up"):
            row = [self.poses[side][i] for i in self.STEPS[side]]
            self.steps[side] = row + [Pose(self._other_leg(pose.image, side), pose.feet) for pose in row]
            self.standing[side] = self._with_arm(self.poses[side][0], side)

    @staticmethod
    def _from_ground(points, image):
        return [(x, image.height - height) for x, height in points]

    def _other_leg(self, image, side, both=False):
        """The legs in the mirror; with `both`, the leg that is on the ground on each side."""
        left, right, top = self.LEGS[side]
        high = image.height - top
        legs = np.array(image)[high:, left:right]
        if side == "down":
            shield = Image.new("1", image.size)
            ImageDraw.Draw(shield).polygon(self._from_ground(self.SHIELD, image), fill=1)
            legs[np.array(shield)[high:, left:right]] = 0
        out = np.array(image)
        box = out[high:, left:right]
        box[legs[..., 3] > 0] = 0
        mirrored = legs[:, ::-1].copy()
        if both:
            half = (right - left) // 2
            planted = slice(0, half) if self.PLANTED[side] == "left" else slice(right - left - half, None)
            mirrored[:, planted] = legs[:, planted]
        empty = box[..., 3] == 0
        box[empty] = mirrored[empty]
        return Image.fromarray(out)

    def _with_arm(self, pose, side):
        """Standing on both feet, with the sword arm cut out."""
        image = self._other_leg(pose.image, side, both=True)
        return Pose(image, pose.feet, {"arm": self._from_ground(self.ARM[side], image)}, [self._from_ground(self.PAULDRON[side], image)])

    def _stand(self, side, angle=0.0, **body):
        x, height = self.SHOULDER[side]
        pose = self.standing[side]
        return pose.draw(self, order=("arm", "body") if side == "up" else ("body", "arm"),
                         arm=Move((x, pose.image.height - height), angle if side == "down" else -angle), **body)

    def idle(self, side, turn):
        breath = (1.0, 1.0 + 0.02 * wave(turn))
        return self.poses[side][2].draw(self, scale=breath) if side == "right" else self._stand(side, 3 * wave(turn), scale=breath)

    def walk(self, side, turn):
        return super().walk(side, turn) if side == "right" else self.steps[side][int(turn * 8)].draw(self)

    def facing_attack(self, side, i):
        angle, slide = self.BLOW[i]
        return self._stand(side, angle, by=(0, slide if side == "down" else -slide))

    def hit(self, side, push):
        return super().hit(side, push) if side == "right" else self._stand(side, -8 * push, by=(0, push * self.AWAY[side][1]))
