"""The great bosses, twice as finely drawn as the other monsters."""
import numpy as np
from PIL import Image

from bend import Bend, Drawing, Ripple
from puppet_mobs.lords import Lord
from puppet_mobs.mob import Mob, drawings, wave

RED, GREEN, VIOLET = 0, 1, 2


def only_glow(image, colour):
    """The fire of `image`, without the body beside it."""
    a = np.array(image)
    other = RED if colour == GREEN else GREEN
    glow = (a[..., colour] >= a[..., other].astype(int) + 45) | (a[..., :3].min(axis=2) > 170)
    a[~glow] = 0
    return Image.fromarray(a)


class GreatBoss(Mob):
    """Every drawing is also bent a little (bend.py), so the cape and the head
    move all the time. From the front and from behind the blow is made of the
    standing drawing and the blast drawn for the side."""
    SHEET, FRAMES = Lord.SHEET, Lord.FRAMES
    SIZE, GROUND = 192, (96, 168)
    COUNT = Mob.COUNT | {"idle": 8}
    SPEED = Mob.SPEED | {"idle": 7.0, "walk": 8.0}
    STILL = ""
    # Where the body stands in each drawing, and which one is standing still.
    MIDDLE = {}
    ATTACK_MIDDLE = ()
    STANDING = {"down": 0, "right": 0, "up": 0}
    STEPS = {}
    ATTACK = (0, 0, 0, 1, 2, 2, 2, 3)
    # How far the body goes down with the blow at each frame.
    PRESS = (-2, -4, -5, 2, 6, 5, 3, 0)
    # The drawing of each blow to the front and to the back.
    BLOW = {"down": ("raised",) * 3 + ("stuck", "blast", "blast", "blast", "stuck"), "up": ("stuck",) * 4 + ("blast",) * 3 + ("stuck",)}
    # Where the blast is in the third drawing of the attack: left, right, lower
    # and upper side. TIP is where the sword points to, from the middle.
    BLAST = (0, 0, 0, 0)
    GLOW = VIOLET
    TIP = {"down": 0, "up": 0}
    CAPE = {"down": (1,), "right": (-1,), "up": (-1,)}  # the sides where it hangs free, the first one also while walking

    def __init__(self):
        front, side, back, attack = self.repaired(*drawings(self.STILL, 4, 4))
        rows = {"down": front, "right": side, "up": back}
        self.poses = {name: [self.standing(i, x) for i, x in zip(row, self.MIDDLE[name])] for name, row in rows.items()}
        self.blows = {"right": [self.standing(i, x) for i, x in zip(attack, self.ATTACK_MIDDLE)]}
        left, right, low, high = self.BLAST
        blast = only_glow(attack[2].crop((left, attack[2].height - high, right, attack[2].height - low)), self.GLOW)
        for name in ("down", "up"):
            stuck = self.still(name)
            fire = Image.new("RGBA", stuck.size)
            fire.paste(blast, (self.GROUND[0] + self.TIP[name] - blast.width // 2, self.GROUND[1] - blast.height))
            layers = (stuck, fire) if name == "down" else (fire, stuck)
            self.blows[name] = {"raised": self.blows["right"][0], "stuck": stuck, "blast": Image.alpha_composite(*layers)}

    @classmethod
    def repaired(cls, *rows):
        """A place to fix or trade a drawing that came out wrong."""
        return rows

    def still(self, side):
        return self.poses[side][self.STANDING[side]]

    def standing(self, image, middle):
        frame = Image.new("RGBA", (self.SIZE, self.SIZE))
        frame.paste(image, (self.GROUND[0] - middle, self.GROUND[1] - image.height))
        return frame

    def head(self, side, turn, ahead):
        """What moves on the head, `ahead` pixels to the right of the middle."""
        return []

    def alive(self, image, side, turn, press=0.0, strength=1.0, ahead=0, capes=2):
        x, ground = self.GROUND
        hems = [[((x + way * 12, ground - 55), (x + way * 24, ground - 20)), ((x + way * 13, ground), (x + way * 22, ground))]
                for way in self.CAPE[side][:capes]]
        return Drawing(image).pose([
            *(Ripple(hem, (2.2 * strength, 1.4 * strength), 34, turn) for hem in hems), *self.head(side, turn, ahead),
            Bend([((x, ground - 25), (x, ground - 75))], by=(0, press + wave(turn)))])

    def idle(self, side, turn):
        return self.alive(self.still(side), side, turn)

    def walk(self, side, turn):
        steps = self.STEPS[side]
        return self.alive(self.poses[side][steps[int(turn * len(steps))]], side, turn, strength=1.5, ahead=4 if side == "right" else 0, capes=1)

    def attack(self, side, i):
        blow = self.blows[side][self.ATTACK[i] if side == "right" else self.BLOW[side][i]]
        return self.alive(blow, side, i / len(self.PRESS), self.PRESS[i] * (0.4 if side == "right" else 1.0), 1.5)

    def hit(self, side, push):
        dx, dy = self.AWAY[side]
        frame = Image.new("RGBA", (self.SIZE, self.SIZE))
        frame.paste(self.still(side), (dx * push, dy * push))
        return frame


class ShadowKing(GreatBoss):
    """From behind, the drawings standing still came without the sword."""
    STILL = "shadow_king"
    MIDDLE = {"down": (59, 60, 58, 58), "right": (55, 64, 57, 64), "up": (51, 54, 51, 53)}
    ATTACK_MIDDLE = (58, 55, 53, 58)
    STANDING = {"down": 0, "right": 0, "up": 1}
    STEPS = {"down": (1, 1, 3, 3) * 2, "right": (1, 1, 2, 2, 3, 3, 2, 2), "up": (1, 1, 3, 3) * 2}
    BLAST = (78, 122, 0, 92)
    TIP = {"down": 21, "up": 58}
    CAPE = {"down": (1, -1), "right": (-1,), "up": (-1,)}


class BoneKing(GreatBoss):
    STILL = "bone_king"
    MIDDLE = {"down": (45, 60, 60, 60), "right": (39, 52, 37, 51), "up": (30, 39, 30, 36)}
    ATTACK_MIDDLE = (46, 48, 45, 47)
    STEPS = dict.fromkeys(("down", "right", "up"), (1, 1, 2, 2, 3, 3, 2, 2))
    BLAST = (66, 125, 0, 97)
    TIP = {"down": -30, "up": 30}
    CROWN = 100  # how high the fire of the crown starts
    # The third drawings came without the sword: which box of the ones before has
    # it (left, right, lower and upper side) and how far to the left it goes.
    SWORD = {"down": (0, 34, 8, 50, 26), "up": (65, 102, 12, 50, 9)}

    @classmethod
    def repaired(cls, front, side, back, attack):
        for row, box in ((front, cls.SWORD["down"]), (back, cls.SWORD["up"])):
            row[2] = cls.armed(row[2], row[1], box)
        return front, side, back, attack

    @staticmethod
    def armed(image, other, box):
        """`image` holding the sword of `other`."""
        left, right, low, high, off = box
        sword = other.crop((left, other.height - high, right, other.height - low))
        room = max(0, off - left)
        out = Image.new("RGBA", (max(image.width + room, right - off + room), image.height))
        out.paste(sword, (left - off + room, image.height - high))
        out.alpha_composite(image, (room, 0))
        return out

    def head(self, side, turn, ahead):
        x, top = self.GROUND[0] + ahead, self.GROUND[1] - self.CROWN
        return [Ripple([((x, top + 4), (x, top - 8)), ((x - 11, 0), (x - 5, 0)), ((x + 11, 0), (x + 5, 0))], (1.6, 0), 12, 2 * turn)]


class CrimsonKnight(GreatBoss):
    """Drawings left out: the first drawing of the side has two swords, the last ones of
    the front and of the attack hold it on the other side, and the second one of
    the back has no plume."""
    STILL = "crimson_knight"
    MIDDLE = {"down": (45, 45, 44, 55), "right": (45, 55, 52, 53), "up": (35, 45, 34, 43)}
    ATTACK_MIDDLE = (52, 47, 45, 52)
    STANDING = {"down": 0, "right": 2, "up": 0}
    STEPS = {"down": (1, 1, 0, 0, 1, 1, 2, 2), "right": (1, 1, 2, 2, 3, 3, 2, 2), "up": (3, 3, 0, 0, 3, 3, 2, 2)}
    BLAST = (62, 123, 0, 104)
    GLOW = RED
    TIP = {"down": 40, "up": 56}
    PLUME = {"down": 1, "right": -1}  # the side it flies to; from behind it hangs

    @classmethod
    def repaired(cls, front, side, back, attack):
        return front, side, back, [*attack[:3], side[2]]

    def head(self, side, turn, ahead):
        x, top = self.GROUND[0] + ahead, self.GROUND[1] - 88
        if side not in self.PLUME:
            return []
        way = self.PLUME[side]
        return [Ripple([((x + way * 8, top), (x + way * 32, top)), ((x, top + 8), (x, top - 4))], (0.6, 2.4), 30, turn)]


class FrostKing(GreatBoss):
    STILL = "frost_king"
    MIDDLE = {"down": (47, 47, 46, 46), "right": (48, 58, 53, 59), "up": (45, 49, 44, 46)}
    ATTACK_MIDDLE = (63, 51, 47, 57)
    STEPS = dict.fromkeys(("down", "right", "up"), (1, 1, 2, 2, 3, 3, 0, 0))
    BLAST = (79, 122, 0, 68)
    GLOW = GREEN
    TIP = {"down": -35, "up": 35}


class JadeArchbishop(GreatBoss):
    """Holds a fire instead of a weapon; the third drawing of the back has none."""
    STILL = "jade_archbishop"
    MIDDLE = {"down": (61, 55, 58, 52), "right": (58, 66, 57, 63), "up": (59, 56, 56, 54)}
    ATTACK_MIDDLE = (57, 57, 50, 55)
    STEPS = {"down": (1, 1, 2, 2, 3, 3, 2, 2), "right": (1, 1, 2, 2, 3, 3, 2, 2), "up": (1, 1, 0, 0, 3, 3, 0, 0)}
    STANDING = {"down": 2, "right": 0, "up": 0}
    BLAST = (66, 121, 0, 86)
    GLOW = GREEN
    TIP = {"down": -35, "up": 40}
    CAPE = {"down": (1, -1), "right": (-1,), "up": (-1, 1)}


class Winged(GreatBoss):
    """The wings beat too, from the shoulders."""
    WINGS = {"down": (-1, 1), "right": (-1,), "up": (-1, 1)}
    BEAT = 6

    def head(self, side, turn, ahead):
        x, ground = self.GROUND
        above = ((x, ground - 48), (x, ground - 66))
        return [Bend([((x + way * 22, ground), (x + way * 40, ground)), above], angle=-way * self.BEAT * wave(turn), pivot=(x + way * 20, ground - 78))
                for way in self.WINGS[side]]


class GlassAngel(Winged):
    """The first and third drawings of the front have worse wings, and the third
    of the back has no sword."""
    STILL = "glass_angel"
    MIDDLE = {"down": (59, 62, 59, 58), "right": (55, 65, 57, 65), "up": (54, 54, 54, 54)}
    ATTACK_MIDDLE = (67, 52, 53, 57)
    STANDING = {"down": 3, "right": 0, "up": 0}
    STEPS = {"down": (1, 1, 3, 3) * 2, "right": (1, 1, 2, 2, 3, 3, 2, 2), "up": (1, 1, 0, 0, 3, 3, 0, 0)}
    BLAST = (72, 124, 0, 52)
    GLOW = GREEN
    TIP = {"down": -50, "up": 56}


class WingedDemon(Winged):
    STILL = "winged_demon"
    MIDDLE = {"down": (62, 62, 63, 58), "right": (64, 72, 67, 66), "up": (61, 60, 61, 57)}
    ATTACK_MIDDLE = (62, 56, 60, 63)
    STEPS = {"down": (1, 1, 0, 0, 3, 3, 2, 2), "right": (1, 1, 2, 2, 3, 3, 2, 2), "up": (1, 1, 1, 1, 3, 3, 3, 3)}
    STANDING = {"down": 0, "right": 2, "up": 3}
    BLAST = (54, 118, 0, 54)
    GLOW = RED
    TIP = {"down": 0, "up": 30}
