"""Small sound-synthesis helpers.  Every sound in the game made with these is
computed here from noise and sine waves, so the audio belongs to the project.

Needs numpy and ffmpeg (with libvorbis) on the PATH.
"""
import os
import subprocess
import tempfile
import wave

import numpy as np

RATE = 44100


def seconds(n):
    return int(round(n * RATE))


def shaped_noise(n, rng, curve):
    """Noise of n samples whose spectrum follows curve(freqs) (a gain per Hz).

    It is made in the frequency domain, so it loops without a seam.
    """
    spec = rng.normal(size=n // 2 + 1) + 1j * rng.normal(size=n // 2 + 1)
    freqs = np.fft.rfftfreq(n, 1.0 / RATE)
    spec *= curve(freqs)
    out = np.fft.irfft(spec, n)
    return out / (np.max(np.abs(out)) + 1e-9)


def band(lo, hi, slope=2.0):
    """A soft band-pass gain curve between lo and hi Hz."""
    def curve(f):
        f = np.maximum(f, 1.0)
        g = 1.0 / (1.0 + (lo / f) ** (2 * slope)) / (1.0 + (f / hi) ** (2 * slope))
        return g
    return curve


def lowpass(signal, cutoff, slope=2.0):
    return filter_fft(signal, lambda f: 1.0 / (1.0 + (np.maximum(f, 1.0) / cutoff) ** (2 * slope)))


def highpass(signal, cutoff, slope=2.0):
    return filter_fft(signal, lambda f: 1.0 / (1.0 + (cutoff / np.maximum(f, 1.0)) ** (2 * slope)))


def filter_fft(signal, curve):
    n = len(signal)
    spec = np.fft.rfft(signal) * curve(np.fft.rfftfreq(n, 1.0 / RATE))
    return np.fft.irfft(spec, n)


def envelope(n, attack, decay, curve=4.0):
    """Fast rise over `attack` seconds, then an exponential fall over `decay`."""
    t = np.arange(n) / RATE
    a = np.clip(t / max(attack, 1e-4), 0.0, 1.0)
    d = np.exp(-np.maximum(t - attack, 0.0) * curve / max(decay, 1e-4))
    return a * d


def sweep(n, f0, f1, shape="exp"):
    """Phase of a tone that glides from f0 to f1 Hz over n samples."""
    t = np.linspace(0.0, 1.0, n, endpoint=False)
    if shape == "exp":
        f = f0 * (f1 / f0) ** t
    else:
        f = f0 + (f1 - f0) * t
    return 2 * np.pi * np.cumsum(f) / RATE


def normalize(signal, peak=0.9):
    m = np.max(np.abs(signal))
    return signal if m < 1e-9 else signal * (peak / m)


def fade(signal, fade_in=0.004, fade_out=0.02):
    s = signal.copy()
    a, b = seconds(fade_in), seconds(fade_out)
    if a:
        s[:a] *= np.linspace(0, 1, a)
    if b:
        s[-b:] *= np.linspace(1, 0, b)
    return s


def write_ogg(path, signal, quality=4):
    """Writes mono or stereo (n, 2) float audio in -1..1 as Ogg Vorbis."""
    data = np.clip(signal, -1.0, 1.0)
    channels = 1 if data.ndim == 1 else data.shape[1]
    pcm = (data * 32767).astype("<i2")
    with tempfile.TemporaryDirectory() as tmp:
        wav = os.path.join(tmp, "out.wav")
        with wave.open(wav, "wb") as fh:
            fh.setnchannels(channels)
            fh.setsampwidth(2)
            fh.setframerate(RATE)
            fh.writeframes(pcm.tobytes())
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis",
                        "-q:a", str(quality), "-map_metadata", "-1", path], check=True)
