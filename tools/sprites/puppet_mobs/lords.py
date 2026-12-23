"""The bosses that float or sway more than they walk, and the king of the crypt."""
import numpy as np
from PIL import Image

from bend import Bend, Drawing, Ripple
from puppet_mobs.mob import DrawnMob, Mob, drawings, wave, with_pointed_end


class Lord(DrawnMob):
    SHEET = "entities/bosses/sprites/{0}.png"
    FRAMES = "entities/bosses/animations/{0}.tres"
    SIZE, GROUND = 160, (80, 112)
    SPEED = DrawnMob.SPEED | {"walk": 8.0}
    CRUMB = 0  # sparks and leaves fly around them
    HOVER = 2  # how many pixels it goes up and down
    SWAY = 0.0  # how many degrees it leans to each side
    LOOKS_AHEAD = False  # the first drawing of the attack serves for the front too

    def walk(self, side, turn):
        drawing = self.poses[side][self.WALK[int(turn * len(self.WALK))]]
        return drawing.draw(self, lean=self.SWAY * wave(turn), by=(0, round(self.HOVER * wave(turn))))

    def facing_attack(self, side, i):
        if side == "down" and self.LOOKS_AHEAD and i < 4:
            return self.attack_poses[0].draw(self, by=(0, -min(i, 2)))
        return super().facing_attack(side, i)


class StormLord(Lord):
    STILL = "storm_lord"
    MIDDLE = {"down": 37.0, "right": 30.0, "up": 37.0}
    ATTACK_MIDDLE = (30.0, 26.0, 26.0, 33.0)
    ATTACK = (0, 0, 0, 0, 1, 2, 2, 3)

    @staticmethod
    def repaired(front, side, back, attack):
        return front, side, back, [attack[0], with_pointed_end(attack[1], 14), with_pointed_end(attack[2], 36), attack[3]]


class TwinTitan(Lord):
    """The cape, the hands and the whirl change between fire and ice from one
    drawing to the next: one of each side, with the whirl of ice, is used."""
    STILL = "twin_titan"
    MIDDLE = {"down": 29.0, "right": 37.0, "up": 29.0}
    ATTACK_MIDDLE = (39.0, 31.0, 0.0, 31.0)
    ATTACK = (0, 0, 0, 0, 1, 1, 1, 3)
    LOOKS_AHEAD = True

    @staticmethod
    def repaired(front, side, back, attack):
        return [front[1]] * 4, [side[2]] * 4, [back[1]] * 4, [attack[0], with_pointed_end(attack[1], 8), *attack[2:]]


class ForestElder(Lord):
    STILL = "forest_elder"
    MIDDLE = {"down": 37.0, "right": 27.0, "up": 33.0}
    ATTACK_MIDDLE = (37.0, 24.0, 21.0, 27.0)
    ATTACK = (0, 0, 0, 0, 1, 1, 2, 3)
    LOOKS_AHEAD = True


class EvilTree(Lord):
    STILL = "evil_tree"
    MIDDLE = {"down": 38.0, "right": 33.0, "up": 37.0}
    ATTACK_MIDDLE = (37.0, 30.0, 33.0, 34.0)
    ATTACK = (0, 0, 0, 0, 1, 2, 2, 3)
    HOVER, SWAY = 0, 2.5
    LOOKS_AHEAD = True
    EYES = (24, 52, 36, 46)  # left, right, bottom and top of the eyes seen from the front

    @classmethod
    def repaired(cls, front, side, back, attack):
        # The eyes are red in the first drawings and white in the others.
        left, right, low, high = cls.EYES
        eyes = front[0].crop((left, front[0].height - high, right, front[0].height - low))
        for image in front[1:]:
            image.paste(eyes, (left, image.height - high))
        return front, [side[0], side[1]] * 2, back, attack


def only_violet(image):
    """The fire of `image`, without the body beside it."""
    a = np.array(image)
    a[a[..., 2] < a[..., 1].astype(int) + 45] = 0
    return Image.fromarray(a)


