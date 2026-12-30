"""Makes the sounds of The Center and of every weapon from nothing but numbers.

Run from the project folder: python3 tools/build_center_audio.py [name ...]
Needs numpy, and ffmpeg for the two long layers.
"""
import sys

import numpy as np

from build_beyond_audio import RATE, bell, clock, ease, filtered, lay, noise, room, save


def whistle(seconds, top, low, high, seed, sharp=16.0):
    """Something thin that goes through the air."""
    t = clock(seconds)
    shape = np.exp(-((t - top) * sharp) ** 2)
    pitch = 1.0 + 0.5 * shape
    body = noise(seconds, low, high, -0.1, seed) * shape
    tone = np.sin(2 * np.pi * np.cumsum(high * 0.32 * pitch) / RATE) * shape ** 2 * 0.05
    return body + tone


def thump(seconds, start, end, fall):
    t = clock(seconds)
    pitch = end + (start - end) * np.exp(-t * 22.0)
    return np.sin(2 * np.pi * np.cumsum(pitch) / RATE) * np.exp(-t * fall) * np.minimum(t / 0.002, 1.0)


def swings():
    save("blade_swing.wav", whistle(0.30, 0.10, 700, 5200, 201), 0.55, 0.05)
    sound = whistle(0.55, 0.20, 260, 3000, 202, 9.0) + whistle(0.55, 0.23, 900, 6000, 203, 12.0) * 0.4
    save("blade_heavy.wav", sound, 0.65, 0.08)


def hits():
    t = clock(0.38)
    sound = thump(0.38, 210, 70, 15.0) * 0.9
    sound += noise(0.38, 900, 6500, 0.0, 204) * np.exp(-t * 46.0) * 0.9
    sound += noise(0.38, 200, 1200, 0.0, 205) * np.exp(-t * 20.0) * 0.5
    for pitch, level in [(1870, 0.10), (2790, 0.07), (4210, 0.04)]:
        sound += np.sin(2 * np.pi * pitch * t) * np.exp(-t * 26.0) * level
    save("blade_hit.wav", sound, 0.75, 0.06)
    t = clock(1.0)
    sound = thump(1.0, 130, 42, 5.0) * 1.1 + noise(1.0, 60, 900, -0.2, 206) * np.exp(-t * 8.0) * 0.7
    sound += noise(1.0, 1200, 6000, 0.0, 207) * np.exp(-t * 24.0) * 0.3
    save("blade_slam.wav", room(sound, 0.9, 0.25, 2600, 208), 0.85, 0.3)


def draw():
    t = clock(0.6)
    slide = noise(0.6, 2200, 8000, 0.1, 209) * ease(0.0, 0.10, t) * (1.0 - ease(0.16, 0.26, t)) * 0.30
    ring = np.zeros(len(t))
    for pitch, level in [(2093, 0.5), (3322, 0.36), (4978, 0.2), (6644, 0.1)]:
        ring += np.sin(2 * np.pi * pitch * t) * level * np.exp(-np.maximum(t - 0.16, 0) * 9.0) * ease(0.12, 0.18, t)
    save("blade_draw.wav", slide + ring * 0.42, 0.5, 0.2)


def horn(pitch, seconds, seed):
    t = clock(seconds)
    source = np.random.default_rng(seed)
    sound = np.zeros(len(t))
    for player in range(4):
        p = pitch * 2 ** (source.uniform(-8, 8) / 1200)
        glide = 1.0 - 0.06 * np.exp(-t * 7.0)
        phase = 2 * np.pi * np.cumsum(p * glide) / RATE
        swell = ease(0, 0.18, t)
        for part in range(1, 9):
            sound += np.sin(phase * part + source.random() * 6.28) / part ** (1.9 - 0.7 * swell)
    return sound * ease(0, 0.12, t) * (1.0 - ease(seconds * 0.55, seconds, t)) / 5.0


def calls():
    """A wave comes, a wave is over, a gift from the crystal, and going down."""
    sound = np.zeros(int(3.0 * RATE))
    lay(sound, horn(73.4, 2.2, 211), 0.0, 1.0)
    lay(sound, horn(110.0, 1.8, 212), 0.42, 0.8)
    lay(sound, thump(1.2, 90, 40, 4.0), 0.0, 1.2)
    save("center_wave.wav", room(sound, 2.0, 0.42, 2800, 213), 0.8, 0.9)
    sound = np.zeros(int(2.6 * RATE))
    for i, pitch in enumerate([293.7, 440.0, 587.3, 880.0]):
        lay(sound, bell(pitch, 2.0, 0.8, 214 + i)[:int(1.9 * RATE)], i * 0.10, 0.4)
    lay(sound, horn(146.8, 1.8, 218), 0.0, 0.35)
    save("center_clear.wav", room(sound, 1.8, 0.4, 5200, 219), 0.7, 0.8)
    sound = np.zeros(int(1.2 * RATE))
    for i, pitch in enumerate([587.3, 880.0, 1174.7]):
        lay(sound, bell(pitch, 1.0, 1.0, 220 + i), i * 0.045, 0.4)
    save("center_boost.wav", room(sound, 1.0, 0.35, 6000, 223), 0.6, 0.4)
    t = clock(2.4)
    sound = np.sin(2 * np.pi * np.cumsum(140 * np.exp(-t * 0.9) + 34) / RATE) * np.exp(-t * 1.6)
    sound += noise(2.4, 60, 700, -0.4, 224) * np.exp(-t * 2.0) * 0.5
    save("center_down.wav", room(sound, 1.8, 0.4, 1800, 225), 0.8, 0.9)


