#!/usr/bin/env python3
"""Builds the monsters drawn as still pictures (front, right side and back).

Each picture is in tools/sprites/stills/<name>.png, the three views side by side
with an empty column between them, feet on the last row. puppet.py cuts and
turns the pieces; here is where each monster is cut and how it moves. The sheets
have the same layout as the ones of build_mob_sheets.py.

Usage: python3 tools/sprites/build_puppet_mobs.py [name...]
"""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageOps

sys.path.insert(0, str(Path(__file__).parent))
from build_boss_frames import ROOT, grid_frames  # noqa: E402
from puppet import Move, View, flash  # noqa: E402

DIRS = ("down", "left", "right", "up")
SPEED = {"idle": 6.0, "walk": 11.0, "attack": 12.0, "hitflash": 14.0}
STILLS = Path(__file__).parent / "stills"


def cut_views(name):
    """The three drawings of the picture, each at the full height."""
    picture = Image.open(STILLS / f"{name}.png").convert("RGBA")
    filled = np.array(picture)[..., 3].any(axis=0)
    edges = [0] + [x for x in range(picture.width) if not filled[x]] + [picture.width]
    spans = [(a + (a > 0), b) for a, b in zip(edges, edges[1:])]
    return [picture.crop((a, 0, b, picture.height)) for a, b in spans if b - a > 1]


def wave(turn):
    return math.sin(turn * math.tau)


