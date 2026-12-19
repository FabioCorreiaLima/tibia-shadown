#!/usr/bin/env python3
"""Synthesizes the weather sounds:

  audio/ambient/rain_loop.ogg   20 s of steady rain that loops without a seam
  audio/ambient/thunder.ogg     a far thunder roll for the lightning flashes

Run from the repository root:  python3 tools/audio/build_ambient.py
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import synth as sy  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "audio", "ambient")


def rain_loop(length=20.0, seed=7):
    rng = np.random.default_rng(seed)
    n = sy.seconds(length)
    chans = []
    for c in range(2):
        hiss = sy.shaped_noise(n, rng, sy.band(400, 4800, 1.5)) * 0.5
        body = sy.shaped_noise(n, rng, sy.band(120, 900, 1.5)) * 0.35
        # slow swells in the rain's strength, periodic over the loop
        t = np.arange(n) / n
        swell = 0.85 + 0.15 * np.sin(2 * np.pi * (2 * t + 0.3 * c)) * np.sin(2 * np.pi * (3 * t + 0.1))
        sig = (hiss + body) * swell
        # single drops on leaves and puddles, placed around the loop
        drop_len = sy.seconds(0.05)
        tt = np.arange(drop_len) / sy.RATE
        for _ in range(int(length * 70)):
            at = rng.integers(0, n)
            f = rng.uniform(1400, 5200)
            amp = rng.uniform(0.04, 0.22)
            drop = np.sin(2 * np.pi * f * tt * (1 - 0.6 * tt / tt[-1])) * np.exp(-tt * rng.uniform(80, 260)) * amp
            idx = (at + np.arange(drop_len)) % n
            sig[idx] += drop
        chans.append(sig)
    stereo = np.stack(chans, axis=1)
    return sy.normalize(stereo, 0.55)


def thunder(seed=11):
    rng = np.random.default_rng(seed)
    n = sy.seconds(5.0)
    t = np.arange(n) / sy.RATE
    rumble = sy.shaped_noise(n, rng, lambda f: 1.0 / (1.0 + (np.maximum(f, 1) / 90.0) ** 3) / np.maximum(f, 20) ** 0.5)
    crack = sy.shaped_noise(n, rng, sy.band(200, 2500, 1.5))
    env = sy.envelope(n, 0.08, 4.2, 3.0)
    # a few swells as the roll echoes
    for at, w in ((0.6, 0.5), (1.4, 0.35), (2.3, 0.25)):
        env += w * np.exp(-((t - at) / 0.35) ** 2)
    crack_env = sy.envelope(n, 0.01, 0.5, 5.0)
    sig = rumble * env + 0.25 * crack * crack_env
    sig = sy.fade(sig, 0.01, 0.6)
    mono = sy.normalize(sig, 0.8)
    return np.stack([mono, np.roll(mono, 300)], axis=1)


def main():
    os.makedirs(OUT, exist_ok=True)
    sy.write_ogg(os.path.join(OUT, "rain_loop.ogg"), rain_loop(), 3)
    sy.write_ogg(os.path.join(OUT, "thunder.ogg"), thunder(), 3)
    print("ambient sounds written to", OUT)


if __name__ == "__main__":
    main()
