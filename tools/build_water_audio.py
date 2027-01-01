"""Makes the sounds of water from nothing but numbers.

Run from the project folder: python3 tools/build_water_audio.py
Needs numpy.
"""
import numpy as np

from build_beyond_audio import RATE, clock, ease, filtered, noise, save


def drops(seconds, count, start, end, low, high, seed, fall=26.0, level=1.0):
    """Little bubbles that close: each one a short tone that slides up."""
    source = np.random.default_rng(seed)
    sound = np.zeros(int(seconds * RATE))
    for _ in range(count):
        at = start + (end - start) * source.random() ** 1.5
        pitch = low * (high / low) ** source.random()
        length = min(0.16, seconds - at - 0.005)
        if length <= 0.01:
            continue
        t = clock(length)
        slide = pitch * (1.0 + 2.2 * t / 0.16)
        tone = np.sin(2 * np.pi * np.cumsum(slide) / RATE) * np.exp(-t * fall * (0.7 + source.random())) * np.minimum(t / 0.002, 1.0)
        first = int(at * RATE)
        sound[first:first + len(tone)] += tone * (0.3 + 0.7 * source.random()) * level
    return sound


def step():
    t = clock(0.34)
    body = noise(0.34, 500, 4200, -0.2, 31) * np.exp(-t * 17.0) * ease(0.0, 0.018, t)
    body += noise(0.34, 160, 700, 0.0, 32) * np.exp(-t * 22.0) * 0.5
    save("water_step.wav", body * 0.6 + drops(0.34, 12, 0.03, 0.24, 500, 1700, 33, level=0.20), 0.5, 0.05)


def small():
    t = clock(0.62)
    body = noise(0.62, 380, 5200, -0.25, 34) * np.exp(-t * 9.0) * ease(0.0, 0.02, t)
    save("splash_small.wav", body * 0.7 + drops(0.62, 22, 0.05, 0.5, 420, 1500, 35, level=0.20), 0.6, 0.10)


def big():
    t = clock(1.5)
    pitch = 62 + 120 * np.exp(-t * 16.0)
    sound = np.sin(2 * np.pi * np.cumsum(pitch) / RATE) * np.exp(-t * 9.0) * 0.7
    sound += noise(1.5, 220, 5600, -0.35, 36) * np.exp(-t * 4.6) * ease(0.0, 0.02, t) * 1.1
    rain = noise(1.5, 1800, 8200, -0.1, 37) * ease(0.16, 0.42, t) * np.exp(-np.maximum(t - 0.35, 0.0) * 4.2) * 0.26
    save("splash_big.wav", sound + rain + drops(1.5, 52, 0.12, 1.25, 240, 1300, 38, 18.0, 0.22), 0.85, 0.25)


def stroke():
    t = clock(0.72)
    swish = noise(0.72, 260, 2600, -0.35, 39) * np.exp(-((t - 0.22) * 6.5) ** 2)
    save("swim_stroke.wav", swish * 0.8 + drops(0.72, 12, 0.18, 0.6, 380, 1100, 40, level=0.13), 0.42, 0.12)


def out():
    t = clock(0.8)
    rush = noise(0.8, 420, 5200, -0.2, 41) * ease(0.0, 0.05, t) * np.exp(-t * 6.0)
    save("water_out.wav", rush * 0.7 + drops(0.8, 30, 0.12, 0.72, 700, 2400, 42, 30.0, 0.16), 0.5, 0.12)


def bubbles():
    save("water_bubbles.wav", drops(0.9, 15, 0.0, 0.7, 210, 620, 43, 15.0), 0.5, 0.1)


def under():
    """Loops without a seam: noise of a whole number of turns."""
    seconds = 6.0
    t = clock(seconds)
    wave = 1.0 + 0.28 * np.sin(2 * np.pi * t / 3.0) + 0.16 * np.sin(2 * np.pi * t / 2.0 + 1.0)
    save("under_water.wav", filtered(noise(seconds, 40, 420, -0.6, 44) * wave, 30, 600), 0.55, 0.0)


if __name__ == "__main__":
    for make in [step, small, big, stroke, out, bubbles, under]:
        make()
