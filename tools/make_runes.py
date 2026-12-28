"""Draws the signs of The Beyond: sixteen of them on one sheet, white on black
with a soft edge, so a shader can choose how bold they are.

Usage: python3 tools/make_runes.py
"""
from math import cos, pi, sin
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

SIDE = 256          # of one sign
BIG = 4             # drawn larger, for smooth lines
OUT = Path(__file__).resolve().parent.parent / "assets/textures/runes.png"


class Sign:
    def __init__(self, wide=0.055):
        self.image = Image.new("L", (SIDE * BIG, SIDE * BIG), 0)
        self.pen = ImageDraw.Draw(self.image)
        self.wide = wide

    def at(self, x, y):
        half = SIDE * BIG / 2
        return half + x * half, half + y * half

    def line(self, *points, wide=None, close=False):
        size = (wide or self.wide) * SIDE * BIG
        path = [self.at(*p) for p in points] + ([self.at(*points[0])] if close else [])
        self.pen.line(path, fill=255, width=int(size), joint="curve")
        for x, y in path:
            r = size / 2
            self.pen.ellipse((x - r, y - r, x + r, y + r), fill=255)

    def circle(self, x, y, r, wide=None, start=0, end=360):
        steps = max(12, int(abs(end - start) / 5))
        turns = [pi * (start + (end - start) * i / steps) / 180 for i in range(steps + 1)]
        self.line(*[(x + cos(t) * r, y + sin(t) * r) for t in turns], wide=wide)

    def fill(self, *points):
        self.pen.polygon([self.at(*p) for p in points], fill=255)

    def dot(self, x, y, r):
        a, b = self.at(x - r, y - r), self.at(x + r, y + r)
        self.pen.ellipse((*a, *b), fill=255)


def compass():
    s = Sign(0.035)
    s.circle(0, 0, 0.62); s.circle(0, 0, 0.50, 0.018)
    for i in range(8):
        t = i * pi / 4
        far, near = (0.86, 0.13) if i % 2 == 0 else (0.46, 0.09)
        s.fill((cos(t) * far, sin(t) * far), (cos(t + 0.8) * near, sin(t + 0.8) * near), (cos(t - 0.8) * near, sin(t - 0.8) * near))
    return s


def sun():
    s = Sign(0.045)
    s.circle(0, 0, 0.30); s.line((0, -0.30), (0, 0.30), wide=0.03)
    for i in range(12):
        t = i * pi / 6
        s.line((cos(t) * 0.44, sin(t) * 0.44), (cos(t) * (0.86 if i % 3 == 0 else 0.66), sin(t) * (0.86 if i % 3 == 0 else 0.66)), wide=0.035)
    return s


def eye():
    s = Sign(0.05)
    s.line(*[(x / 10, -0.42 * (1 - (x / 8) ** 2)) for x in range(-8, 9)])
    s.line(*[(x / 10, 0.42 * (1 - (x / 8) ** 2)) for x in range(-8, 9)])
    s.circle(0, 0, 0.20); s.dot(0, 0, 0.07)
    s.line((0, -0.46), (0, -0.88)); s.line((0, 0.46), (0, 0.92)); s.line((-0.16, 0.74), (0, 0.92), (0.16, 0.74), wide=0.04)
    return s


def mark():
    s = Sign(0.075)
    s.line((0.0, -0.78), (0.62, 0.0), (0.30, 0.40)); s.line((0.0, 0.78), (-0.62, 0.0), (-0.30, -0.40))
    s.dot(0, 0, 0.13)
    return s


STROKES = [
    [[(0, -0.85), (0, 0.85)], [(-0.45, -0.4), (0, 0.0), (0.45, -0.4)], [(-0.45, 0.25), (0, 0.6), (0.45, 0.25)]],
    [[(-0.4, 0.85), (-0.4, -0.85), (0.4, -0.35), (-0.4, 0.15)], [(0.0, 0.2), (0.45, 0.85)]],
    [[(-0.5, -0.8), (0.5, 0.8)], [(0.5, -0.8), (-0.5, 0.8)], [(-0.5, -0.8), (0.5, -0.8)]],
    [[(0, -0.85), (0.5, -0.3), (0, 0.25), (-0.5, -0.3), (0, -0.85)], [(0, 0.25), (0, 0.85)], [(-0.35, 0.6), (0.35, 0.6)]],
    [[(-0.45, -0.85), (-0.45, 0.85)], [(0.45, -0.85), (0.45, 0.85)], [(-0.45, -0.3), (0.45, 0.3)]],
    [[(-0.5, -0.55), (0, -0.85), (0.5, -0.55)], [(0, -0.85), (0, 0.85)], [(-0.5, 0.55), (0, 0.85), (0.5, 0.55)]],
    [[(0, -0.85), (0, 0.85)], [(0, -0.85), (0.45, -0.45)], [(0, -0.35), (0.45, 0.05)], [(-0.4, 0.85), (0.4, 0.85)]],
    [[(-0.5, 0.0), (0, -0.6), (0.5, 0.0), (0, 0.6), (-0.5, 0.0)], [(0, -0.6), (0, -0.92)], [(0, 0.6), (0, 0.92)], [(-0.2, 0.0), (0.2, 0.0)]],
    [[(-0.5, -0.7), (0, 0.05), (0.5, -0.7)], [(0, 0.05), (0, 0.85)], [(-0.3, 0.45), (0.3, 0.45)]],
    [[(-0.45, 0.7), (0, -0.75), (0.45, 0.7), (-0.45, 0.7)], [(0, -0.1), (0, 0.38)]],
    [[(-0.45, -0.75), (0.45, -0.75), (0.45, 0.1), (0, 0.8), (-0.45, 0.1), (-0.45, -0.75)], [(0, -0.75), (0, 0.15)]],
    [[(0, -0.85), (0, 0.85)], [(-0.5, -0.5), (0.5, -0.05)], [(0.5, 0.15), (-0.5, 0.6)]],
]


def strokes(paths):
    s = Sign(0.075)
    for path in paths:
        s.line(*path)
    return s


def main():
    sheet = Image.new("L", (SIDE * 4, SIDE * 4), 0)
    signs = [compass(), sun(), eye(), mark()] + [strokes(p) for p in STROKES]
    for i, sign in enumerate(signs):
        small = sign.image.resize((SIDE, SIDE), Image.LANCZOS)
        soft = small.filter(ImageFilter.GaussianBlur(10))
        both = Image.new("L", small.size)
        both.putdata([max(a, int(b * 0.42)) for a, b in zip(small.getdata(), soft.getdata())])
        sheet.paste(both, (i % 4 * SIDE, i // 4 * SIDE))
    OUT.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(OUT, optimize=True)
    # The same signs as white ink, for drawings on a page.
    ink = sheet.resize((512, 512), Image.LANCZOS).point(lambda v: max(0, min(255, int((v - 60) * 1.6))))
    drawn = Image.new("LA", ink.size, 255)
    drawn.putalpha(ink)
    drawn.save(OUT.with_name("runes_ink.png"), optimize=True)


if __name__ == "__main__":
    main()
