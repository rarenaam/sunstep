"""Paints the icons of the magical abilities.

Usage: python3 tools/make_icons.py
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SIDE = 1024
OUT = Path(__file__).resolve().parent.parent / "assets/textures/icons"
rng = np.random.default_rng(4)
Y, X = np.mgrid[0:SIDE, 0:SIDE] / (SIDE / 2) - 1.0
AWAY = np.hypot(X, Y)


def smooth(a, b, x):
    x = np.clip((x - a) / (b - a), 0, 1)
    return x * x * (3 - 2 * x)


def grain(cells, seed):
    small = np.random.default_rng(seed).random((cells + 3, cells + 3))
    image = Image.fromarray((small * 255).astype("uint8")).resize((SIDE + SIDE // cells * 3,) * 2, Image.BICUBIC)
    return np.asarray(image)[:SIDE, :SIDE] / 255.0


def cloudy(seed, first=3):
    return sum(grain(first * 2 ** i, seed + i) / 2 ** i for i in range(4)) / 1.875


def lay(under, tint, amount):
    amount = np.clip(amount, 0, 1)[..., None]
    return under * (1 - amount) + np.array(tint) * amount


def shine(under, tint, amount):
    return under + np.array(tint) * np.clip(amount, 0, None)[..., None]


def finish(name, rgb):
    # A dark plate with a soft rim, so it sits well on every panel.
    rim = np.exp(-((AWAY - 0.93) * 34) ** 2)
    rgb = shine(rgb, (0.42, 0.30, 0.75), rim * 0.55)
    alpha = 1 - smooth(0.955, 0.975, AWAY)
    picture = np.dstack([np.clip(1 - np.exp(-rgb * 1.5), 0, 1), alpha])
    Image.fromarray((picture * 255).astype("uint8"), "RGBA").resize((256, 256), Image.LANCZOS).save(OUT / name)


def plate(low, high):
    rgb = np.zeros((SIDE, SIDE, 3))
    rgb += np.array(low)
    return lay(rgb, high, 1 - smooth(0.0, 1.0, AWAY))


def fireball():
    rgb = plate((0.020, 0.018, 0.060), (0.10, 0.055, 0.20))
    # The ball flies to the lower left. Its flames trail to the upper right.
    ux, uy = 0.707, -0.707
    cx, cy = -0.24, 0.24
    along = (X - cx) * ux + (Y - cy) * uy
    across = (X - cx) * uy - (Y - cy) * ux
    curl = (cloudy(11, 4) - 0.5) * (0.10 + 0.55 * smooth(-0.1, 0.9, along))
    lick = np.abs(across + curl)
    wide = np.where(along < 0, np.sqrt(np.clip(0.36 ** 2 - along ** 2, 0, None)), 0.36 * (1 - smooth(-0.1, 1.05, along)) ** 0.8)
    streak = cloudy(31, 9)
    body = smooth(0.0, 0.16, wide - lick + (streak - 0.5) * 0.16 * smooth(0, 0.5, along))
    heat = np.clip((wide - lick) / 0.36, 0, 1) * (1 - 0.55 * smooth(0.1, 1.0, along))
    rgb = shine(rgb, (0.55, 0.13, 0.05), np.exp(-np.clip(np.where(along < 0, np.hypot(X - cx, Y - cy) - 0.36, lick - wide), 0, None) * 6) * 0.7 * smooth(1.2, 0.3, along))
    rgb = lay(rgb, (1.30, 0.26, 0.04), body)
    rgb = lay(rgb, (2.1, 0.85, 0.14), smooth(0.20, 0.55, heat) * body)
    ball = np.hypot(X - cx, Y - cy)
    swirl = np.sin(np.arctan2(Y - cy, X - cx) * 3 + ball * 22 + cloudy(51, 3) * 4) * 0.5 + 0.5
    rgb = lay(rgb, (2.6, 1.7, 0.55), smooth(0.30, 0.16, ball) * (0.45 + 0.55 * swirl))
    # The heart belongs to the mark: electric blue.
    rgb = lay(rgb, (0.45, 1.6, 3.2), smooth(0.17, 0.10, ball))
    rgb = lay(rgb, (2.4, 3.2, 3.6), smooth(0.10, 0.03, ball))
    for i in range(34):
        s, side = rng.uniform(0.2, 1.05), rng.normal() * 0.22
        ex, ey = cx + ux * s + uy * side, cy + uy * s - ux * side
        rgb = shine(rgb, (2.0, 0.75, 0.16), np.exp(-(np.hypot(X - ex, Y - ey) / rng.uniform(0.008, 0.02)) ** 2) * 1.2)
    finish("fireball.png", rgb)


def figure():
    """Somebody who sits with crossed legs, as a soft mask."""
    image = Image.new("L", (SIDE, SIDE), 0)
    pen = ImageDraw.Draw(image)
    p = lambda x, y: ((x + 1) * SIDE / 2, (y + 1) * SIDE / 2)
    pen.ellipse((*p(-0.105, -0.42), *p(0.105, -0.17)), fill=255)
    pen.polygon([p(-0.045, -0.2), p(0.045, -0.2), p(0.07, -0.12), p(0.22, -0.07), p(0.26, 0.02), p(0.17, 0.33), p(-0.17, 0.33), p(-0.26, 0.02), p(-0.22, -0.07), p(-0.07, -0.12)], fill=255)
    for side in (-1, 1):
        pen.line([p(0.22 * side, -0.01), p(0.33 * side, 0.20), p(0.40 * side, 0.39)], fill=255, width=int(0.085 * SIDE / 2), joint="curve")
        pen.polygon([p(0.10 * side, 0.27), p(0.47 * side, 0.37), p(0.50 * side, 0.46), p(0.34 * side, 0.50), p(-0.14 * side, 0.48), p(-0.10 * side, 0.36)], fill=255)
    return np.asarray(image.filter(ImageFilter.GaussianBlur(5))) / 255.0


def astral_form():
    rgb = plate((0.016, 0.014, 0.062), (0.11, 0.06, 0.30))
    stars = np.random.default_rng(9)
    for i in range(60):
        x, y = stars.uniform(-0.9, 0.9, 2)
        rgb = shine(rgb, (0.8, 0.85, 1.6), np.exp(-(np.hypot(X - x, Y - y) / stars.uniform(0.003, 0.010)) ** 2) * stars.uniform(0.3, 1.0))
    body = figure()
    glow = np.asarray(Image.fromarray((body * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(56))) / 255.0
    # The spirit rises out of the body, larger and lighter every time.
    for size, rise, tint, level in [(1.62, -0.10, (0.36, 0.22, 1.0), 0.32), (1.30, -0.05, (0.40, 0.42, 1.6), 0.45)]:
        ghost = Image.fromarray((body * 255).astype("uint8")).resize((int(SIDE * size),) * 2, Image.BICUBIC)
        cut = (ghost.width - SIDE) // 2
        up = int(-rise * SIDE / 2) + int(0.10 * (size - 1) * SIDE)
        part = np.asarray(ghost.crop((cut, cut + up - int(0.18 * SIDE * (size - 1)), cut + SIDE, cut + up - int(0.18 * SIDE * (size - 1)) + SIDE))) / 255.0
        soft = np.asarray(Image.fromarray((part * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(9))) / 255.0
        rim = np.clip(soft * (1 - soft) * 4, 0, 1)
        rgb = shine(rgb, tint, (rim * level * 1.6 + soft * level * 0.25) * smooth(0.90, 0.72, AWAY))
    rgb = shine(rgb, (0.35, 0.30, 1.3), glow * 0.8)
    rgb = lay(rgb, (0.55, 1.5, 3.0), body * (0.55 + 0.45 * smooth(0.5, -0.4, Y)))
    rgb = lay(rgb, (2.6, 3.0, 3.6), np.exp(-(np.hypot(X, Y - 0.06) / 0.05) ** 2))
    for radius, wide in [(0.70, 0.010), (0.77, 0.005)]:
        turn = np.arctan2(Y - 0.02, X)
        gaps = 0.35 + 0.65 * (np.sin(turn * 8) > -0.75)
        rgb = shine(rgb, (0.75, 0.45, 2.0), np.exp(-((np.hypot(X, Y - 0.02) - radius) / wide) ** 2) * gaps)
    finish("astral_form.png", rgb)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    fireball()
    astral_form()
