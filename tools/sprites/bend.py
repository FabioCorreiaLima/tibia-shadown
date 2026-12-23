"""Animates a boss from one drawing without cutting it: parts of the figure bend,
turn and ripple while what holds them stays still, like cloth over a skeleton.

A part is one or more ramps. A ramp goes from a point that doesn't move to one
that moves whole, both on the drawing; everything past it moves whole too.
puppet_mobs/great_bosses.py says how each boss bends.
"""
import math

import numpy as np
from PIL import Image

from build_behemoth_sheet import parts
from puppet import CRUMB, ZOOM, View

STEPS = 12  # enough to undo the strongest bend in use


class Bend:
    """Turns a part by `angle` degrees around `pivot` (positive brings what hangs
    below it to the right), stretches it by `scale` and slides it by `by`."""

    def __init__(self, ramps, angle=0.0, pivot=None, by=(0.0, 0.0), scale=(1.0, 1.0)):
        self.ramps = ramps
        self.pivot = pivot or ramps[0][0]
        turn = math.radians(angle)
        cos, sin = math.cos(turn), math.sin(turn)
        self.linear = np.array([[cos, sin], [-sin, cos]]) @ np.diag(scale) - np.eye(2)
        self.by = by

    def shift(self, x, y):
        dx, dy = x - self.pivot[0], y - self.pivot[1]
        weight = weigh(self.ramps, x, y)
        return (weight * (self.linear[0, 0] * dx + self.linear[0, 1] * dy + self.by[0]),
                weight * (self.linear[1, 0] * dx + self.linear[1, 1] * dy + self.by[1]))


class Ripple:
    """A wave that runs along a part, from its first ramp's start to its end.
    `turn` is how far it has run, from 0 to 1."""

    def __init__(self, ramps, by, length, turn):
        self.ramps, self.by, self.length, self.turn = ramps, by, length, turn

    def shift(self, x, y):
        (ax, ay), (bx, by) = self.ramps[0]
        long = math.hypot(bx - ax, by - ay)
        along = ((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / long
        wave = weigh(self.ramps, x, y) * np.sin(2 * math.pi * (along / self.length - self.turn))
        return wave * self.by[0], wave * self.by[1]


def weigh(ramps, x, y):
    weight = np.ones_like(x)
    for (ax, ay), (bx, by) in ramps:
        t = ((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2)
        t = np.clip(t, 0, 1)
        weight = weight * t * t * (3 - 2 * t)
    return weight


class Drawing:
    """A figure on its cell."""

    def __init__(self, image):
        self.size = image.width
        self._layer = View._smooth(np.array(image.convert("RGBA")))

    def pose(self, moves):
        x, y = self._source(moves, *self._grid())
        col, row = np.floor(x * ZOOM).astype(int), np.floor(y * ZOOM).astype(int)
        valid = (col >= 0) & (row >= 0) & (col < self._layer.shape[1]) & (row < self._layer.shape[0])
        frame = np.zeros((self.size, self.size, 4), np.uint8)
        frame[valid] = self._layer[row[valid], col[valid]]
        for bit in parts(frame[..., 3] > 0, 1):
            if bit.sum() < CRUMB:
                frame[bit] = 0
        return Image.fromarray(frame)

    def _grid(self):
        ys, xs = np.mgrid[0:self.size, 0:self.size] + 0.5
        return xs, ys

    @staticmethod
    def _source(moves, x, y):
        """Where on the drawing the points x, y of the frame come from."""
        from_x, from_y = x, y
        for _ in range(STEPS if moves else 0):
            shifts = [move.shift(from_x, from_y) for move in moves]
            from_x = x - sum(s[0] for s in shifts)
            from_y = y - sum(s[1] for s in shifts)
        return from_x, from_y
