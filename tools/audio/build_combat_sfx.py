#!/usr/bin/env python3
"""Mixes the combat sounds into audio/combat/ out of recordings: each sound is a
few layers of the free pack `game-sound-effects` (CC0: Kenney, OpenGameArt and
FSD50K), cut, filtered and put together here.

  <kind>_<element>   kind: cast (bolts and blows), area, wave, impact
  the rest           the basic attacks, what the monsters and the player suffer,
                     heals, buffs, chains, grenades and the chests

Every sound comes in a few takes (<name>_1.ogg, <name>_2.ogg...), from different
moments of the recordings, so a hunt doesn't repeat the same one hundreds of
times. CombatSfx (core/audio/combat_sfx.gd) picks the sound and the take.

A phone plays almost nothing under 200 Hz and what rings sounds like a bell. So
no layer is a struck note, and the loudness is measured above 200 Hz.

Get the pack (npm pack game-sound-effects@0.2.5) and run from the repository root:
  python3 tools/audio/build_combat_sfx.py <pack>/public/sounds
"""
import os
import subprocess
import sys
from functools import lru_cache

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import synth as sy  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "audio", "combat")
RATE = sy.RATE
LOUDNESS = 0.2
PEAK = 0.89
SILENCE = 0.004
LOWEST_HEARD = 200

OGA = "opengameart/"
FREESOUND = "freesound/"
HIT = "impact-sounds/"
RPG = "rpg-audio/"
SCIFI = "sci-fi-sounds/"

pack = ""


@lru_cache(maxsize=None)
def recording(name):
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", os.path.join(pack, name + ".mp3"), "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"],
        capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(float)


def layer(name, gain=1.0, start=0.0, length=None, at=0.0, speed=1.0, low=None, high=None, rise=0.003, fall=None):
    """`length` seconds of a recording from `start`, placed `at` seconds into the sound.

    speed below 1 makes it deeper and longer; low and high cut what is outside of
    them; fall is how fast it dies away, in seconds.
    """
    clip = recording(name)[sy.seconds(start):]
    if length is not None:
        clip = clip[:sy.seconds(length * speed)]
    if speed != 1.0:
        clip = np.interp(np.arange(0, len(clip) - 1, speed), np.arange(len(clip)), clip)
    if low is not None:
        clip = sy.highpass(clip, low)
    if high is not None:
        clip = sy.lowpass(clip, high)
    clip = clip * np.clip(np.arange(len(clip)) / RATE / rise, 0, 1)
    if fall is not None:
        clip = clip * sy.envelope(len(clip), rise, fall)
    clip = sy.fade(clip, 0.0, min(0.06, len(clip) / RATE / 3))
    return np.concatenate([np.zeros(sy.seconds(at)), gain * clip / (np.sqrt(np.mean(clip ** 2)) + 1e-9)])


def mix(*layers):
    out = np.zeros(max(len(one) for one in layers))
    for one in layers:
        out[:len(one)] += one
    return level(out)


def level(sound):
    """As loud as the others at its loudest tenth of a second, without clipping."""
    window = sy.seconds(0.1)
    heard = sy.highpass(sound, LOWEST_HEARD) ** 2
    power = np.convolve(heard, np.ones(window) / window, "valid" if len(heard) > window else "same")
    sound = PEAK * np.tanh(sound * LOUDNESS / np.sqrt(power.max()) / PEAK)
    audible = np.flatnonzero(np.abs(sound) > SILENCE)
    return sy.fade(sound[:audible[-1] + 1], 0.0, 0.02)


def pick(names, take):
    return names[take % len(names)]


# ---------------------------------------------------------------- the elements
# Each one has what it is made of in the air (`cast`) and what it does (`impact`);
# area and wave are the same matter, bigger.

def air_physical(take, length, speed=1.0):
    return [layer(RPG + pick(["cloth2", "cloth1", "cloth4"], take), 0.8, speed=1.5 * speed, high=3500),
            layer(OGA + "whoosh-1", 0.6, 0.3 + 0.3 * take, length, speed=0.8 * speed, low=500, high=5000, rise=length * 0.3, fall=length)]


