"""What every monster of build_puppet_mobs.py has in common."""
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageOps

from puppet import CRUMB, Move, View, flash

STILLS = Path(__file__).parent.parent / "stills"
DIRS = ("down", "left", "right", "up")


def wave(turn):
    return math.sin(turn * math.tau)


def drawings(name, rows, columns):
    """The poses of a still: rows of drawings, each without empty space around."""
    sheet = Image.open(STILLS / f"{name}.png").convert("RGBA")
    wide, high = sheet.width // columns, sheet.height // rows
    cells = [[sheet.crop((c * wide, r * high, (c + 1) * wide, (r + 1) * high)) for c in range(columns)] for r in range(rows)]
    return [[cell.crop(cell.getbbox()) for cell in row] for row in cells]


def step_between(first, other, reach=8):
    """How far `other` must slide to lie best over `first`, both by their bottom left."""
    def on_page(image, dx=0, dy=0):
        page = Image.new("RGBA", (128, 128))
        page.paste(image, (16 + dx, 112 - image.height + dy))
        return np.array(page).astype(int)
    still = on_page(first)
    slides = [(dx, dy) for dy in range(-reach, reach + 1) for dx in range(-reach, reach + 1)]
    return min(slides, key=lambda d: (np.abs(still - on_page(other, *d)).sum(), abs(d[0]) + abs(d[1])))


def with_feet(image, other, box):
    """`image` with the feet of `other`. The box is the left, the right and the
    top of the feet in `image`, and how far to the right `other` has them."""
    left, right, top, off = box
    step = image.copy()
    step.paste(other.crop((left + off, other.height - top, right + off, other.height)), (left, step.height - top))
    return step


def with_pointed_end(image, tip):
    """`image` with what the picture cut in a straight line at the right edge
    (a breath, a beam) ending in a point, in its last `tip` columns."""
    a = np.array(image)
    lines = np.flatnonzero(a[:, -1, 3])
    middle, half = (lines[0] + lines[-1]) / 2, max((lines[-1] - lines[0]) / 2, 1)
    away = np.abs(np.arange(len(a)) - middle)
    for x in range(1, tip + 1):
        a[(away > half * (x - 1) / tip) & (away <= half + 2), -x] = 0
    return Image.fromarray(a)


def without(image, box):
    """`image` with a box see-through: its left, right, lower and upper side,
    the last two counted from the ground."""
    left, right, low, high = box
    a = np.array(image)
    a[image.height - high:image.height - low, left:right] = 0
    return Image.fromarray(a)


def dyed_metal(image, dye):
    """`image` with what is grey in another colour. The dye says, for red, green
    and blue, the share of the light that stays and how much is added to it."""
    a = np.array(image).astype(float)
    light = a[..., :3].max(axis=2)
    grey = light - a[..., :3].min(axis=2) < 0.3 * light
    for channel, (share, lift) in enumerate(dye):
        a[grey, channel] = np.clip(light[grey] * share + lift * (light[grey] > 40), 0, 255)
    return Image.fromarray(a.astype(np.uint8))


class Mob:
    """A subclass draws each frame in idle, walk, attack and hit. They get the
    side ("down", "right" or "up"; left is right in the mirror) and where in the
    animation the frame is: from 0 to 1, or its number for attack and hit."""

    SHEET = "entities/enemies/sprites/{0}.png"  # where the game keeps it, by name
    FRAMES = "entities/enemies/animations/{0}.tres"
    LOOPS = ("idle", "walk", "attack")
    SIZE = 96
    GROUND = (48, 70)  # where the feet are in the frame
    COUNT = {"idle": 6, "walk": 8, "attack": 8, "hitflash": 3}
    SPEED = {"idle": 6.0, "walk": 11.0, "attack": 12.0, "hitflash": 14.0}
    CRUMB = CRUMB  # 0 for a drawing with loose bits of its own
    HIT_LIGHT = (0.75, 0.45, 0.15)
    AWAY = {"down": (0, -1), "right": (-1, 0), "up": (0, 1)}  # where a blow pushes it

    def rows(self):
        found = {}
        for anim, count in self.COUNT.items():
            sides = {}
            for side in ("down", "right", "up"):
                if anim == "attack":
                    sides[side] = [self.attack(side, i) for i in range(count)]
                elif anim == "hitflash":
                    sides[side] = [flash(self.hit(side, count - i), self.HIT_LIGHT[i]) for i in range(count)]
                else:
                    sides[side] = [getattr(self, anim)(side, i / count) for i in range(count)]
            sides["left"] = [ImageOps.mirror(f) for f in sides["right"]]
            found[anim] = sides
        return found


