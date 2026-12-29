"""Makes the two sounds of the clock in the bedroom. Needs only Python:
python tools/build_home_audio.py"""
import math
import pathlib
import random
import struct
import wave

RATE = 44100
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "audio"
random.seed(4)


def save(name, samples):
    loudest = max(map(abs, samples))
    with wave.open(str(OUT / name), "wb") as sound:
        sound.setnchannels(1)
        sound.setsampwidth(2)
        sound.setframerate(RATE)
        sound.writeframes(b"".join(struct.pack("<h", int(x / loudest * 26000)) for x in samples))


def tick(t):
    click = math.exp(-t * 160) * random.uniform(-1, 1) * 0.9
    body = math.sin(t * math.tau * 2350) * 0.5 + math.sin(t * math.tau * 3710) * 0.25
    return click + math.exp(-t * 75) * body + math.exp(-t * 60) * math.sin(t * math.tau * 410) * 0.3


def last_tick(t):
    """The clock runs down: one heavy tick that hangs in the air."""
    fade = min(1.0, (1.9 - t) * 11)
    ring = math.sin(t * math.tau * (196 - 26 * t)) * 0.5 + math.sin(t * math.tau * (293 - 44 * t)) * 0.3
    ring += math.sin(t * math.tau * 1175) * 0.1 * math.exp(-t * 3)
    return math.exp(-t * 90) * random.uniform(-1, 1) + math.exp(-t * 2.3) * ring * fade


save("clock_tick.wav", [tick(i / RATE) for i in range(int(RATE * 0.11))])
save("clock_stop.wav", [last_tick(i / RATE) for i in range(int(RATE * 1.9))])