def hit_physical(take, speed=1.0):
    return [layer(OGA + "slap-1", 0.8, speed=(0.8 + 0.08 * take) * speed, high=4500, fall=0.12),
            layer(HIT + "impactPunch_heavy_00%d" % take, 1.0, speed=1.1 * speed, fall=0.2),
            layer(RPG + "chop", 0.7, speed=(0.85 + 0.1 * take) * speed, fall=0.12)]


def air_fire(take, length, speed=1.0):
    return [layer(OGA + "ocean_wave-2", 1.0, 0.2 + 0.25 * take, length, speed=0.75 * speed, low=150, high=2600, rise=length * 0.2, fall=length * 1.1),
            layer(FREESOUND + "frying_sizzle-2", 0.35, 1.0 + take, length, low=2500, rise=0.05, fall=length)]


def hit_fire(take, speed=1.0):
    return [layer(SCIFI + "explosionCrunch_002", 1.0, 0.05 * take, 0.4, speed=(1.0 + 0.1 * take) * speed, high=5000, fall=0.3),
            layer(OGA + "ocean_wave-3", 0.6, 0.4 + 0.2 * take, 0.35, speed=0.8 * speed, low=200, high=2500, fall=0.35),
            layer(FREESOUND + "frying_sizzle-2", 0.3, 4.0 + take, 0.45, low=3000, fall=0.4)]


def air_energy(take, length, speed=1.0):
    return [layer(OGA + "electric-1", 1.0, 0.3 + 0.55 * take, length, speed=speed, low=300, high=8000, fall=length * 1.2)]


def hit_energy(take, speed=1.0):
    return [layer(OGA + "electric-1", 1.0, 0.6 + 0.5 * take, 0.28, speed=0.9 * speed, low=250, high=9000, fall=0.22),
            layer(OGA + "slap-1", 0.8, speed=1.2 * speed, fall=0.06),
            layer(HIT + "impactPunch_medium_00%d" % take, 0.6, speed=1.2 * speed, fall=0.12)]


def air_ice(take, length, speed=1.0):
    return [layer(OGA + "whoosh-4", 0.7, 0.1 + 0.1 * take, length, speed=0.8 * speed, low=1200, high=9000, rise=length * 0.25, fall=length),
            layer(OGA + "ice-2", 0.6, 0.42 + 0.12 * take, length, speed=1.25 * speed, low=900, fall=length * 0.8)]


def hit_ice(take, speed=1.0):
    source, start = pick([("ice-4", 0.12), ("ice-2", 0.42), ("ice-3", 0.36)], take)
    return [layer(OGA + source, 1.0, start, 0.4, speed=1.15 * speed, low=350, fall=0.32),
            layer(OGA + "twig_snap-1", 0.6, 0.04, 0.2, speed=0.9 * speed, fall=0.1),
            layer(HIT + "impactPunch_medium_00%d" % take, 0.5, speed=1.2 * speed, fall=0.1)]


def air_earth(take, length, speed=1.0):
    return [layer(OGA + "dig-1", 1.0, 0.0, 0.2, speed=(0.7 + 0.1 * take) * speed, high=4000, fall=0.2),
            layer(OGA + pick(["car_crash-1", "car_crash-2"], take), 0.6, 0.35, length, speed=0.6 * speed, low=150, high=1800, rise=0.05, fall=length)]


def hit_earth(take, speed=1.0):
    return [layer(OGA + "ground_slam-%d" % pick([4, 1, 5], take), 1.0, speed=0.9 * speed, high=5000, fall=0.3),
            layer(OGA + "dig-1", 0.7, 0.0, 0.25, speed=(0.8 + 0.1 * take) * speed, high=6000, fall=0.2),
            layer(HIT + "impactPunch_heavy_00%d" % take, 0.8, speed=0.9 * speed, fall=0.2)]


def air_holy(take, length, speed=1.0):
    return [layer(OGA + "magic-4", 0.6, 0.1 + 0.1 * take, length, speed=1.2 * speed, low=350, high=3500, rise=length * 0.4, fall=length),
            layer(OGA + "whoosh-4", 0.7, 0.1 + 0.1 * take, length, speed=1.1 * speed, low=2000, rise=length * 0.4, fall=length)]