BEAT = 60.0 / 100.0
BARS = 16
LONG = BARS * 4 * BEAT


def fit(pitch):
    return round(pitch * LONG) / LONG


def deep():
    """The Center when nobody fights: far away, wide, never quite at rest."""
    t = clock(LONG)
    sides = []
    for side in range(2):
        sound = np.zeros(len(t))
        for pitch, level in [(36.7, 0.8), (55.0, 0.5), (73.4, 0.7), (110.0, 0.35), (174.6, 0.16), (220.0, 0.12)]:
            source = np.random.default_rng(int(pitch * 10) + side)
            for cents in (-6, 5):
                p = fit(pitch * 2 ** (cents / 1200))
                swell = 0.6 + 0.4 * np.sin(2 * np.pi * t * source.integers(1, 5) / LONG + source.random() * 6.28)
                for part, share in [(1, 1.0), (2, 0.3), (3, 0.12)]:
                    sound += level * share * swell * np.sin(2 * np.pi * p * part * t + source.random() * 6.28) / 2
        # The crystal answers now and then.
        for i, (bar, pitch) in enumerate([(1, 587.3), (4, 880.0), (6, 698.5), (9, 587.3), (12, 1046.5), (14, 880.0)]):
            lay(sound, bell(pitch, 5.0, 0.7, 230 + i), bar * 4 * BEAT + 0.013 * side, 0.09 if (i + side) % 2 else 0.16)
        sound += noise(LONG, 90, 420, -0.5, 240 + side) * (0.6 + 0.4 * np.sin(2 * np.pi * t * 3 / LONG + side)) * 0.8
        sides.append(sound)
    save("center_deep.ogg", sides, 0.62, 0.0)


def drums():
    """And when they do. The same length, so both can run side by side."""
    t = clock(LONG)
    big = room(thump(0.9, 120, 46, 6.0) + noise(0.9, 50, 500, -0.2, 251) * np.exp(-clock(0.9) * 16) * 0.5, 0.8, 0.22, 1500, 252)
    mid = room(thump(0.5, 190, 88, 10.0) + noise(0.5, 200, 1500, 0.0, 253) * np.exp(-clock(0.5) * 30) * 0.35, 0.6, 0.18, 2400, 254)
    dry = noise(0.12, 2500, 9000, 0.0, 255) * np.exp(-clock(0.12) * 60)
    sides = []
    # In sixteenths of a bar, how loud.
    patterns = [
        ({0: 1.0, 6: 0.7, 10: 0.85}, {4: 0.5, 12: 0.55, 14: 0.35, 15: 0.45}),
        ({0: 1.0, 3: 0.5, 6: 0.7, 10: 0.85}, {4: 0.5, 8: 0.35, 12: 0.55, 13: 0.4, 14: 0.45, 15: 0.55}),
    ]
    for side in range(2):
        sound = np.zeros(len(t))
        for bar in range(BARS):
            low, high = patterns[1 if bar % 4 == 3 else 0]
            for step, level in low.items():
                lay(sound, big, (bar * 4 + step / 4) * BEAT, level)
            for step, level in high.items():
                lay(sound, mid, (bar * 4 + step / 4) * BEAT, level * (1.0 if (step + side) % 2 else 0.7))
            for step in range(16):
                lay(sound, dry, (bar * 4 + step / 4) * BEAT, (0.055 if step % 4 else 0.11) * (0.6 if (step + side) % 2 else 1.0))
        # A bass that moves every other bar, and horns above it in the second half.
        for bar in range(0, BARS, 2):
            pitch = [73.4, 73.4, 58.3, 65.4][bar // 2 % 4]
            for step in range(16):
                span = clock(BEAT * 0.46)
                note = sum(np.sin(2 * np.pi * pitch * part * span) / part ** 1.5 for part in range(1, 7)) * np.exp(-span * 7.0) * np.minimum(span / 0.004, 1.0)
                lay(sound, note, (bar * 4 + step / 2) * BEAT, 0.20 if step % 4 else 0.30)
            if bar >= 8:
                lay(sound, horn([146.8, 174.6, 116.5, 130.8][bar // 2 % 4], BEAT * 7.0, 260 + bar + side), bar * 4 * BEAT, 0.20)
        sides.append(filtered(sound, 28.0, 9000.0))
    save("center_drums.ogg", sides, 0.8, 0.0)


if __name__ == "__main__":
    wanted = sys.argv[1:]
    for make in [swings, hits, draw, calls, deep, drums]:
        if not wanted or make.__name__ in wanted:
            make()