class BoneKing(Mob):
    """Every drawing is also bent a little (bend.py), so the cape and the fire of
    the crown move all the time. From the front and from behind the blow is made
    of the sword stuck in the ground and the blast drawn for the side."""
    SHEET, FRAMES = Lord.SHEET, Lord.FRAMES
    SIZE, GROUND = 192, (96, 168)
    COUNT = Mob.COUNT | {"idle": 8}
    SPEED = Mob.SPEED | {"idle": 7.0, "walk": 8.0}
    CELLS = 4, 4
    # Where the body stands in each drawing.
    MIDDLE = {"down": (45, 60, 60, 60), "right": (39, 52, 37, 51), "up": (30, 39, 30, 36)}
    ATTACK_MIDDLE = (46, 48, 45, 47)
    STEPS = (1, 1, 2, 2, 3, 3, 2, 2)
    ATTACK = (0, 0, 0, 1, 2, 2, 2, 3)
    # How far the body goes down with the blow at each frame.
    PRESS = (-2, -4, -5, 2, 6, 5, 3, 0)
    # The drawing of each blow to the front and to the back.
    BLOW = {"down": ("raised",) * 3 + ("stuck", "blast", "blast", "blast", "stuck"), "up": ("stuck",) * 4 + ("blast",) * 3 + ("stuck",)}
    # In the drawings without the sword: which box of the one before has it
    # (left, right, lower and upper side) and how far to the left it goes.
    SWORD = {"down": (0, 34, 8, 50, 26), "up": (65, 102, 12, 50, 9)}
    BLAST = (66, 125, 0, 97)
    TIP = {"down": -30, "up": 30}  # where the stuck sword is, from the middle
    CAPE = {"down": 1, "right": -1, "up": -1}  # the side of the body where it hangs free
    CROWN = 100  # how high the fire starts

    def __init__(self):
        front, side, back, attack = drawings("bone_king", *self.CELLS)
        for row, name in ((front, "down"), (back, "up")):
            row[2] = self.armed(row[2], row[1], self.SWORD[name])
        rows = {"down": front, "right": side, "up": back}
        self.poses = {name: [self.standing(i, x) for i, x in zip(row, self.MIDDLE[name])] for name, row in rows.items()}
        self.blows = {"right": [self.standing(i, x) for i, x in zip(attack, self.ATTACK_MIDDLE)]}
        left, right, low, high = self.BLAST
        blast = only_violet(attack[2].crop((left, attack[2].height - high, right, attack[2].height - low)))
        for name in ("down", "up"):
            stuck = self.poses[name][0]
            fire = Image.new("RGBA", stuck.size)
            fire.paste(blast, (self.GROUND[0] + self.TIP[name] - blast.width // 2, self.GROUND[1] - blast.height))
            layers = (stuck, fire) if name == "down" else (fire, stuck)
            self.blows[name] = {"raised": self.blows["right"][0], "stuck": stuck, "blast": Image.alpha_composite(*layers)}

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

    def standing(self, image, middle):
        frame = Image.new("RGBA", (self.SIZE, self.SIZE))
        frame.paste(image, (self.GROUND[0] - middle, self.GROUND[1] - image.height))
        return frame

    def alive(self, image, side, turn, press=0.0, strength=1.0, head=0):
        x, ground = self.GROUND
        way, crown = self.CAPE[side], ground - self.CROWN
        hem = [((x + way * 12, ground - 55), (x + way * 24, ground - 20)), ((x + way * 13, ground), (x + way * 22, ground))]
        return Drawing(image).pose([
            Ripple(hem, (2.2 * strength, 1.4 * strength), 34, turn),
            Ripple([((x, crown + 4), (x, crown - 8)), ((x + head - 11, 0), (x + head - 5, 0)), ((x + head + 11, 0), (x + head + 5, 0))], (1.6, 0), 12, 2 * turn),
            Bend([((x, ground - 25), (x, ground - 75))], by=(0, press + wave(turn)))])

    def idle(self, side, turn):
        return self.alive(self.poses[side][0], side, turn)

    def walk(self, side, turn):
        return self.alive(self.poses[side][self.STEPS[int(turn * len(self.STEPS))]], side, turn, strength=1.5, head=4 if side == "right" else 0)

    def attack(self, side, i):
        blow = self.blows[side][self.ATTACK[i] if side == "right" else self.BLOW[side][i]]
        return self.alive(blow, side, i / len(self.PRESS), self.PRESS[i] * (0.4 if side == "right" else 1.0), 1.5)

    def hit(self, side, push):
        dx, dy = self.AWAY[side]
        frame = Image.new("RGBA", (self.SIZE, self.SIZE))
        frame.paste(self.poses[side][0], (dx * push, dy * push))
        return frame
