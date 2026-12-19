#!/usr/bin/env python3
"""Synthesizes the combat sounds into audio/combat/:

  basic attacks   sword_swing, sword_hit, bow_release, arrow_hit
  spell casts     cast_<element> for physical, fire, energy, ice, earth,
                  holy and death
  spell impacts   impact_<element> for the same seven elements
  special         wave_sweep, chain_zap, grenade_tick, explosion,
                  buff_shimmer, heal_chime

Everything is made from shaped noise and sine waves (tools/audio/synth.py),
so the sounds belong to the project.  CombatSfx (core/audio/combat_sfx.gd)
picks them by spell kind and element.

Run from the repository root:  python3 tools/audio/build_combat_sfx.py
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import synth as sy  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "audio", "combat")
RATE = sy.RATE


def t_of(n):
    return np.arange(n) / RATE


def swept_noise(n, rng, centre_start, centre_end, width=0.8):
    """Noise whose band glides from centre_start to centre_end Hz."""
    win, hop = 1024, 256
    noise = rng.normal(size=n + win)
    out = np.zeros(n + win)
    norm = np.zeros(n + win)
    window = np.hanning(win)
    freqs = np.fft.rfftfreq(win, 1.0 / RATE)
    frames = max(1, (n - 1) // hop + 1)
    for k in range(frames):
        a = k * hop
        frac = min(1.0, a / max(1, n))
        centre = centre_start * (centre_end / centre_start) ** frac
        lo, hi = centre * (1 - width * 0.5), centre * (1 + width)
        gain = 1.0 / (1.0 + (lo / np.maximum(freqs, 1)) ** 4) / (1.0 + (freqs / hi) ** 4)
        spec = np.fft.rfft(noise[a:a + win] * window) * gain
        out[a:a + win] += np.fft.irfft(spec, win) * window
        norm[a:a + win] += window ** 2
    return (out / np.maximum(norm, 1e-3))[:n]


def tones(n, partials, decay_each):
    """A struck sound: sine partials (Hz, level), each fading over its decay."""
    t = t_of(n)
    sig = np.zeros(n)
    for (f, level), dec in zip(partials, decay_each):
        sig += level * np.sin(2 * np.pi * f * t) * np.exp(-t * 4.0 / dec)
    return sig


def clicks(n, rng, count, lo, hi, length=0.01, level=(0.3, 1.0)):
    """Short bright clicks scattered over n samples (crackle, gravel, glass)."""
    sig = np.zeros(n)
    m = sy.seconds(length)
    tt = t_of(m)
    for _ in range(count):
        at = rng.integers(0, max(1, n - m))
        f = rng.uniform(lo, hi)
        sig[at:at + m] += rng.uniform(*level) * np.sin(2 * np.pi * f * tt) * np.exp(-tt * 6.0 / length)
    return sig


def boom(n, rng, f0=90, f1=40, decay=0.4):
    t = t_of(n)
    tone = np.sin(sy.sweep(n, f0, f1)) * np.exp(-t * 4.0 / decay)
    rumble = sy.lowpass(rng.normal(size=n), 400) * np.exp(-t * 4.0 / (decay * 1.4))
    return tone + 0.8 * sy.normalize(rumble, 1.0)


def finish(sig, peak=0.85, fade_out=0.03):
    return sy.normalize(sy.fade(sig, 0.002, fade_out), peak)


# ------------------------------------------------------------------ sounds
def sword_swing(rng):
    n = sy.seconds(0.28)
    env = np.sin(np.pi * np.clip(t_of(n) / 0.28, 0, 1)) ** 2
    return finish(swept_noise(n, rng, 500, 2600, 0.6) * env, 0.7)


def sword_hit(rng):
    n = sy.seconds(0.35)
    ring = tones(n, [(820, 0.6), (1310, 0.45), (2170, 0.35), (3190, 0.25)], [0.25, 0.2, 0.14, 0.09])
    hit = sy.highpass(rng.normal(size=n), 1500) * sy.envelope(n, 0.001, 0.03)
    return finish(ring + 0.6 * hit + 0.5 * boom(n, rng, 160, 80, 0.08))


def bow_release(rng):
    n = sy.seconds(0.3)
    t = t_of(n)
    string = np.sin(sy.sweep(n, 220, 170)) * np.exp(-t * 14) * (1 + 0.3 * np.sin(2 * np.pi * 30 * t))
    whoosh = swept_noise(n, rng, 1800, 900, 0.7) * sy.envelope(n, 0.02, 0.18)
    pluck = sy.highpass(rng.normal(size=n), 2500) * sy.envelope(n, 0.001, 0.012)
    return finish(string + 0.4 * whoosh + 0.5 * pluck, 0.75)


def arrow_hit(rng):
    n = sy.seconds(0.22)
    thunk = boom(n, rng, 180, 90, 0.07)
    wood = tones(n, [(430, 0.5), (690, 0.3)], [0.06, 0.04])
    return finish(thunk + wood, 0.8)


def cast_physical(rng):
    n = sy.seconds(0.3)
    env = np.sin(np.pi * np.clip(t_of(n) / 0.3, 0, 1)) ** 2
    return finish(swept_noise(n, rng, 300, 1400, 0.7) * env, 0.7)


def impact_physical(rng):
    n = sy.seconds(0.25)
    return finish(boom(n, rng, 140, 60, 0.09) + 0.3 * clicks(n, rng, 6, 300, 900, 0.008))


def cast_fire(rng):
    n = sy.seconds(0.45)
    t = t_of(n)
    roar = swept_noise(n, rng, 400, 1600, 0.9) * np.clip(t / 0.08, 0, 1) * np.exp(-np.maximum(t - 0.1, 0) * 7)
    crackle = clicks(n, rng, 40, 1500, 5000, 0.006, (0.1, 0.5))
    return finish(roar + crackle, 0.75)


def impact_fire(rng):
    n = sy.seconds(0.5)
    blast = boom(n, rng, 110, 45, 0.25)
    crackle = clicks(n, rng, 50, 1200, 4500, 0.007, (0.1, 0.6)) * np.exp(-t_of(n) * 5)
    whump = swept_noise(n, rng, 1200, 300, 0.9) * sy.envelope(n, 0.005, 0.25)
    return finish(blast + crackle + 0.6 * whump)


def cast_energy(rng):
    n = sy.seconds(0.28)
    t = t_of(n)
    phase = sy.sweep(n, 1900, 260)
    zap = np.sign(np.sin(phase)) * 0.5 + np.sin(phase * 2.01) * 0.3
    buzz = 1 + 0.5 * np.sign(np.sin(2 * np.pi * 70 * t))
    return finish(sy.lowpass(zap * buzz, 6000) * sy.envelope(n, 0.003, 0.22), 0.6)


def impact_energy(rng):
    n = sy.seconds(0.3)
    crack = sy.highpass(rng.normal(size=n), 2500) * sy.envelope(n, 0.001, 0.05)
    zap = np.sin(sy.sweep(n, 1400, 200)) * sy.envelope(n, 0.002, 0.2)
    return finish(crack + 0.6 * zap + 0.3 * clicks(n, rng, 12, 2000, 6000, 0.004), 0.75)


def cast_ice(rng):
    n = sy.seconds(0.5)
    shimmer = np.zeros(n)
    for k in range(9):
        at = sy.seconds(0.03 * k)
        m = n - at
        f = rng.uniform(2200, 5200)
        shimmer[at:] += 0.4 * np.sin(2 * np.pi * f * t_of(m)) * np.exp(-t_of(m) * 18)
    air = swept_noise(n, rng, 3500, 2000, 0.6) * sy.envelope(n, 0.05, 0.35)
    return finish(shimmer + 0.4 * air, 0.65)


def impact_ice(rng):
    n = sy.seconds(0.4)
    glass = clicks(n, rng, 40, 2500, 7000, 0.012, (0.2, 1.0)) * np.exp(-t_of(n) * 7)
    burst = sy.highpass(rng.normal(size=n), 1800) * sy.envelope(n, 0.001, 0.08)
    return finish(glass + 0.6 * burst + 0.4 * boom(n, rng, 200, 120, 0.06), 0.75)


def cast_earth(rng):
    n = sy.seconds(0.45)
    rumble = boom(n, rng, 75, 50, 0.35)
    grit = clicks(n, rng, 25, 200, 900, 0.01, (0.1, 0.5))
    return finish(rumble + grit, 0.85)


def impact_earth(rng):
    n = sy.seconds(0.5)
    thump = boom(n, rng, 90, 35, 0.22)
    gravel = clicks(n, rng, 45, 250, 1200, 0.012, (0.1, 0.7)) * np.exp(-t_of(n) * 6)
    return finish(thump + 0.8 * gravel, 0.9)


def cast_holy(rng):
    n = sy.seconds(0.8)
    bell = tones(n, [(880, 0.6), (1320, 0.4), (1760, 0.3), (2640, 0.2), (3520, 0.1)], [0.7, 0.55, 0.45, 0.3, 0.2])
    air = swept_noise(n, rng, 3000, 4500, 0.5) * sy.envelope(n, 0.1, 0.5) * 0.25
    return finish(bell + air, 0.6, 0.1)


def impact_holy(rng):
    n = sy.seconds(0.5)
    chime = tones(n, [(1320, 0.5), (1980, 0.4), (2640, 0.3)], [0.4, 0.3, 0.2])
    burst = swept_noise(n, rng, 2500, 1200, 0.8) * sy.envelope(n, 0.003, 0.15)
    return finish(chime + 0.5 * burst, 0.7)


def cast_death(rng):
    n = sy.seconds(0.6)
    t = t_of(n)
    drone = (np.sin(sy.sweep(n, 120, 80)) + np.sin(sy.sweep(n, 127, 84))) * 0.5
    breath = swept_noise(n, rng, 900, 400, 0.8) * 0.5
    env = np.clip(t / 0.15, 0, 1) * np.exp(-np.maximum(t - 0.2, 0) * 6)
    return finish((drone + breath) * env, 0.7)


def impact_death(rng):
    n = sy.seconds(0.45)
    t = t_of(n)
    thud = boom(n, rng, 80, 40, 0.18)
    hiss = swept_noise(n, rng, 600, 200, 0.9) * np.clip(t / 0.05, 0, 1) * np.exp(-t * 8)
    return finish(thud + 0.7 * hiss, 0.8)


def wave_sweep(rng):
    n = sy.seconds(0.7)
    env = np.sin(np.pi * np.clip(t_of(n) / 0.7, 0, 1))
    return finish(swept_noise(n, rng, 200, 2200, 0.8) * env, 0.7, 0.08)


def chain_zap(rng):
    n = sy.seconds(0.14)
    phase = sy.sweep(n, 2400, 900)
    return finish(np.sign(np.sin(phase)) * sy.envelope(n, 0.002, 0.1) + 0.3 * sy.highpass(rng.normal(size=n), 3000) * sy.envelope(n, 0.001, 0.03), 0.5)


def grenade_tick(rng):
    n = sy.seconds(0.4)
    sig = np.zeros(n)
    m = sy.seconds(0.03)
    for at in (0.0, 0.2):
        a = sy.seconds(at)
        sig[a:a + m] += np.sin(2 * np.pi * 1700 * t_of(m)) * np.exp(-t_of(m) * 140)
    return finish(sig, 0.5)


def explosion(rng):
    n = sy.seconds(1.1)
    t = t_of(n)
    blast = boom(n, rng, 70, 30, 0.7)
    debris = clicks(n, rng, 60, 300, 2500, 0.01, (0.05, 0.4)) * np.exp(-t * 3)
    crack = sy.highpass(rng.normal(size=n), 1000) * sy.envelope(n, 0.001, 0.06)
    return finish(blast + debris + 0.6 * crack, 0.9, 0.2)


def buff_shimmer(rng):
    n = sy.seconds(0.65)
    sig = np.zeros(n)
    for k, f in enumerate((523, 659, 784, 1047)):
        a = sy.seconds(0.08 * k)
        m = n - a
        sig[a:] += 0.5 * np.sin(2 * np.pi * f * t_of(m)) * np.exp(-t_of(m) * 5) * (1 + 0.2 * np.sin(2 * np.pi * 6 * t_of(m)))
    return finish(sig, 0.55, 0.1)


def heal_chime(rng):
    n = sy.seconds(0.8)
    chord = tones(n, [(659, 0.5), (831, 0.4), (988, 0.35), (1319, 0.2)], [0.6, 0.55, 0.5, 0.35])
    t = t_of(n)
    chord *= np.clip(t / 0.03, 0, 1)
    return finish(chord, 0.5, 0.15)


SOUNDS = {
    "sword_swing": sword_swing, "sword_hit": sword_hit, "bow_release": bow_release, "arrow_hit": arrow_hit,
    "cast_physical": cast_physical, "impact_physical": impact_physical,
    "cast_fire": cast_fire, "impact_fire": impact_fire,
    "cast_energy": cast_energy, "impact_energy": impact_energy,
    "cast_ice": cast_ice, "impact_ice": impact_ice,
    "cast_earth": cast_earth, "impact_earth": impact_earth,
    "cast_holy": cast_holy, "impact_holy": impact_holy,
    "cast_death": cast_death, "impact_death": impact_death,
    "wave_sweep": wave_sweep, "chain_zap": chain_zap, "grenade_tick": grenade_tick,
    "explosion": explosion, "buff_shimmer": buff_shimmer, "heal_chime": heal_chime,
}


def main():
    os.makedirs(OUT, exist_ok=True)
    for i, (name, make) in enumerate(SOUNDS.items()):
        sig = make(np.random.default_rng(100 + i))
        sy.write_ogg(os.path.join(OUT, f"{name}.ogg"), sig, 4)
    print("combat sounds written:", len(SOUNDS))


if __name__ == "__main__":
    main()
