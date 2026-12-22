"""The skeletons with weapons. The blow of a sword seen from the front and from
behind is the sword arm turning around the shoulder."""
import numpy as np
from PIL import Image, ImageDraw, ImageOps

from puppet import Move
from puppet_mobs.mob import DrawnMob, Pose, wave


class Swordsman(DrawnMob):
    # Outlines are (x, height from the ground) in the front and back drawings.
    ARM = {}
    SHOULDER = {}
    PAULDRON = {}  # stays in the body, over the joint
    # Degrees of the arm and slide of the body in each moment of the blow.
    BLOW = ((-20, 0), (-80, -1), (-150, -2), (-160, -2), (-10, 2), (35, 3), (25, 2), (5, 0))

    def __init__(self):
        super().__init__()
        self.standing = {side: self._with_arm(self.poses[side][0], side) for side in ("down", "up")}

    @staticmethod
    def _from_ground(points, image):
        return [(x, image.height - height) for x, height in points]

    def standing_image(self, pose, side):
        return pose.image

    def _with_arm(self, pose, side):
        image = self.standing_image(pose, side)
        return Pose(image, pose.feet, {"arm": self._from_ground(self.ARM[side], image)}, [self._from_ground(self.PAULDRON[side], image)])

    def _stand(self, side, angle=0.0, **body):
        x, height = self.SHOULDER[side]
        pose = self.standing[side]
        return pose.draw(self, order=("arm", "body") if side == "up" else ("body", "arm"),
                         arm=Move((x, pose.image.height - height), angle if side == "down" else -angle), **body)

    def idle(self, side, turn):
        return super().idle(side, turn) if side == "right" else self._stand(side, 3 * wave(turn), scale=(1.0, 1.0 + 0.02 * wave(turn)))

    def facing_attack(self, side, i):
        angle, slide = self.BLOW[i]
        return self._stand(side, angle, by=(0, slide if side == "down" else -slide))

    def hit(self, side, push):
        return super().hit(side, push) if side == "right" else self._stand(side, -8 * push, by=(0, push * self.AWAY[side][1]))


class SkeletonWarrior(Swordsman):
    """The pictures only show one leg in front: the steps of the other are the
    same legs in the mirror."""

    STILL = "skeleton_warrior"
    SPEED = DrawnMob.SPEED | {"walk": 10.0}
    MIDDLE = {"down": 15.5, "right": 11.0, "up": 13.5}
    ATTACK_MIDDLE = (11.0, 11.0, 11.0, 11.0)
    WALK = (2, 0, 1, 3, 2, 0, 1, 3)
    LEGS = {"down": (9, 22, 14), "up": (7, 20, 13)}  # left, right and top of the legs
    SHIELD = [(19, 13), (22, 9), (30, 9), (30, 26), (19, 26)]
    PLANTED = {"down": "left", "up": "right"}
    STEPS = {"down": (0, 1, 2, 3), "up": (0, 1, 1, 2)}
    ARM = {"down": [(-1, 29), (8.5, 29), (10, 26), (10, 14), (8.5, 12), (8.5, -1), (-1, -1)],
           "up": [(19, 29), (30, 29), (30, -1), (21, -1), (20, 14)]}
    SHOULDER = {"down": (7.5, 26), "up": (21, 27)}
    PAULDRON = {"down": [(5, 30), (11, 30), (11, 24), (5, 24)], "up": [(18, 30), (24, 30), (24, 25), (18, 25)]}

    def __init__(self):
        super().__init__()
        self.steps = {}
        for side in ("down", "up"):
            row = [self.poses[side][i] for i in self.STEPS[side]]
            self.steps[side] = row + [Pose(self._other_leg(pose.image, side), pose.feet) for pose in row]

    def standing_image(self, pose, side):
        return self._other_leg(pose.image, side, both=True)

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

    def idle(self, side, turn):
        # The third side drawing is the one with both feet down.
        return self.poses[side][2].draw(self, scale=(1.0, 1.0 + 0.02 * wave(turn))) if side == "right" else super().idle(side, turn)

    def walk(self, side, turn):
        return super().walk(side, turn) if side == "right" else self.steps[side][int(turn * 8)].draw(self)


class HornedSkeleton(Swordsman):
    STILL = "horned_skeleton"
    SIZE, GROUND = 144, (72, 104)
    MIDDLE = {"down": 38.0, "right": 25.0, "up": 28.0}
    ATTACK_MIDDLE = (23.0, 21.0, 21.0, 20.0)
    WALK = (0, 1, 2, 3, 0, 1, 2, 3)
    ARM = {"down": [(-1, 50), (24, 50), (28, 44), (24, 30), (20, 22), (20, 0), (-1, 0)],
           "up": [(41, 50), (68, 50), (68, 0), (44, 0), (42, 24), (39, 36)]}
    SHOULDER = {"down": (25, 47), "up": (40, 48)}
    PAULDRON = {"down": [(17, 57), (30, 57), (30, 43), (17, 43)], "up": [(36, 57), (48, 57), (48, 44), (36, 44)]}

    @staticmethod
    def repaired(front, side, back, attack):
        # One front drawing traded the hands, and one side drawing has two shields.
        front[2] = ImageOps.mirror(front[2])
        side[2] = side[0]
        return front, side, back, attack


class SkeletonArcher(DrawnMob):
    """Seen from the front and from behind it only leans back and lets go."""
    STILL = "skeleton_archer"
    SIZE, GROUND = 128, (64, 98)
    MIDDLE = {"down": 20.5, "right": 20.0, "up": 33.0}
    ATTACK_MIDDLE = (23.0, 20.0, 21.0, 22.0)
    WALK = (0, 1, 2, 3, 0, 1, 2, 3)
    LUNGE = ((0, 1.0, 0), (-1, 0.98, 0), (-2, 0.97, 0), (-3, 0.96, 0), (2, 1.03, 0), (2, 1.02, 0), (1, 1.0, 0), (0, 1.0, 0))
