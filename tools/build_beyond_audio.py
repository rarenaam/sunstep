"""Makes every sound of The Beyond and of magic from nothing but numbers.

Run from the project folder: python3 tools/build_beyond_audio.py
Needs numpy, and ffmpeg for the long layers. The layers loop without a seam,
because everything in them fits a whole number of times.
"""
import os
import subprocess
import sys
import wave

import numpy as np

RATE = 32000
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio")
rng = np.random.default_rng(1910)


def clock(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def noise(seconds, low, high, slope=0.0, seed=None):
    """Noise between two pitches that repeats without a seam."""
    source = np.random.default_rng(seed) if seed is not None else rng
    count = int(seconds * RATE)
    pitch = np.fft.rfftfreq(count, 1.0 / RATE)
    shape = 1.0 / (1.0 + (low / np.maximum(pitch, 1e-3)) ** 4) / (1.0 + (pitch / high) ** 4)
    shape *= np.maximum(pitch, 20.0) ** slope
    spectrum = shape * np.exp(2j * np.pi * source.random(len(pitch)))
    sound = np.fft.irfft(spectrum, count)
    return sound / np.abs(sound).max()


def filtered(sound, low, high):
    count = len(sound)
    pitch = np.fft.rfftfreq(count, 1.0 / RATE)
    shape = 1.0 / (1.0 + (low / np.maximum(pitch, 1e-3)) ** 4) / (1.0 + (pitch / high) ** 4)
    return np.fft.irfft(np.fft.rfft(sound) * shape, count)


def room(sound, seconds=2.4, amount=0.35, dark=3200.0, seed=5, wrap=False):
    """Echo of a large hall. With wrap the tail runs on into the start."""
    tail = clock(seconds)
    source = np.random.default_rng(seed)
    answer = filtered(source.standard_normal(len(tail)) * np.exp(-tail * 6.0 / seconds), 120.0, dark)
    answer /= np.sqrt((answer ** 2).sum())
    size = len(sound) if wrap else len(sound) + len(tail)
    if wrap:
        padded = np.zeros(size)
        padded[:len(tail)] = answer[:size]
        wet = np.fft.irfft(np.fft.rfft(sound) * np.fft.rfft(padded), size)
        return sound * (1.0 - amount * 0.5) + wet * amount
    wet = np.fft.irfft(np.fft.rfft(sound, size) * np.fft.rfft(answer, size), size)
    dry = np.zeros(size)
    dry[:len(sound)] = sound
    return dry * (1.0 - amount * 0.5) + wet * amount


def bell(pitch, seconds, bright=1.0, seed=1):
    t = clock(seconds)
    source = np.random.default_rng(seed)
    sound = np.zeros(len(t))
    for ratio, level, fade in [(1.0, 1.0, 1.1), (2.0, 0.45, 1.8), (2.76, 0.34, 2.6), (4.07, 0.20, 3.6), (5.4, 0.16, 4.6), (8.9, 0.07, 7.0)]:
        sound += level * (bright if ratio > 1.5 else 1.0) * np.exp(-t * fade * 3.2 / seconds) * np.sin(2 * np.pi * pitch * ratio * t + source.random() * 6.28)
    return sound * np.minimum(t / 0.004, 1.0)


def ease(a, b, x):
    x = np.clip((x - a) / (b - a), 0.0, 1.0)
    return x * x * (3 - 2 * x)


def lay(target, sound, at, level=1.0):
    """Adds a sound, and lets it run on at the start when it passes the end."""
    first = int(at * RATE)
    index = (first + np.arange(len(sound))) % len(target)
    np.add.at(target, index, sound * level)


def save(name, sound, peak=0.8, fade=0.02):
    sound = np.atleast_2d(np.asarray(sound))
    sound = sound - sound.mean(axis=1, keepdims=True)
    sound = sound / np.abs(sound).max() * peak
    looped = fade <= 0.0
    if not looped:
        count = int(fade * RATE)
        sound[:, -count:] *= np.linspace(1.0, 0.0, count)
        sound[:, :64] *= np.linspace(0.0, 1.0, 64)
    long = name.endswith(".ogg")
    path = os.path.join(OUT, name if not long else name + ".wav")
    with wave.open(path, "wb") as file:
        file.setnchannels(sound.shape[0])
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((sound.T * 32767).astype("<i2").tobytes())
    if long:
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", path, "-c:a", "libvorbis", "-q:a", "3", "-map_metadata", "-1", os.path.join(OUT, name)], check=True)
        os.remove(path)
    print("%-24s %5.1f s" % (name, sound.shape[1] / RATE))


# --- Layers of the island ---

LOOP = 32.0


def whole(pitch, seconds=LOOP):
    """The nearest pitch that fits a whole number of times in the loop."""
    return round(pitch * seconds) / seconds


def drone():
    t = clock(LOOP)
    sides = []
    for side in range(2):
        sound = np.zeros(len(t))
        for pitch, level in [(36.7, 0.9), (55.0, 0.55), (73.4, 0.8), (110.0, 0.34), (146.8, 0.16)]:
            for cents in (-5, 0, 6):
                p = whole(pitch * 2 ** (cents / 1200))
                swell = 0.72 + 0.28 * np.sin(2 * np.pi * t * round(1 + rng.random() * 3) / LOOP + rng.random() * 6.28)
                phase = rng.random() * 6.28
                for part, share in [(1, 1.0), (2, 0.32), (3, 0.16), (5, 0.05)]:
                    sound += level * share * swell * np.sin(2 * np.pi * p * part * t + phase * part) / 3
        gusts = 0.5 + 0.5 * np.sin(2 * np.pi * t * 3 / LOOP + side * 1.1) * np.sin(2 * np.pi * t * 5 / LOOP + 0.6)
        sound += noise(LOOP, 140, 620, -0.6, 20 + side) * (0.25 + 0.75 * gusts) * 1.1
        sound += noise(LOOP, 30, 85, 0.0, 30 + side) * 0.5
        sides.append(sound)
    save("beyond_drone.ogg", sides, 0.72, 0.0)


def voice(pitch, seconds, vowel, seed):
    """A few singers on one note, far away."""
    t = clock(seconds)
    source = np.random.default_rng(seed)
    sound = np.zeros(len(t))
    for singer in range(5):
        p = pitch * 2 ** (source.uniform(-9, 9) / 1200)
        shake = 0.0045 * np.sin(2 * np.pi * source.uniform(4.3, 5.6) * t + source.random() * 6.28) * ease(0.5, 2.0, t)
        phase = 2 * np.pi * np.cumsum(p * (1 + shake)) / RATE
        for part in range(1, 15):
            high = p * part
            if high > 5200:
                break
            level = sum(gain * np.exp(-((high - center) / wide) ** 2) for center, wide, gain in vowel) + 0.02
            sound += level / part ** 0.35 * np.sin(phase * part + source.random() * 6.28)
    return sound


AH = [(620, 170, 1.0), (1050, 200, 0.5), (2500, 320, 0.13)]
OO = [(340, 120, 1.0), (760, 170, 0.32), (2250, 260, 0.05)]


def choir():
    chords = [[146.8, 220.0, 293.7, 349.2], [116.5, 233.1, 293.7, 440.0], [98.0, 196.0, 293.7, 466.2], [110.0, 220.0, 329.6, 440.0]]
    sides = [np.zeros(int(LOOP * RATE)) for _ in range(2)]
    for number, chord in enumerate(chords):
        t = clock(12.0)
        shape = ease(0.0, 4.0, t) * (1.0 - ease(7.5, 12.0, t))
        for i, pitch in enumerate(chord):
            for side in range(2):
                lay(sides[side], voice(pitch, 12.0, OO if i < 2 else AH, number * 10 + i * 2 + side) * shape, number * 8.0, [0.9, 0.8, 0.6, 0.34][i])
    save("beyond_choir.ogg", [room(side, 3.8, 0.7, 2600.0, 40 + i, True) for i, side in enumerate(sides)], 0.62, 0.0)


def rain():
    seconds = 16.0
    t = clock(seconds)
    sides = []
    for side in range(2):
        sound = noise(seconds, 900, 7200, -0.35, 50 + side) * 0.55
        # Water that falls over the edge of the island.
        sound += noise(seconds, 90, 900, -0.75, 60 + side) * (0.7 + 0.12 * np.sin(2 * np.pi * t * 2 / seconds + side))
        source = np.random.default_rng(70 + side)
        for i in range(900):
            pitch = source.uniform(1300, 5200)
            d = clock(0.035)
            lay(sound, np.exp(-d * 150) * np.sin(2 * np.pi * (pitch + 9000 * d) * d), source.random() * seconds, source.uniform(0.02, 0.16) ** 1.2)
        sides.append(sound)
    save("beyond_rain.ogg", sides, 0.6, 0.0)


def whispers(seconds):
    """Breath that almost has words in it."""
    sound = np.zeros(int(seconds * RATE))
    source = np.random.default_rng(88)
    for line in range(9):
        at = source.random() * seconds
        for word in range(source.integers(4, 8)):
            long = source.uniform(0.10, 0.26)
            t = clock(long)
            center = source.choice([850, 1500, 2300, 3200, 4600])
            breath = noise(long, center * 0.75, center * 1.3, 0.0, int(source.integers(1 << 30)))
            lay(sound, breath * np.sin(np.pi * t / long) ** 1.5, at, source.uniform(0.3, 0.8))
            at += long * source.uniform(0.75, 1.5)
    return sound


def altar():
    t = clock(LOOP)
    sound = np.zeros(len(t))
    scale = [293.7, 349.2, 440.0, 523.3, 587.3, 698.5, 880.0]
    source = np.random.default_rng(91)
    for i in range(15):
        pitch = scale[source.integers(len(scale))] * source.choice([1, 2, 2, 4])
        lay(sound, bell(pitch, 5.0, 0.9, i), i * LOOP / 15 + source.uniform(0, 1.3), source.uniform(0.10, 0.30))
    # The crystals answer each other.
    for pitch, turns in [(587.3, 3), (880.0, 5), (1174.7, 4), (1760.0, 7)]:
        p = whole(pitch)
        sound += 0.07 * (0.5 + 0.5 * np.sin(2 * np.pi * t * turns / LOOP + pitch)) ** 2 * (np.sin(2 * np.pi * p * t) + np.sin(2 * np.pi * whole(pitch * 1.004) * t))
    sound += whispers(LOOP) * 0.30
    save("beyond_altar.ogg", room(sound, 3.2, 0.55, 5200.0, 47, True), 0.62, 0.0)


# --- Single sounds ---

def thunder(name, seed, seconds):
    t = clock(seconds)
    source = np.random.default_rng(seed)
    sound = np.zeros(len(t))
    for i in range(7):
        at = 0.15 + source.random() * seconds * 0.45
        shape = ease(0, 0.25, t - at) * np.exp(-np.maximum(t - at, 0) * source.uniform(1.2, 2.4))
        sound += noise(seconds, 28, source.uniform(90, 230), -0.4, seed * 10 + i) * shape * source.uniform(0.4, 1.0)
    save(name, room(sound, 2.5, 0.5, 700.0, seed), 0.78, 0.8)


def swept(seconds, pitches, level=None):
    """A tone that slides along a list of (time, pitch)."""
    t = clock(seconds)
    pitch = np.interp(t, [p[0] for p in pitches], [p[1] for p in pitches])
    return np.sin(2 * np.pi * np.cumsum(pitch) / RATE) * (1.0 if level is None else level)


def violet():
    t = clock(4.0)
    hum = np.zeros(len(t))
    for pitch, level in [(98.0, 0.8), (147.0, 0.5), (196.0, 0.35), (311.0, 0.14), (466.0, 0.08)]:
        hum += level * np.sin(2 * np.pi * whole(pitch, 4.0) * t) * (0.7 + 0.3 * np.sin(2 * np.pi * t * rng.integers(1, 5) / 4.0 + pitch))
    swirl = 0.5 + 0.5 * np.sin(2 * np.pi * t * 3 / 4.0)
    hum += noise(4.0, 500, 2600, -0.3, 101) * (0.2 + 0.6 * swirl) * 0.7
    save("violet_hum.wav", hum, 0.55, 0.0)

    t = clock(3.0)
    tear = noise(3.0, 300, 6000, -0.2, 102) * (ease(0, 1.05, t) ** 3 * (t < 1.1) + np.exp(-np.maximum(t - 1.1, 0) * 3.2) * (t >= 1.1))
    low = swept(3.0, [(0, 42), (1.1, 190), (1.25, 62), (3.0, 48)], ease(0, 1.1, t) * np.exp(-np.maximum(t - 1.1, 0) * 1.3))
    sound = tear * 0.7 + low * 0.9
    for i, pitch in enumerate([293.7, 415.3, 587.3, 830.6]):
        lay(sound, bell(pitch, 1.8, 1.0, i)[: len(sound) - int((1.1 + i * 0.05) * RATE)], 1.1 + i * 0.05, 0.4)
    save("violet_open.wav", room(sound, 2.0, 0.45, 4200, 103), 0.85, 0.5)

    t = clock(2.2)
    rush = noise(2.2, 200, 3800, -0.35, 104) * np.sin(np.pi * np.clip(t / 2.2, 0, 1)) ** 2
    wave_in = swept(2.2, [(0, 330), (1.1, 82), (2.2, 150)], np.sin(np.pi * t / 2.2) ** 1.5)
    back = bell(622.3, 1.6, 0.8, 9)[::-1]
    sound = rush + wave_in * 0.6
    lay(sound, back, 0.0, 0.35)
    save("violet_cross.wav", room(sound, 1.8, 0.45, 3600, 105), 0.8, 0.5)


def awakening():
    seconds = 6.5
    t = clock(seconds)
    grow = ease(0, seconds, t) ** 2
    sound = noise(seconds, 300, 5000, -0.2, 111) * grow * (0.6 + 0.4 * np.sin(2 * np.pi * np.cumsum(1 + 9 * (t / seconds) ** 2) / RATE)) * 0.6
    for pitch in [73.4, 110.0, 146.8, 220.0, 293.7]:
        sound += swept(seconds, [(0, pitch * 0.995), (seconds, pitch * 2.0)], grow) * 0.24
    for i in range(16):
        pitch = [587.3, 698.5, 880.0, 1174.7][i % 4] * (1 + i // 8)
        lay(sound, bell(pitch, 0.9, 1.0, i)[: int(0.9 * RATE)], min(i * 0.36, seconds - 0.95), 0.05 + 0.012 * i)
    save("awakening_rise.wav", sound, 0.72, 0.03)

    seconds = 4.5
    t = clock(seconds)
    sound = swept(seconds, [(0, 150), (0.18, 58), (seconds, 34)], np.exp(-t * 1.5)) * 1.1
    sound += noise(seconds, 120, 5200, -0.45, 112) * np.exp(-t * 2.6) * 0.8
    for i, pitch in enumerate([293.7, 440.0, 587.3, 880.0, 1174.7]):
        lay(sound, bell(pitch, 4.0, 1.0, 20 + i)[: len(sound) - int(i * 0.07 * RATE)], i * 0.07, 0.42)
    for pitch in [146.8, 220.0, 293.7, 440.0]:
        sound += voice(pitch, seconds, AH, int(pitch)) * ease(0, 0.5, t) * np.exp(-t * 0.9) * 0.10
    save("awakening_burst.wav", room(sound, 3.0, 0.45, 5200, 113), 0.88, 1.2)


def fire():
    t = clock(0.55)
    whoosh = noise(0.55, 260, 3400, -0.3, 121) * ease(0, 0.09, t) * np.exp(-np.maximum(t - 0.09, 0) * 8.5)
    tone = swept(0.55, [(0, 190), (0.10, 560), (0.55, 240)], ease(0, 0.05, t) * np.exp(-t * 9.0))
    sound = whoosh + tone * 0.45
    lay(sound, bell(1174.7, 0.5, 1.0, 3)[: len(sound)], 0.0, 0.16)
    save("fire_cast.wav", sound, 0.75, 0.08)

    t = clock(1.0)
    crackle = np.zeros(len(t))
    source = np.random.default_rng(122)
    for i in range(70):
        d = clock(0.02)
        lay(crackle, source.standard_normal(len(d)) * np.exp(-d * 380), source.random(), source.uniform(0.1, 0.5))
    save("fire_fly.wav", noise(1.0, 90, 900, -0.5, 123) * (0.8 + 0.2 * np.sin(2 * np.pi * 9 * t)) + crackle * 0.35, 0.6, 0.0)

    t = clock(1.3)
    boom = swept(1.3, [(0, 175), (0.12, 62), (1.3, 38)], np.exp(-t * 6.0))
    blast = noise(1.3, 90, 4600, -0.5, 124) * np.exp(-t * 8.0) * ease(0, 0.006, t)
    tail = noise(1.3, 400, 5200, -0.3, 125) * np.exp(-t * 3.4) * 0.22
    embers = np.zeros(len(t))
    for i in range(60):
        d = clock(0.012)
        lay(embers, source.standard_normal(len(d)) * np.exp(-d * 500), 0.08 + source.random() * 0.9, source.uniform(0.05, 0.3))
    save("fire_hit.wav", boom + blast * 1.1 + tail + embers * 0.4, 0.88, 0.2)

    # The wide blast: deeper, longer, and with a front that rolls away.
    t = clock(1.9)
    boom = swept(1.9, [(0, 140), (0.16, 46), (1.9, 30)], np.exp(-t * 3.6)) * 1.25
    blast = noise(1.9, 60, 3600, -0.55, 127) * np.exp(-t * 5.2) * ease(0, 0.006, t)
    roll = noise(1.9, 160, 1900, -0.4, 128) * ease(0.03, 0.25, t) * np.exp(-t * 2.6) * 0.45
    embers = np.zeros(len(t))
    for i in range(110):
        d = clock(0.013)
        lay(embers, source.standard_normal(len(d)) * np.exp(-d * 460), 0.1 + source.random() ** 1.5 * 1.5, source.uniform(0.05, 0.3))
    save("fire_blast.wav", boom + blast * 1.15 + roll + embers * 0.35, 0.92, 0.3)

    t = clock(0.28)
    save("fire_dry.wav", swept(0.28, [(0, 240), (0.28, 120)], np.exp(-t * 14)) + noise(0.28, 500, 2200, 0, 126) * np.exp(-t * 22) * 0.6, 0.45, 0.05)


def mastery():
    sound = np.zeros(int(2.4 * RATE))
    for i, pitch in enumerate([440.0, 587.3, 698.5, 880.0, 1174.7]):
        note = bell(pitch, 1.8, 0.8, 40 + i)
        lay(sound, note[: len(sound) - int(i * 0.10 * RATE)], i * 0.10, 0.5)
    t = clock(2.4)
    for pitch in [146.8, 220.0, 293.7]:
        sound += voice(pitch, 2.4, OO, int(pitch) + 3) * ease(0, 0.35, t) * np.exp(-t * 1.6) * 0.07
    save("magic_level.wav", room(sound, 1.8, 0.4, 5600, 131), 0.72, 0.6)

    sound = np.zeros(int(3.4 * RATE))
    for i, chord in enumerate([[293.7, 440.0, 587.3], [349.2, 523.3, 698.5], [440.0, 659.3, 880.0, 1318.5]]):
        for pitch in chord:
            note = bell(pitch, 2.4, 0.9, int(pitch))
            lay(sound, note[: len(sound) - int(i * 0.32 * RATE)], i * 0.32, 0.36)
    t = clock(3.4)
    sound += swept(3.4, [(0, 55), (3.4, 73.4)], ease(0, 0.6, t) * np.exp(-t * 0.9)) * 0.6
    for pitch in [220.0, 293.7, 440.0]:
        sound += voice(pitch, 3.4, AH, int(pitch) + 5) * ease(0, 0.6, t) * np.exp(-t * 1.0) * 0.08
    save("magic_unlock.wav", room(sound, 2.4, 0.45, 5200, 132), 0.8, 0.9)


def form():
    """The Astral Form: letting go of the body, being light, and coming back."""
    t = clock(1.6)
    sound = noise(1.6, 350, 6500, -0.2, 141) * (ease(0, 0.30, t) * (t < 0.30) + np.exp(-np.maximum(t - 0.30, 0) * 4.2) * (t >= 0.30)) * 0.55
    sound += swept(1.6, [(0, 70), (0.30, 300), (0.42, 92), (1.6, 73.4)], ease(0, 0.28, t) * np.exp(-np.maximum(t - 0.3, 0) * 2.4)) * 0.8
    for i, pitch in enumerate([440.0, 587.3, 880.0, 1174.7, 1760.0]):
        lay(sound, bell(pitch, 1.3, 1.0, 60 + i)[: len(sound) - int((0.10 + i * 0.05) * RATE)], 0.10 + i * 0.05, 0.30)
    for pitch in [293.7, 440.0, 587.3]:
        sound += voice(pitch, 1.6, AH, int(pitch) + 9) * ease(0.1, 0.4, t) * np.exp(-t * 2.0) * 0.10
    save("astral_rise.wav", room(sound, 1.6, 0.42, 6200, 142), 0.8, 0.5)

    t = clock(3.0)
    hum = np.zeros(len(t))
    for pitch, level in [(146.8, 0.7), (220.0, 0.5), (293.7, 0.35), (440.0, 0.22), (880.0, 0.07)]:
        hum += level * np.sin(2 * np.pi * whole(pitch, 3.0) * t) * (0.7 + 0.3 * np.sin(2 * np.pi * t * rng.integers(1, 5) / 3.0 + pitch))
    hum += noise(3.0, 700, 5200, -0.2, 143) * (0.45 + 0.25 * np.sin(2 * np.pi * t * 2 / 3.0))
    save("astral_hum.wav", hum, 0.5, 0.0)

    t = clock(1.0)
    sound = noise(1.0, 200, 3600, -0.35, 144) * ease(0, 0.12, t) * np.exp(-np.maximum(t - 0.12, 0) * 6.0) * 0.6
    sound += swept(1.0, [(0, 420), (0.35, 110), (1.0, 62)], np.exp(-t * 3.6)) * 0.7
    for i, pitch in enumerate([880.0, 587.3, 440.0]):
        lay(sound, bell(pitch, 0.8, 0.7, 70 + i)[: len(sound) - int(i * 0.07 * RATE)], i * 0.07, 0.22)
    save("astral_fall.wav", room(sound, 1.2, 0.38, 4200, 145), 0.72, 0.4)


if __name__ == "__main__":
    wanted = sys.argv[1:]
    for make in [drone, choir, rain, altar, violet, awakening, fire, mastery, form]:
        if not wanted or make.__name__ in wanted:
            make()
    if not wanted or "thunder" in wanted:
        thunder("thunder_far_1.wav", 7, 5.0)
        thunder("thunder_far_2.wav", 8, 6.0)
