"""Lays one square texture over a whole map without a pattern to spot."""
import numpy as np


def quilt(texture, rng, width, height, patch=104, overlap=28):
    """A floor of this size from pieces of the texture, each joined to its
    neighbours along the line where they differ least."""
    source = np.concatenate([np.concatenate([texture, texture], 1)] * 2).astype(np.int32)
    size, step = len(texture), patch - overlap
    out = np.zeros((height + patch, width + patch, 3), np.int32)
    for y in range(0, height, step):
        for x in range(0, width, step):
            old = out[y:y + patch, x:x + patch]
            tried = []
            for _ in range(260):
                sy, sx = rng.randrange(size), rng.randrange(size)
                new = source[sy:sy + patch, sx:sx + patch]
                cost = 0
                if x:
                    cost += np.square(new[::2, :overlap:2] - old[::2, :overlap:2]).sum()
                if y:
                    cost += np.square(new[:overlap:2, ::2] - old[:overlap:2, ::2]).sum()
                tried.append((cost, sy, sx))
            tried.sort()
            _, sy, sx = rng.choice(tried[:6])   # not always the best: that repeats itself
            best = source[sy:sy + patch, sx:sx + patch]
            take = np.ones((patch, patch), bool)
            gap = np.square(best - old).sum(axis=2)
            if x:
                take &= _after_seam(gap[:, :overlap], patch)
            if y:
                take &= _after_seam(gap[:overlap].T, patch).T
            old[take] = best[take]
    return out[:height, :width].astype(np.uint8)


def _after_seam(gap, patch):
    """Which pixels are past the cheapest way down this strip."""
    cost = gap.astype(float)
    for i in range(1, len(cost)):
        near = np.pad(cost[i - 1], 1, constant_values=np.inf)
        cost[i] += np.minimum(np.minimum(near[:-2], near[1:-1]), near[2:])
    at = int(cost[-1].argmin())
    take = np.ones((len(cost), patch), bool)
    for i in range(len(cost) - 1, -1, -1):
        take[i, :at] = False
        if i:
            low = max(at - 1, 0)
            at = low + int(cost[i - 1, low:at + 2].argmin())
    return take