# ------------------------------------------------------------- shadow wolf
class ShadowWolf:
    SIZE = 112
    GROUND = (56, 82)

    # Upper and lower part of each leg: outline, and the joint it turns around.
    LEGS = {
        "far_hind": ([(29, 29), (37, 29), (37, 35), (32, 42), (22, 42), (22, 38), (28, 35)], (32, 29),
                     [(22, 39), (32, 39), (31, 46), (36, 46), (36, 51), (24, 51)], (27, 39)),
        "far_fore": ([(50, 31), (62, 30), (60, 42), (52, 42), (49, 36)], (56, 31),
                     [(52, 40), (61, 40), (61, 45), (67, 45), (67, 51), (57, 51), (57, 47), (54.5, 45)], (56, 40)),
        "near_hind": ([(18, 33), (22, 30), (31, 28), (31, 35), (28, 38), (21, 42), (13, 43), (14, 36)], (25, 29),
                      [(13, 40), (20, 40), (20, 45), (24, 46), (24, 52), (13, 52)], (17, 40)),
        "near_fore": ([(43, 30), (51, 30), (51, 34), (51, 42), (44, 42), (41, 35)], (47, 29),
                      [(44, 40), (51, 40), (51, 44), (54.5, 45), (57, 47), (57, 53), (45, 53)], (47, 40)),
    }
    TAIL = [(0, 42), (0, 35), (12, 17), (18, 18), (18, 36), (14, 41)]
    HEAD = [(57, 11), (60, 5), (62, -1), (80, 13), (80, 28), (66, 28), (66, 24), (59, 22), (56, 17)]

    def __init__(self):
        front, side, back = cut_views("shadow_wolf")
        pieces = {"tail": self.TAIL, "head": self.HEAD}
        for leg, (upper, _, lower, _) in self.LEGS.items():
            pieces[leg] = upper
            pieces[leg + "_foot"] = lower
        # The thigh, the root of the tail and the neck stay under what moves.
        self.side = View(side, pieces, keep=[
            [(19, 18), (31, 18), (31, 34), (19, 34)], [(43, 18), (51, 18), (51, 32), (44, 32)],
            [(14, 18), (18, 18), (18, 30), (15, 26)], [(56, 11), (63, 11), (63, 22), (56, 22)],
            [(50, 27), (63, 27), (60, 34), (53, 36), (50, 36)], [(31, 26), (38, 26), (38, 31), (31, 31)]])
        self.front = View(front, {
            "left": [(0, 33), (11, 33), (11, 53), (0, 53)], "right": [(20, 33), (32, 33), (32, 53), (20, 53)],
            "head": [(2, -1), (30, -1), (30, 22), (20, 22), (20, 29), (12, 29), (12, 22), (2, 22)]},
            keep=[[(4, 20), (28, 20), (28, 29), (4, 29)]])
        self.back = View(back, {
            "left": [(0, 37), (9, 37), (9, 52), (0, 52)], "right": [(19, 37), (28, 37), (28, 52), (19, 52)],
            "tail": [(9.5, 27), (18.5, 27), (18.5, 50), (9.5, 50)]},
            keep=[[(9, 26), (19, 26), (19, 34), (9, 34)]])

    # ------------------------------------------------------------- side
    def _side(self, legs, body=Move(), head=Move(), tail=0.0):
        """`legs`: name -> (degrees of the leg, degrees of the foot below it)."""
        moves = {"body": body, "head": head.then(body), "tail": Move((17, 22), tail).then(body)}
        for leg, (_, hip, _, knee) in self.LEGS.items():
            swing, fold = legs.get(leg, (0, 0))
            upper = Move(hip, swing).then(Move(by=body.matrix[:2, :2] @ hip + body.matrix[:2, 2] - hip))
            moves[leg] = upper
            moves[leg + "_foot"] = Move(knee, fold).then(upper)
        order = ["far_hind_foot", "far_hind", "far_fore_foot", "far_fore", "tail", "body",
                 "near_hind_foot", "near_hind", "near_fore_foot", "near_fore", "head"]
        return self.side.pose(moves, order, self.SIZE, (40, 51), self.GROUND)

    def _side_walk(self, turn):
        legs = {}
        for leg, start in (("near_hind", 0.0), ("far_fore", 0.08), ("far_hind", 0.5), ("near_fore", 0.58)):
            t = turn + start
            # The foot folds back while the leg comes forward.
            legs[leg] = (20 * wave(t), -34 * max(0.0, wave(t + 0.25)))
        bob = round(1.2 * wave(turn * 2))
        return self._side(legs, Move((40, 30), 1.2 * wave(turn * 2 + 0.25), by=(0, bob)),
                          Move((58, 17), 3 * wave(turn * 2 + 0.4)), 7 * wave(turn))

    def _side_idle(self, turn):
        breath = wave(turn)
        return self._side({}, Move((40, 34), scale=(1.0, 1.0 + 0.022 * breath)), Move((58, 17), 2 * breath), 5 * wave(turn + 0.2))

    # (slide, drop, lean, head, fore legs, hind legs, tail) of each moment of the bite
    BITE = [(-2, 1, 1, 4, 6, 8, -4), (-5, 3, 4, 10, 14, 16, -10), (-6, 4, 5, 14, 16, 20, -14), (4, -3, 7, 8, 34, -24, 16),
            (13, -2, 1, -8, 26, -30, 20), (14, 0, -3, -16, 8, -20, 12), (8, 1, -1, -6, 0, -8, 4), (3, 0, 0, 0, 0, 0, 0)]

    def _side_bite(self, step):
        slide, drop, lean, nod, fore, hind, tail = self.BITE[step]
        legs = {"near_fore": (fore, -fore * 0.5), "far_fore": (fore * 0.8, -fore * 0.4),
                "near_hind": (hind, -hind * 0.4), "far_hind": (hind * 0.8, -hind * 0.4)}
        return self._side(legs, Move((30, 34), lean, by=(slide, drop)), Move((58, 17), nod, by=(max(slide, 0) * 0.2, 0)), tail)

    # ---------------------------------------------------- front and back
    def _facing(self, view, feet, lifts, by=(0, 0), scale=(1.0, 1.0), head=(0, 0), tail=0.0):
        """`lifts`: how high the left and the right foot are, in pixels."""
        middle, ground = feet
        body = Move((middle, ground), scale=scale, by=by)
        moves = {"body": body, "head": Move(by=head).then(body), "tail": Move((14, 28), tail).then(body)}
        for leg, lift in zip(("left", "right"), lifts):
            moves[leg] = Move((middle, 33), scale=(1.0, 1.0 - lift / 20)).then(body)
        order = [n for n in ("left", "right", "body", "tail", "head") if n in view._pieces]
        return view.pose(moves, order, self.SIZE, feet, self.GROUND)

    def _facing_walk(self, view, feet, turn):
        step = wave(turn)
        return self._facing(view, feet, (4 * max(0, step), 4 * max(0, -step)), (round(0.8 * step), round(-abs(step))),
                            head=(0, round(0.8 * wave(turn * 2 + 0.3))), tail=9 * step)

    def _facing_idle(self, view, feet, turn):
        return self._facing(view, feet, (0, 0), scale=(1.0, 1.0 + 0.02 * wave(turn)), head=(0, round(0.6 * wave(turn + 0.3))), tail=6 * wave(turn))

    # (towards the viewer, size, head) of each moment of the leap
    LEAP = [(-1, 0.98, 1), (-3, 0.94, 2), (-4, 0.92, 3), (3, 1.06, 0), (10, 1.18, 3), (11, 1.2, 4), (6, 1.08, 1), (2, 1.0, 0)]

    def _facing_bite(self, view, feet, step, towards):
        slide, size, head = self.LEAP[step]
        if towards < 0:
            size = 2 - size if size > 1 else size
        lift = 4 if step in (3, 4) else 0
        return self._facing(view, feet, (lift, lift), (0, slide * towards), (size, size), (0, head if towards > 0 else -head / 2), tail=(step % 2 * 2 - 1) * 8)

    # ------------------------------------------------------------ sheet
    def rows(self):
        front, back = (15.5, 52), (14, 51)
        rows = {}
        for anim, count in (("idle", 6), ("walk", 8), ("attack", 8), ("hitflash", 3)):
            sides = {side: [] for side in DIRS}
            for i in range(count):
                turn = i / count
                if anim == "idle":
                    frames = self._facing_idle(self.front, front, turn), self._side_idle(turn), self._facing_idle(self.back, back, turn)
                elif anim == "walk":
                    frames = self._facing_walk(self.front, front, turn), self._side_walk(turn), self._facing_walk(self.back, back, turn)
                elif anim == "attack":
                    frames = self._facing_bite(self.front, front, i, 1), self._side_bite(i), self._facing_bite(self.back, back, i, -1)
                else:
                    push = (3, 2, 1)[i]
                    frames = (self._facing(self.front, front, (0, 0), (0, -push)),
                              self._side({}, Move((40, 34), 2 * push, by=(-push, 0)), Move((58, 17), 5 * push)),
                              self._facing(self.back, back, (0, 0), (0, push)))
                    frames = [flash(f, (0.75, 0.45, 0.15)[i]) for f in frames]
                sides["down"].append(frames[0])
                sides["right"].append(frames[1])
                sides["left"].append(ImageOps.mirror(frames[1]))
                sides["up"].append(frames[2])
            rows[anim] = sides
        return rows


MOBS = {"shadowwolf": ShadowWolf}


def main():
    for name in sys.argv[1:] or MOBS:
        mob = MOBS[name]()
        rows, size = mob.rows(), mob.SIZE
        columns = max(len(frames) for sides in rows.values() for frames in sides.values())
        sheet = Image.new("RGBA", (columns * size, len(rows) * len(DIRS) * size))
        layout = {}
        for a, (anim, sides) in enumerate(rows.items()):
            lines = {side: a * len(DIRS) + d for d, side in enumerate(DIRS)}
            for side, line in lines.items():
                for i, frame in enumerate(sides[side]):
                    sheet.paste(frame, (i * size, line * size))
            layout[anim] = (lines, len(sides["down"]), anim != "hitflash", SPEED[anim])
        sheet.save(Path(ROOT) / f"entities/enemies/sprites/{name}.png", optimize=True)
        grid_frames(f"res://entities/enemies/animations/{name}.tres", f"res://entities/enemies/sprites/{name}.png", size, layout)
        print(name, sheet.size)


if __name__ == "__main__":
    main()
