#!/usr/bin/env python3
"""Builds the sheets of the bosses that came as a single drawing.

tools/sprites/stills/<name>.png has the standing figure and then the drawings of
its death. The standing, walking and attacking frames are bent from the first
one (bend.py): the cloak and the wings ripple, the feet step and the arms strike.

Usage: python3 tools/sprites/build_bent_bosses.py [name...]
"""
import math
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
from bend import Bend, Drawing, Ripple  # noqa: E402
from build_front_boss_sheets import CELL, GROUND, save  # noqa: E402
from build_boss_frames import ROOT  # noqa: E402
from puppet import Move  # noqa: E402

IDLE, WALK = 8, 8
# How far the strike is at each frame: drawn back below 0, landed at 1.
STRIKE = (-0.45, -0.9, -1.0, 0.6, 1.0, 0.75, 0.3)
MIDDLE = 96


def wave(turn, late=0.0):
    return math.sin(2 * math.pi * (turn - late))


class FrontBoss:
    """What they all do. Each one says where its parts are."""

    FRONT = None
    MIRROR = None
    # The ramps of each foot.
    FEET = ()

    def __init__(self, stills):
        self.drawing = Drawing(stills.crop((0, 0, CELL, CELL)), self.FRONT, self.MIRROR)
        self.death = [stills.crop((x, 0, x + CELL, CELL)) for x in range(CELL, stills.width, CELL)]

    def rows(self):
        return {"idle": [self.idle(i / IDLE) for i in range(IDLE)],
                "walk": [self.walk(i / WALK) for i in range(WALK)],
                "attack": [self.drawing.pose(*self.attack(s, i / len(STRIKE))) for i, s in enumerate(STRIKE)],
                "death": self.death}

    def idle(self, turn):
        return self.drawing.pose(self.breath(turn) + self.cloth(turn, 1.0), self.held(turn))

    def walk(self, turn):
        """Two steps: the weight goes to one foot while the other lifts."""
        side = wave(turn)
        moves = [Bend([((MIDDLE, GROUND), (MIDDLE, 70))], by=(side * 3.0, 1.5 * abs(wave(turn, 0.125)) - 1.5)),
                 Bend([((MIDDLE, 95), (MIDDLE, 65))], angle=side * 3.0)]
        for foot, sign in zip(self.FEET, (1, -1)):
            moves.append(Bend(foot, by=(0, -9.0 * max(0.0, sign * side))))
        return self.drawing.pose(moves + self.cloth(turn, 1.5), self.held(turn))

    def breath(self, turn):
        return [Bend([((MIDDLE, 150), (MIDDLE, 95))], by=(0, 1.6 * wave(turn))),
                Bend([((MIDDLE, 92), (MIDDLE, 74))], by=(0, 1.2 * wave(turn, 0.15)))]

    def lean(self, strike):
        """The whole body behind the blow."""
        return [Bend([((MIDDLE, GROUND), (MIDDLE, 80))], by=(0, 9.0 * strike if strike > 0 else 5.0 * strike)),
                Bend([((MIDDLE, 100), (MIDDLE, 70))], by=(0, 4.0 * max(0.0, strike)))]

    def cloth(self, turn, strength):
        return []

    def held(self, turn):
        return {}

    def attack(self, strike, turn):
        return self.lean(strike) + self.cloth(turn, 1.6), {}


class VioletLord(FrontBoss):
    """Lifts the great sword and drives it into the ground."""
    FRONT = {"sword": [(106, 97), (113, 92), (124, 92), (130, 100), (130, 130), (126, 150), (127, 162), (124, 169),
                       (113, 169), (111, 160), (114, 150), (107, 125)]}
    MIRROR = 97
    FEET = ([((74, 140), (74, 156)), ((92, 150), (84, 150))], [((102, 140), (102, 156)), ((90, 150), (97, 150))])
    LEFT = [((82, 100), (48, 138)), ((86, 110), (66, 110))]
    RIGHT = [((114, 100), (146, 138)), ((122, 110), (138, 110))]

    def cloth(self, turn, strength):
        return [Ripple(self.LEFT, (3.2 * strength, 2.0 * strength), 52, turn), Ripple(self.RIGHT, (-3.2 * strength, 2.0 * strength), 52, turn),
                Bend(self.LEFT, angle=-4 * strength * wave(turn)), Bend(self.RIGHT, angle=4 * strength * wave(turn)),
                # The flames on the shoulders and over the cloak.
                Ripple([((MIDDLE, 88), (MIDDLE, 58))], (1.6, 0), 24, turn)]

    def attack(self, strike, turn):
        up = max(0.0, -strike)
        spread = 10 * up - 8 * max(0.0, strike)
        moves = self.lean(strike) + self.cloth(turn, 0.8) + [Bend(self.LEFT, angle=-spread), Bend(self.RIGHT, angle=spread)]
        return moves, {"sword": (Move((118, 96), 14 * up, by=(3 * up, -26 * up)), [])}