class Pose:
    """One whole drawing and its point that stands on the ground."""

    def __init__(self, image, feet, pieces=None, keep=()):
        self.image = image
        self.view = View(image, pieces or {}, keep)
        self.feet = feet

    def draw(self, mob, lean=0.0, scale=(1.0, 1.0), by=(0, 0), order=("body",), **pieces):
        """The pieces named in `pieces` move along with the body."""
        body = Move(self.feet, lean, scale, by)
        moves = {"body": body} | {name: move.then(body) for name, move in pieces.items()}
        return self.view.pose({name: moves.get(name, body) for name in order}, order, mob.SIZE, self.feet, mob.GROUND, mob.CRUMB)


class DrawnMob(Mob):
    """A monster with four drawings of its walk to each side and four of its
    attack to the right: rows down, right, up and attack of the still."""

    STILL = ""
    MIDDLE = {"down": 0.0, "right": 0.0, "up": 0.0}  # x of the feet in the first drawing
    ATTACK_MIDDLE = (0.0, 0.0, 0.0, 0.0)
    WALK = (0, 1, 2, 3)  # the order of the drawings
    ATTACK = (0, 0, 1, 1, 2, 3, 3, 0)
    # Seen from the front and from behind there is no drawing of the attack: it
    # draws back and lunges. Slide towards the viewer, size and drawing.
    LUNGE = ((-1, 0.98, 0), (-3, 0.95, 1), (-4, 0.94, 1), (0, 1.0, 2), (4, 1.07, 3), (5, 1.08, 3), (3, 1.03, 3), (1, 1.0, 0))

    def __init__(self):
        front, side, back, attack = self.repaired(*drawings(self.STILL, 4, 4))
        self.poses = {name: self.aligned(row, self.MIDDLE[name]) for name, row in (("down", front), ("right", side), ("up", back))}
        self.attack_poses = [Pose(image, (x, image.height)) for image, x in zip(attack, self.ATTACK_MIDDLE)]

    @staticmethod
    def repaired(*rows):
        """A place to fix or trade a drawing that came out wrong."""
        return rows

    @staticmethod
    def aligned(row, middle):
        """The drawings of a row placed so that the body stays still."""
        found = []
        for image in row:
            dx, dy = step_between(row[0], image)
            found.append(Pose(image, (middle - dx, image.height - dy)))
        return found

    def idle(self, side, turn):
        return self.poses[side][0].draw(self, scale=(1.0, 1.0 + 0.02 * wave(turn)))

    def walk(self, side, turn):
        return self.poses[side][self.WALK[int(turn * len(self.WALK))]].draw(self)

    def attack(self, side, i):
        if side == "right":
            return self.attack_poses[self.ATTACK[i]].draw(self)
        return self.facing_attack(side, i)

    def facing_attack(self, side, i):
        slide, size, drawing = self.LUNGE[i]
        towards = 1 if side == "down" else -1
        if towards < 0:
            size = 2 - size
        return self.poses[side][drawing].draw(self, scale=(size, size), by=(0, slide * towards))

    def hit(self, side, push):
        x, y = self.AWAY[side]
        return self.poses[side][0].draw(self, lean=-2.0 * push * x, by=(x * push, y * push))


class Archer(DrawnMob):
    """Seen from the front and from behind it only leans back and lets go."""
    LUNGE = ((0, 1.0, 0), (-1, 0.98, 0), (-2, 0.97, 0), (-3, 0.96, 0), (2, 1.03, 0), (2, 1.02, 0), (1, 1.0, 0), (0, 1.0, 0))


class Axeman(DrawnMob):
    """Seen from the front and from behind it lifts the axe and lunges. Those
    rows have the drawing with the axe up as their fourth one."""
    LUNGE = ((-1, 0.98, 3), (-3, 0.96, 3), (-4, 0.95, 3), (0, 1.0, 3), (4, 1.06, 0), (5, 1.07, 0), (3, 1.03, 0), (1, 1.0, 0))
    WALK = (0, 1, 2, 1, 0, 1, 2, 1)