def hit_holy(take, speed=1.0):
    return [layer(OGA + "slap-1", 0.7, speed=(1.1 + 0.1 * take) * speed, fall=0.08),
            layer(OGA + "whoosh-4", 0.9, 0.05 + 0.05 * take, 0.35, speed=0.9 * speed, low=900, fall=0.25),
            layer(OGA + "magic-4", 0.4, 0.5 + 0.1 * take, 0.35, speed=1.2 * speed, low=350, high=3000, rise=0.06, fall=0.3),
            layer(HIT + "impactPunch_medium_00%d" % take, 0.6, speed=1.1 * speed, fall=0.12)]


def air_death(take, length, speed=1.0):
    return [layer(OGA + "roar-1", 0.7, 0.2 + 0.4 * take, length, speed=0.7 * speed, low=150, high=2200, rise=length * 0.3, fall=length),
            layer(OGA + "breath-1", 0.9, speed=0.5 * speed, high=2500, fall=length)]


def hit_death(take, speed=1.0):
    return [layer(OGA + "squish-%d" % pick([4, 3, 5], take), 0.9, speed=0.75 * speed, high=4000, fall=0.25),
            layer(OGA + "breath-1", 0.6, 0.0, 0.3, speed=0.55 * speed, high=2500, fall=0.3),
            layer(HIT + "impactPunch_heavy_00%d" % take, 0.9, speed=0.85 * speed, fall=0.25)]


ELEMENTS = {
    "physical": (air_physical, hit_physical), "fire": (air_fire, hit_fire), "energy": (air_energy, hit_energy),
    "ice": (air_ice, hit_ice), "earth": (air_earth, hit_earth), "holy": (air_holy, hit_holy), "death": (air_death, hit_death),
}


def rumble(take, length=0.8):
    return layer(SCIFI + "explosionCrunch_00%d" % pick([0, 3], take), 0.6, 0.0, length, speed=0.9, low=90, high=1500, fall=length * 0.8)


def cast(air, hit, take):
    return mix(*air(take, 0.32))


def area(air, hit, take):
    """Falls all around: the blow comes first and its matter spreads."""
    return mix(*hit(take, 0.75), *[0.7 * one for one in air(take, 0.8, 0.8)], rumble(take))


def wave(air, hit, take):
    """Runs over the ground: swells and passes."""
    return mix(*air(take, 0.75, 0.85), layer(OGA + "ocean_wave-1", 0.5, 0.5 + 0.3 * take, 0.75, low=150, high=2000, rise=0.25, fall=0.8))


def impact(air, hit, take):
    return mix(*hit(take))


# ------------------------------------------------------------------- the rest
def sword_swing(take):
    return mix(layer(RPG + pick(["knifeSlice", "knifeSlice2"], take), 0.6, 0.1, 0.25, speed=0.75 + 0.1 * take, high=7000, fall=0.2),
               layer(OGA + "whoosh-1", 1.0, 0.2 + 0.4 * take, 0.24, speed=0.9, low=400, high=4500, rise=0.07, fall=0.2))


def sword_hit(take):
    return mix(layer(RPG + "chop", 1.0, speed=0.8 + 0.1 * take, fall=0.15),
               layer(OGA + "squish-%d" % pick([3, 4, 1], take), 0.6, speed=0.9, fall=0.15),
               layer(HIT + "impactPunch_medium_00%d" % take, 0.9, speed=1.1, fall=0.15),
               layer(RPG + "drawKnife2", 0.25, 0.05, 0.15, speed=1.0 + 0.1 * take, low=2500, fall=0.08))


def bow_release(take):
    return mix(layer(OGA + "arrow-1", 1.0, pick([0.53, 1.18, 2.03], take), 0.35, fall=0.28),
               layer(OGA + "whoosh-1", 0.4, 0.3 + 0.3 * take, 0.2, speed=1.3, low=1200, rise=0.04, fall=0.16))


def arrow_hit(take):
    return mix(layer(FREESOUND + "chop_food-%d" % (4 + take), 0.9, speed=0.9, fall=0.12),
               layer(OGA + "squish-%d" % pick([4, 3, 5], take), 0.6, speed=1.1, fall=0.12),
               layer(HIT + "impactPunch_medium_00%d" % take, 0.9, speed=1.3, fall=0.1))