class TealKing(FrontBoss):
    """Throws the fire that burns in his hand."""
    FRONT = {"fire": [(36, 84), (62, 84), (61, 103), (58, 122), (40, 122)]}
    FEET = ([((66, 142), (66, 158)), ((84, 150), (76, 150))], [((122, 142), (122, 158)), ((104, 150), (112, 150))])
    LEFT = [((72, 115), (30, 140)), ((78, 130), (60, 130))]
    RIGHT = [((116, 115), (160, 142)), ((114, 130), (132, 130))]
    ARM = [((76, 104), (60, 104)), ((60, 126), (60, 116)), ((60, 82), (60, 88))]
    SMOKE = [((140, 124), (140, 90)), ((130, 100), (138, 100))]

    def cloth(self, turn, strength):
        return [Ripple(self.LEFT, (2.5 * strength, 3.0 * strength), 56, turn), Ripple(self.RIGHT, (-2.5 * strength, 3.0 * strength), 56, turn),
                Bend(self.LEFT, angle=-4 * strength * wave(turn)), Bend(self.RIGHT, angle=4 * strength * wave(turn)),
                Ripple(self.SMOKE, (3.0, 0), 30, turn), Ripple([((MIDDLE, 88), (MIDDLE, 58))], (1.2, 0), 24, turn)]

    def held(self, turn, size=1.0, by=(0, 0)):
        lick = Ripple([((50, 112), (50, 92))], (2.2, 0), 18, 2 * turn)
        beat = size * (1 + 0.06 * wave(2 * turn))
        return {"fire": (Move((50, 112), scale=(beat, beat), by=(by[0], by[1] + 2 * wave(turn))), [lick])}

    def attack(self, strike, turn):
        up, hit = max(0.0, -strike), max(0.0, strike)
        moves = self.lean(strike) + self.cloth(turn, 1.4) + [Bend(self.ARM, by=(0, -10 * up + 8 * hit)),
                Bend(self.LEFT, angle=-9 * up), Bend(self.RIGHT, angle=9 * up)]
        return moves, self.held(turn, 1 + 0.45 * up - 0.45 * hit, (2 * up - 2 * hit, -20 * up + 14 * hit))


class IceAngel(FrontBoss):
    """Opens the wings and swings the sword up from the side."""
    FRONT = {"sword": [(40, 170), (40, 158), (62, 126), (70, 118), (78, 122), (72, 134), (48, 162)]}
    FEET = ([((84, 142), (84, 156)), ((92, 150), (87, 150))], [((112, 142), (112, 156)), ((102, 150), (108, 150))])
    LEFT_WING = [((80, 86), (58, 74))]
    RIGHT_WING = [((112, 86), (136, 74))]
    CLOAK = [((MIDDLE, 116), (MIDDLE, 160))]

    def cloth(self, turn, strength):
        beat = 5 * strength * wave(turn)
        return [Bend(self.LEFT_WING, angle=beat, pivot=(76, 84)), Bend(self.RIGHT_WING, angle=-beat, pivot=(118, 84)),
                Ripple([((62, 60), (52, 130)), ((74, 90), (56, 90))], (1.8 * strength, 0), 44, turn),
                Ripple([((132, 60), (142, 130)), ((120, 90), (138, 90))], (-1.8 * strength, 0), 44, turn),
                Ripple(self.CLOAK + [((104, 140), (126, 140))], (2.6 * strength, 0), 40, turn),
                Ripple(self.CLOAK + [((88, 140), (68, 140))], (-2.6 * strength, 0), 40, turn)]

    def attack(self, strike, turn):
        up, hit = max(0.0, -strike), max(0.0, strike)
        open_ = 14 * up - 12 * hit
        moves = self.lean(strike) + self.cloth(turn, 0.5) + [
            Bend(self.LEFT_WING, angle=-open_, pivot=(76, 84)), Bend(self.RIGHT_WING, angle=open_, pivot=(118, 84))]
        return moves, {"sword": (Move((73, 122), -80 * up + 30 * hit, by=(0, -4 * up)), [])}


class CrimsonDemon(FrontBoss):
    """Beats the wings and slams both claws."""
    FEET = ([((74, 138), (74, 154)), ((94, 150), (84, 150))], [((112, 138), (112, 154)), ((98, 150), (106, 150))])
    LEFT_WING = [((72, 88), (46, 76)), ((60, 150), (48, 126))]
    RIGHT_WING = [((120, 88), (146, 76)), ((132, 150), (144, 126))]
    TAIL = [((124, 136), (146, 152))]
    HEM = [((74, 130), (58, 152))]
    ARMS = [((MIDDLE, 92), (MIDDLE, 116)), ((MIDDLE, 134), (MIDDLE, 124))]

    def cloth(self, turn, strength):
        beat = 8 * strength * wave(turn)
        return [Bend(self.LEFT_WING, angle=beat, pivot=(70, 86)), Bend(self.RIGHT_WING, angle=-beat, pivot=(122, 86)),
                Ripple([((60, 72), (40, 122)), ((60, 90), (46, 90))], (1.8 * strength, 1.0), 46, turn),
                Ripple([((132, 72), (152, 122)), ((132, 90), (146, 90))], (-1.8 * strength, 1.0), 46, turn),
                Ripple(self.TAIL, (1.5 * strength, 2.6 * strength), 38, turn), Ripple(self.HEM, (2.0 * strength, 1.6 * strength), 38, turn)]

    def attack(self, strike, turn):
        up, hit = max(0.0, -strike), max(0.0, strike)
        open_ = 13 * up - 13 * hit
        moves = self.lean(strike) + self.cloth(turn, 0.4) + [
            Bend(self.LEFT_WING, angle=-open_, pivot=(70, 86)), Bend(self.RIGHT_WING, angle=open_, pivot=(122, 86)),
            Bend(self.ARMS + [((82, 110), (70, 110))], by=(-5 * up + 5 * hit, -9 * up + 8 * hit)),
            Bend(self.ARMS + [((110, 110), (122, 110))], by=(5 * up - 5 * hit, -9 * up + 8 * hit))]
        return moves, {}


BOSSES = {"violet_lord": VioletLord, "teal_king": TealKing, "ice_angel": IceAngel, "crimson_demon": CrimsonDemon}


def main():
    for name in sys.argv[1:] or BOSSES:
        save(name, BOSSES[name](Image.open(Path(ROOT) / f"tools/sprites/stills/{name}.png").convert("RGBA")).rows())


if __name__ == "__main__":
    main()
