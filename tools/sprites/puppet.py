"""Animates a monster from still drawings: each view is cut in pieces that turn
and slide like a paper puppet, always landing on whole pixels.

build_puppet_mobs.py says how each monster is cut and how it moves.
"""
import math

import numpy as np
from PIL import Image, ImageDraw

from build_behemoth_sheet import parts

CRUMB = 8  # loose bits smaller than this are left over from the cuts
ZOOM = 8  # the pieces are smoothed this much before turning, so outlines stay whole


def _twice(a):
    """Scale2x: doubles pixel art keeping its diagonals clean."""
    p = np.pad(a, ((1, 1), (1, 1), (0, 0)))
    up, down, left, right = p[:-2, 1:-1], p[2:, 1:-1], p[1:-1, :-2], p[1:-1, 2:]

    def same(x, y):
        return (x == y).all(axis=2)
    out = np.repeat(np.repeat(a, 2, axis=0), 2, axis=1)
    for dy, dx, one, two, other_one, other_two in (
            (0, 0, left, up, down, right), (0, 1, up, right, left, down),
            (1, 0, down, left, right, up), (1, 1, right, down, up, left)):
        pick = same(one, two) & ~same(one, other_one) & ~same(two, other_two)
        out[dy::2, dx::2][pick] = one[pick]
    return out


class Move:
    """Turns by `angle` degrees around `pivot` (positive brings what hangs below
    it to the right), stretches by `scale` and slides by `by`."""

    def __init__(self, pivot=(0, 0), angle=0.0, scale=(1.0, 1.0), by=(0.0, 0.0)):
        turn = math.radians(angle)
        cos, sin = math.cos(turn), math.sin(turn)
        linear = np.array([[cos, sin], [-sin, cos]]) @ np.diag(scale)
        pivot = np.array(pivot, float)
        self.matrix = np.eye(3)
        self.matrix[:2, :2] = linear
        self.matrix[:2, 2] = pivot + by - linear @ pivot

    def then(self, parent):
        """The same move, carried along by the piece this one hangs from."""
        out = Move()
        out.matrix = parent.matrix @ self.matrix
        return out


class View:
    """One drawing cut in pieces. `pieces` maps a name to its outline (a list of
    points); every pixel out of them all is the "body". `keep` lists outlines that
    also stay in the body, so no hole opens behind a piece that moves."""

    def __init__(self, image, pieces, keep=()):
        self.width, self.height = image.size
        pixels = np.array(image.convert("RGBA"))
        body = pixels.copy()
        self._pieces = {}
        for name, points in pieces.items():
            inside = self._inside(points)
            self._pieces[name] = self._smooth(np.where(inside[..., None], pixels, 0))
            body[inside] = 0
        for points in keep:
            inside = self._inside(points)
            body[inside] = pixels[inside]
        self._pieces["body"] = self._smooth(body)

    def _inside(self, points):
        mask = Image.new("1", (self.width * 4, self.height * 4))
        ImageDraw.Draw(mask).polygon([(x * 4, y * 4) for x, y in points], fill=1)
        return np.array(mask)[2::4, 2::4]

    @staticmethod
    def _smooth(pixels):
        for _ in range(int(math.log2(ZOOM))):
            pixels = _twice(pixels)
        return pixels

    def pose(self, moves, order, size, feet, ground, crumb=CRUMB):
        """A frame of size x size with the pieces drawn in `order`; the drawing's
        point `feet` lands on the frame's point `ground`."""
        frame = np.zeros((size, size, 4), np.uint8)
        ys, xs = np.mgrid[0:size, 0:size] + 0.5
        spots = np.stack([xs - ground[0] + feet[0], ys - ground[1] + feet[1], np.ones_like(xs)])
        for name in order:
            back = np.linalg.inv(moves.get(name, Move()).matrix)
            x, y, _ = np.einsum("ij,jkl->ikl", back, spots)
            col, row = np.floor(x * ZOOM).astype(int), np.floor(y * ZOOM).astype(int)
            piece = self._pieces[name]
            valid = (col >= 0) & (row >= 0) & (col < piece.shape[1]) & (row < piece.shape[0])
            found = np.zeros_like(frame)
            found[valid] = piece[row[valid], col[valid]]
            seen = found[..., 3] > 0
            frame[seen] = found[seen]
        for bit in parts(frame[..., 3] > 0, 1):
            if bit.sum() < crumb:
                frame[bit] = 0
        return Image.fromarray(frame)


def flash(frame, amount):
    """The frame lit up in white, for the moment a hit lands."""
    a = np.array(frame).astype(float)
    a[..., :3] += (255 - a[..., :3]) * amount
    return Image.fromarray(a.round().astype(np.uint8))