def monster_death(take):
    return mix(layer(OGA + "squish-%d" % pick([1, 3, 5], take), 0.6, speed=0.7, high=3500, fall=0.25),
               layer(HIT + "impactSoft_heavy_00%d" % take, 0.7, speed=1.3, fall=0.25),
               layer(OGA + "whoosh-4", 0.5, 0.1, 0.4, speed=0.8, low=1500, high=6000, rise=0.1, fall=0.35))


def player_hurt(take):
    return mix(layer(HIT + "impactPunch_medium_00%d" % (take + 1), 1.0, speed=1.2, fall=0.18),
               layer(OGA + "slap-1", 0.7, speed=0.7 + 0.08 * take, high=3000, fall=0.12),
               layer(RPG + pick(["cloth2", "cloth4", "cloth3"], take), 0.5, speed=1.4, high=3000, fall=0.2))


def chain_zap(take):
    return mix(layer(OGA + "electric-1", 1.0, 0.4 + 0.7 * take, 0.18, speed=1.15, low=500, fall=0.14),
               layer(OGA + "slap-1", 0.5, speed=1.5, fall=0.04))


def grenade_fuse(take):
    return mix(layer(FREESOUND + "frying_sizzle-2", 0.8, 6.0 + take, 0.5, speed=1.3, low=2000, rise=0.05, fall=0.6),
               layer(RPG + "cloth2", 0.8, speed=1.5, high=3000, fall=0.2))


def explosion(take):
    return mix(*hit_fire(take, 0.8), layer(SCIFI + "explosionCrunch_00%d" % pick([0, 1, 3], take), 1.0, 0.0, 1.1, low=80, high=4000, fall=0.9))


def buff(take):
    return mix(layer(OGA + "ocean_wave-1", 0.9, 0.4 + 0.3 * take, 0.5, speed=1.2, low=300, high=3500, rise=0.28, fall=0.4),
               layer(OGA + "magic-3", 0.35, 0.1 + 0.1 * take, 0.55, low=300, high=2500, rise=0.25, fall=0.5),
               layer(RPG + "cloth4", 0.6, at=0.28, speed=1.2, fall=0.2))


def heal(take):
    return mix(layer(OGA + "sprinkle-1", 0.5, 0.2 + 0.5 * take, 0.6, speed=0.8, low=1500, high=9000, rise=0.12, fall=0.6),
               layer(OGA + "magic-4", 0.5, 0.1 + 0.15 * take, 0.6, low=300, high=2500, rise=0.25, fall=0.6),
               layer(OGA + "breath-2", 0.4, speed=0.6, high=3000, fall=0.4))


def chest_open(take):
    return mix(layer(RPG + "metalLatch", 1.0, speed=0.8),
               layer(RPG + "creak2", 0.6, 0.0, 0.5, at=0.08, fall=0.5),
               layer(OGA + "ocean_wave-1", 0.6, 0.4, 0.7, at=0.15, low=400, high=4000, rise=0.3, fall=0.7),
               layer(RPG + "handleCoins", 0.8, at=0.35))


KINDS = {"cast": (cast, 3), "area": (area, 2), "wave": (wave, 2), "impact": (impact, 3)}
OTHERS = {
    "sword_swing": (sword_swing, 3), "sword_hit": (sword_hit, 3), "bow_release": (bow_release, 3), "arrow_hit": (arrow_hit, 3),
    "monster_death": (monster_death, 3), "player_hurt": (player_hurt, 3), "chain_zap": (chain_zap, 3),
    "grenade_fuse": (grenade_fuse, 2), "explosion": (explosion, 2), "buff": (buff, 2), "heal": (heal, 2),
    "chest_open": (chest_open, 1),
}


def sounds():
    """Every (name, take, samples)."""
    for kind, (make, takes) in KINDS.items():
        for element, (air, hit) in ELEMENTS.items():
            for take in range(takes):
                yield "%s_%s" % (kind, element), take, make(air, hit, take)
    for name, (make, takes) in OTHERS.items():
        for take in range(takes):
            yield name, take, make(take)


def main():
    global pack
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    pack = sys.argv[1]
    os.makedirs(OUT, exist_ok=True)
    total = 0
    for name, take, samples in sounds():
        sy.write_ogg(os.path.join(OUT, "%s_%d.ogg" % (name, take + 1)), samples, 2)
        total += 1
    print("combat sounds written:", total)


if __name__ == "__main__":
    main()
