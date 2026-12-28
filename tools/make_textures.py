"""Makes every surface texture of Sunskip from scratch. No photos, no assets of others.

    python3 tools/make_textures.py [name ...]        needs numpy and Pillow

Each surface starts as a height map. Its normals, the worn light edges and the dark
gaps all follow from that height, so color and relief always agree. Everything tiles.

land_color / land_relief    1024 px layers for the ground, colors as they appear
craft_color / craft_relief  512 px layers for built things, neutral: the shader
                            multiplies them with the tint of each block
leaves                      four clusters of leaves with alpha
sky_forms                   tiling cloud shapes: masses, billows, wisps
water_relief                two waves in one: normal in RG, height in B, foam in A

*_color: RGB color, A height.   *_relief: RG normal, B roughness.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "assets" / "textures"
LAND = ["flagstone", "soil", "turf", "rock", "sand", "leafbed"]
CRAFT = ["wood", "stone", "plaster", "tile", "cloth", "metal", "moss", "bark", "paint", "canopy"]


# --- Tiling building blocks ---

def rng(seed):
    return np.random.default_rng(seed)


def mix(a, b, t):
    if np.ndim(t) == 2 and (np.ndim(a) in (1, 3) or np.ndim(b) in (1, 3)):
        t = t[..., None]
    return a + (np.asarray(b) - a) * t


def step(low, high, x):
    t = np.clip((x - low) / (high - low), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def unit(x):
    """Stretches a map to 0..1, ignoring a few outliers."""
    low, high = np.percentile(x, [0.5, 99.5])
    return np.clip((x - low) / max(high - low, 1e-9), 0.0, 1.0)


def _waves(n):
    f = np.fft.fftfreq(n) * n
    return np.meshgrid(f[: n // 2 + 1], f)


def noise(n, seed, low, high, fall=1.0, stretch=(1.0, 1.0)):
    """Smooth random shapes with between `low` and `high` waves per tile."""
    fx, fy = _waves(n)
    r = np.hypot(fx * stretch[0], fy * stretch[1])
    band = np.where((r >= low) & (r <= high), 1.0 / np.maximum(r, 1.0) ** fall, 0.0)
    spectrum = np.fft.rfft2(rng(seed).standard_normal((n, n))) * band
    field = np.fft.irfft2(spectrum, (n, n))
    return field / (field.std() + 1e-9)


def blur(x, sigma, sigma_y=None):
    n = x.shape[0]
    fx, fy = _waves(n)
    sigma_y = sigma if sigma_y is None else sigma_y
    kernel = np.exp(-2.0 * (np.pi / n) ** 2 * ((fx * sigma) ** 2 + (fy * sigma_y) ** 2))
    return np.fft.irfft2(np.fft.rfft2(x) * kernel, (n, n))


def grid(n):
    axis = (np.arange(n) + 0.5) / n
    return np.meshgrid(axis, axis)


def sample(x, u, v):
    """Bilinear lookup that wraps around the tile."""
    n = x.shape[0]
    u, v = u * n - 0.5, v * n - 0.5
    i, j = np.floor(u).astype(int), np.floor(v).astype(int)
    a, b = u - i, v - j
    i, j = i % n, j % n
    k, l = (i + 1) % n, (j + 1) % n
    if x.ndim == 3:
        a, b = a[..., None], b[..., None]
    return (x[j, i] * (1 - a) + x[j, k] * a) * (1 - b) + (x[l, i] * (1 - a) + x[l, k] * a) * b


def bent(x, seed, amount, waves=6):
    u, v = grid(x.shape[0])
    n = x.shape[0]
    return sample(x, u + noise(n, seed, 1, waves) * amount, v + noise(n, seed + 1, 1, waves) * amount)


def cells(n, seed, columns, rows=None, jitter=0.85, warp=0.0, waves=8, soft=0.0):
    """Stones, plates and facets: gap to the nearest border, cell number and the
    offset from the middle of the cell, all in units of one cell."""
    rows = columns if rows is None else rows
    random = rng(seed)
    points = random.uniform(0.5 - jitter / 2, 0.5 + jitter / 2, (rows, columns, 2))
    u, v = grid(n)
    if warp:
        u = u + noise(n, seed + 11, 1, waves) * warp
        v = v + noise(n, seed + 12, 1, waves) * warp
    x, y = u * columns, v * rows
    cx, cy = np.floor(x).astype(int), np.floor(y).astype(int)
    best = np.full(x.shape, 1e9)
    near_x, near_y = np.zeros_like(x), np.zeros_like(x)
    name = np.zeros(x.shape, int)
    around = [(i, j) for i in range(-2, 3) for j in range(-2, 3)]
    spots = []
    for i, j in around:
        a, b = cx + i, cy + j
        p = points[b % rows, a % columns]
        dx, dy = a + p[..., 0] - x, b + p[..., 1] - y
        spots.append((dx, dy))
        d = dx * dx + dy * dy
        closer = d < best
        best = np.where(closer, d, best)
        near_x, near_y = np.where(closer, dx, near_x), np.where(closer, dy, near_y)
        name = np.where(closer, (b % rows) * columns + a % columns, name)
    gap = np.full(x.shape, 1e9)
    total = np.zeros_like(x)
    for dx, dy in spots:
        ex, ey = dx - near_x, dy - near_y
        length = np.hypot(ex, ey)
        real = length > 1e-6
        length = np.where(real, length, 1.0)
        d = ((dx + near_x) * ex + (dy + near_y) * ey) * 0.5 / length
        gap = np.where(real, np.minimum(gap, d), gap)
        if soft:
            total += np.where(real, np.exp(-np.minimum(d, 4.0) / soft), 0.0)
    if soft:
        gap = -soft * np.log(np.maximum(total, 1e-12))
    return gap, name, near_x, near_y


def facets(n, seed, columns, rows=None, tilt=1.0, **kind):
    """A chiseled face: every cell is a flat plane with its own slant."""
    gap, name, dx, dy = cells(n, seed, columns, rows, **kind)
    random = rng(seed + 5)
    count = name.max() + 1
    a, b, c = random.uniform(-1, 1, count), random.uniform(-1, 1, count), random.uniform(0, 1, count)
    return c[name] + (dx * a[name] + dy * b[name]) * tilt, gap, name


def cracks(n, seed, columns, width, keep=0.5):
    """Thin lines that bend a little, thickest where they start."""
    gap, _, _, _ = cells(n, seed, columns, warp=0.10 / columns, waves=columns)
    rough = noise(n, seed + 22, 8, 40, 0.8) * width * 0.10
    seen = step(-0.4, 0.9, noise(n, seed + 21, 1, 5) + (keep - 0.5) * 3.0)
    line = np.maximum(gap + rough * seen, 0.0)
    return (1.0 - step(0.0, np.maximum(width * seen, 1e-4), line)) * step(0.05, 0.5, seen)


def normals(height, strength):
    """Height in 0..1 over one tile. Strength is the real slope: depth / tile size."""
    n = height.shape[0]
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 0.5 * n * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 0.5 * n * strength
    length = np.sqrt(dx * dx + dy * dy + 1.0)
    # Y points up in the texture, as Godot expects it.
    return np.stack([-dx / length, dy / length], -1) * 0.5 + 0.5


def worn(height, size, low=0.0, high=1.0):
    """Positive on edges that stick out, negative in gaps."""
    return np.clip((height - blur(height, size)) / max(height.std(), 1e-6), -1.5, 1.5) * (high - low) + low


def rgb(code):
    return np.array([int(code[i:i + 2], 16) for i in (1, 3, 5)], float) / 255.0


def linear(x):
    return np.where(x <= 0.04045, x / 12.92, ((x + 0.055) / 1.055) ** 2.4)


def srgb(x):
    x = np.clip(x, 0.0, 1.0)
    return np.where(x <= 0.0031308, x * 12.92, 1.055 * x ** (1 / 2.4) - 0.055)


def neutral(color):
    """Centers a built surface on half gray in linear light. The tint of a block
    then keeps its brightness: result = tint * texture * 2."""
    light = linear(np.clip(color, 0, 1))
    return srgb(light * 0.5 / light.mean())


# --- The ground ---

def flagstone(n=1024):
    gap, name, dx, dy = cells(n, 7, 4, jitter=0.74, warp=0.016, waves=5, soft=0.050)
    random = rng(3)
    count = name.max() + 1
    # Some stones are missing, others lie deeper. The grass has taken a few.
    kept = random.random(count) > 0.12
    margin = random.uniform(0.030, 0.085, count)
    chips = noise(n, 31, 9, 34, 1.0) * 0.0045 + noise(n, 32, 40, 140, 0.8) * 0.0016
    body = np.where(kept[name], gap - margin[name] + chips, -1.0)
    stone = step(0.0, 0.028, body)
    rounded = 1.0 - np.exp(-np.maximum(body, 0.0) * 9.0)
    slant = dx * random.uniform(-0.12, 0.12, count)[name] + dy * random.uniform(-0.12, 0.12, count)[name]
    broken = cracks(n, 77, 6, 0.030, 0.42) * stone
    pits = np.maximum(noise(n, 41, 40, 200, 0.5) - 1.2, 0.0)
    face = 0.60 + 0.20 * rounded + slant + random.uniform(-0.07, 0.07, count)[name]
    face += noise(n, 42, 3, 16) * 0.022 + noise(n, 43, 30, 220, 0.9) * 0.0045 - pits * 0.012 - broken * 0.09

    ground = 0.34 + noise(n, 44, 2, 12) * 0.040 + noise(n, 45, 24, 180, 0.9) * 0.012
    pebble_gap, pebble_name, _, _ = cells(n, 46, 40, jitter=0.95)
    small = (rng(8).random(pebble_name.max() + 1) > 0.72)[pebble_name]
    pebbles = step(0.10, 0.40, pebble_gap) * small
    ground += pebbles * 0.075
    green = step(0.15, 1.1, noise(n, 47, 2, 9) * 0.8 + 0.55 * step(0.30, 0.0, -body) * (body > -0.5))
    green *= step(-0.5, 0.35, noise(n, 48, 14, 60))
    tufts = unit(noise(n, 49, 30, 130, 0.4))
    ground = ground + green * (0.05 + tufts * 0.10)
    height = mix(ground, face, stone)

    shade = random.uniform(-1, 1, count)[name]
    rock = mix(rgb("#77727a"), rgb("#978e88"), np.clip(shade * 0.5 + 0.5, 0, 1))
    rock = mix(rock, rgb("#77778a"), step(0.3, 1.0, random.uniform(-1, 1, count)[name]) * 0.55)
    rock = rock * (1.0 + noise(n, 51, 3, 18)[..., None] * 0.055 + noise(n, 52, 40, 240, 0.7)[..., None] * 0.030)
    rock = mix(rock, rgb("#b3a899"), step(0.25, 0.9, worn(height, 7)) * stone * 0.30)
    rock = mix(rock, rgb("#6d7a52"), step(0.9, 1.9, noise(n, 53, 4, 30)) * 0.45)
    rock = rock * (1.0 - broken * 0.55 - pits * 0.12)[..., None]
    earth = mix(rgb("#574a40"), rgb("#6f5f50"), unit(noise(n, 54, 3, 40)))
    earth = mix(earth, rgb("#847868"), pebbles * 0.65)
    earth = mix(earth, mix(rgb("#4d6430"), rgb("#7f9146"), tufts), green)
    # The dirt lies dark against the foot of each stone.
    foot = np.exp(-np.maximum(-body, 0.0) * 26.0) * (1 - stone) * (body > -0.5)
    earth = earth * (1.0 - 0.34 * foot * (1.0 - green * 0.5))[..., None]
    color = mix(earth, rock, stone)
    rough = mix(0.92 - 0.05 * tufts, 0.68 + noise(n, 55, 6, 60) * 0.05, stone)
    return color, height, rough, 0.032


def soil(n=1024):
    base = noise(n, 101, 1, 7) * 0.09 + noise(n, 102, 8, 40) * 0.035 + noise(n, 103, 60, 300, 0.8) * 0.008
    height = 0.42 + base
    stones = np.zeros((n, n))
    for seed, columns, keep, size in [(104, 16, 0.86, 0.095), (105, 34, 0.76, 0.060), (106, 70, 0.70, 0.030)]:
        gap, name, dx, dy = cells(n, seed, columns, jitter=0.9, warp=0.002, waves=60, soft=0.08)
        random = rng(seed)
        kept = random.random(name.max() + 1) > keep
        lump = np.where(kept[name], step(0.12, 0.42, gap), 0.0)
        height = np.maximum(height, height + lump * size)
        stones = np.maximum(stones, lump * random.uniform(0.6, 1.0, name.max() + 1)[name])
    ruts = step(0.2, 1.6, noise(n, 107, 2, 6, 1.0, (1.0, 0.35)))
    height -= ruts * 0.05
    fibers = np.maximum(noise(n, 108, 12, 120, 0.2, (1.0, 8.0)) - 1.8, 0.0)
    color = mix(rgb("#5c4d42"), rgb("#7b6957"), unit(noise(n, 109, 2, 16)))
    color = mix(color, rgb("#8f7d68"), step(0.2, 1.2, worn(height, 9)) * 0.24)
    color = mix(color, mix(rgb("#7d756f"), rgb("#93897d"), stones), step(0.25, 0.7, stones))
    color = mix(color, rgb("#b09a6c"), np.clip(fibers, 0, 1) * 0.5)
    color = color * (1.0 + noise(n, 110, 50, 300, 0.6)[..., None] * 0.04)
    color = color * (0.86 + 0.14 * step(-1.0, 0.0, worn(height, 12)))[..., None]
    return color, height, 0.90 - 0.18 * step(0.3, 0.8, stones), 0.024


def _strokes(n, seed, count, shape, colors, scale=2):
    """Paints thousands of small leaves or blades, the lowest first."""
    size = n * scale
    random = rng(seed)
    paint = Image.new("RGB", (size, size))
    relief = Image.new("L", (size, size))
    brush, level = ImageDraw.Draw(paint), ImageDraw.Draw(relief)
    for i in range(count):
        depth = i / count
        x, y = random.uniform(0, size, 2)
        parts = shape(random, depth)
        tone = colors(random, depth)
        reach = max(np.abs(p).max() for p, _, _ in parts) * scale
        for ox in (-size, 0, size):
            if not -reach < x + ox < size + reach:
                continue
            for oy in (-size, 0, size):
                if not -reach < y + oy < size + reach:
                    continue
                for points, light, lift in parts:
                    where = [(x + ox + p[0] * scale, y + oy + p[1] * scale) for p in points]
                    brush.polygon(where, tuple(int(np.clip(c * light, 0, 1) * 255) for c in tone))
                    level.polygon(where, int(np.clip(0.12 + depth * 0.70 + lift, 0, 1) * 255))
    paint = paint.resize((n, n), Image.LANCZOS)
    relief = relief.resize((n, n), Image.LANCZOS)
    return np.asarray(paint, float) / 255.0, np.asarray(relief, float) / 255.0


def _blade(length, width):
    def shape(random, depth):
        angle = random.uniform(0, 2 * np.pi)
        size = length * random.uniform(0.6, 1.25)
        half = width * random.uniform(0.7, 1.2)
        curl = random.uniform(-0.5, 0.5)
        axis = np.array([np.cos(angle), np.sin(angle)])
        side = np.array([-axis[1], axis[0]])
        a, b = np.zeros(2), axis * size * 0.55 + side * curl * size * 0.15
        tip = axis * size + side * curl * size * 0.5
        left = [a - side * half, b - side * half * 0.8, tip, b]
        right = [a + side * half, b + side * half * 0.8, tip, b]
        return [(np.array([a - side * half, b - side * half * 0.8, b, a]), 0.80, -0.02), (np.array([a + side * half, b + side * half * 0.8, b, a]), 0.96, 0.02),
                (np.array([left[1], tip, b]), 0.98, 0.03), (np.array([right[1], tip, b]), 1.12, 0.06)]
    return shape


def _leaf(length, width, notch=0.0):
    def shape(random, depth):
        angle = random.uniform(0, 2 * np.pi)
        size = length * random.uniform(0.65, 1.2)
        half = width * random.uniform(0.8, 1.15) * size / length
        axis = np.array([np.cos(angle), np.sin(angle)])
        side = np.array([-axis[1], axis[0]])
        profile = [(0.0, 0.0), (0.16, 0.66), (0.38, 1.0), (0.62, 0.86), (0.84, 0.42), (1.0, 0.0)]
        if notch:
            profile = [(0.0, 0.0), (0.13, 0.62), (0.26, 0.60), (0.36, 1.0), (0.50, 0.70), (0.62, 0.80), (0.76, 0.40), (1.0, 0.0)]
        left = np.array([axis * u * size - side * w * half for u, w in profile])
        right = np.array([axis * u * size + side * w * half for u, w in profile])
        # The half that faces the light is brighter, so the vein shows.
        sun = float(side[1]) * -0.14
        rib = side * half * 0.045
        vein = np.array([-rib, axis * size * 0.9, rib])
        return [(left * 1.08, 0.42, -0.10), (right * 1.08, 0.42, -0.10), (left, 0.94 - sun, 0.0), (right, 0.94 + sun, 0.04), (vein, 1.22, 0.05)]
    return shape


def _between(low, high, spread=0.10, odd=None, share=0.0):
    low, high = rgb(low), rgb(high)

    def tone(random, depth):
        t = np.clip(depth ** 1.4 + random.uniform(-0.18, 0.18), 0, 1)
        color = low + (high - low) * t
        if odd is not None and random.random() < share:
            color = color * 0.45 + rgb(odd) * 0.55 * (0.4 + 0.6 * t)
        return color * (1.0 + random.uniform(-spread, spread, 3) * np.array([0.8, 0.5, 0.7]))
    return tone


def turf(n=1024):
    paint, level = _strokes(n, 201, 15000, _blade(44, 3.6), _between("#29401c", "#6f8d43", 0.08, "#978f55", 0.07))
    clumps = unit(noise(n, 202, 3, 12))
    bare = step(0.9, 1.9, noise(n, 203, 3, 14)) * step(0.50, 0.25, level)
    color = mix(paint, rgb("#4a3a29"), bare * 0.7)
    color = color * (0.80 + 0.34 * clumps)[..., None]
    color = mix(color, color * np.array([1.14, 1.02, 0.74]), step(0.0, 1.4, noise(n, 204, 2, 7)))
    height = 0.20 + level * 0.55 + clumps * 0.20
    return color, blur(height, 1.0), 0.90 - 0.10 * level, 0.028


def rock(n=1024):
    big, gap_big, _ = facets(n, 301, 4, 5, 1.0, jitter=0.95, warp=0.035, waves=5)
    middle, gap_mid, _ = facets(n, 302, 9, 12, 0.9, jitter=0.95, warp=0.02, waves=10)
    small, _, _ = facets(n, 303, 24, 30, 0.8, jitter=0.95, warp=0.01, waves=20)
    u, v = grid(n)
    bands = np.sin((v * 5 + noise(n, 304, 1, 4) * 0.13) * 2 * np.pi) * 0.5 + np.sin((v * 13 + noise(n, 305, 1, 6) * 0.10) * 2 * np.pi) * 0.25
    height = 0.24 + big * 0.30 + middle * 0.20 + small * 0.060 + bands * 0.050
    split = cracks(n, 306, 4, 0.045, 0.52)
    hair = cracks(n, 307, 11, 0.04, 0.42)
    height = blur(height, 1.6) - split * 0.12 - hair * 0.035
    height += noise(n, 308, 20, 90, 0.9) * 0.006 + noise(n, 309, 90, 300, 0.7) * 0.0016
    color = mix(rgb("#6b6470"), rgb("#8c8287"), unit(big + 0.4 * middle))
    color = mix(color, rgb("#a5968c"), step(-0.1, 0.55, bands) * 0.40)
    color = mix(color, rgb("#5d5b70"), step(0.4, 1.6, noise(n, 310, 2, 9)) * 0.45)
    color = mix(color, rgb("#8f7564"), step(0.7, 1.9, noise(n, 311, 2, 14, 1.0, (1.0, 2.6))) * 0.42)
    edges = worn(height, 6)
    color = mix(color, rgb("#cbbfb4"), step(0.30, 1.1, edges) * 0.50)
    color = color * (1.0 - 0.42 * step(0.25, 1.2, -edges) - 0.40 * split - 0.22 * hair)[..., None]
    color = color * (1.0 + noise(n, 312, 30, 260, 0.7)[..., None] * 0.035)
    return color, height, 0.80 + noise(n, 313, 4, 60) * 0.05, 0.150


def sand(n=1024):
    ripple = np.sin((grid(n)[1] * 11 + noise(n, 401, 1, 5) * 0.28) * 2 * np.pi)
    height = 0.44 + ripple * 0.035 + noise(n, 402, 2, 14) * 0.06 + noise(n, 403, 120, 480, 0.3) * 0.012
    stones = np.zeros((n, n))
    tones = np.zeros((n, n))
    for seed, columns, keep, size in [(404, 11, 0.70, 0.22), (405, 24, 0.62, 0.14), (406, 52, 0.62, 0.07)]:
        gap, name, _, _ = cells(n, seed, columns, jitter=0.85, soft=0.10)
        random = rng(seed)
        kept = random.random(name.max() + 1) > keep
        lump = np.where(kept[name], np.sqrt(np.clip((gap - 0.10) / 0.34, 0, 1)), 0.0)
        height = height + lump * size
        tones = np.where(lump > stones, random.random(name.max() + 1)[name], tones)
        stones = np.maximum(stones, lump)
    color = mix(rgb("#8a7455"), rgb("#b69c74"), unit(ripple * 0.4 + noise(n, 407, 2, 20)))
    color = color * (1.0 + noise(n, 408, 120, 480, 0.2)[..., None] * 0.06)
    pebble = mix(rgb("#6f7079"), rgb("#b0a08c"), tones)
    color = mix(color, pebble, step(0.12, 0.35, stones))
    color = color * (1.0 - 0.40 * step(0.2, 1.3, -worn(height, 6)))[..., None]
    return color, height, 0.88 - 0.40 * step(0.2, 0.5, stones), 0.045


def leafbed(n=1024):
    """Forest floor: dark soil with moss, twigs and fallen leaves."""
    paint, level = _strokes(n, 501, 1500, _leaf(46, 13, 1.0), _between("#4a3421", "#9a6a37", 0.14, "#6f7a3a", 0.30))
    under, _, _, _ = soil(n)
    bumps = unit(noise(n, 502, 14, 90, 0.6))
    green = step(-0.3, 0.7, noise(n, 503, 2, 10))
    base = mix(under * 0.80, mix(rgb("#33441f"), rgb("#73863a"), bumps), green)
    shown = step(0.10, 0.16, level)
    color = mix(base, paint, shown * 0.92)
    height = 0.26 + bumps * 0.13 * green + shown * (0.08 + level * 0.34) + noise(n, 504, 3, 20) * 0.03
    return color, height, 0.90 - 0.14 * shown, 0.045


# --- Built things ---

def _fibers(n, seed, rings=9, bend=0.030):
    u, v = grid(n)
    shift = noise(n, seed, 1, 3, 1.0, (1.0, 1.0)) * bend + noise(n, seed + 1, 2, 9, 1.0, (0.7, 2.2)) * bend * 0.3
    grain = np.zeros((n, n))
    for i, turns in enumerate((rings, rings * 3, rings * 7)):
        wave = np.sin((u * turns + shift * turns * 1.6 + 0.13 * i) * 2 * np.pi)
        grain += np.sign(wave) * np.abs(wave) ** 0.7 * (0.52, 0.30, 0.18)[i]
    streaks = noise(n, seed + 2, 24, 250, 0.35, (1.0, 14.0))
    return grain, streaks


def wood(n=512):
    grain, streaks = _fibers(n, 601)
    u, v = grid(n)
    # Two knots push the grain aside.
    knots = np.zeros((n, n))
    for x, y, size in [(0.27, 0.33, 0.050), (0.74, 0.80, 0.036)]:
        dx = (u - x + 0.5) % 1.0 - 0.5
        dy = ((v - y + 0.5) % 1.0 - 0.5) * 0.45
        d = np.hypot(dx, dy) / size
        knots = np.maximum(knots, np.exp(-d ** 2 * 1.1))
        grain = mix(grain, np.sin(d * 7.0) * 0.8, np.exp(-d ** 2 * 0.32))
    split = step(1.9, 2.9, noise(n, 605, 14, 90, 0.4, (1.0, 22.0)))
    height = 0.55 + grain * 0.10 + streaks * 0.035 - split * 0.34 - knots * 0.10 + noise(n, 606, 1, 6) * 0.05
    color = mix(rgb("#8d7258"), rgb("#c4a583"), unit(grain * 0.8 + streaks * 0.35))
    color = mix(color, rgb("#a59b90"), step(0.0, 1.8, noise(n, 607, 1, 8, 1.0, (1.0, 2.2))) * 0.45)
    color = color * (1.0 - 0.60 * split - 0.42 * knots)[..., None]
    color = color * (1.0 + noise(n, 608, 2, 10)[..., None] * 0.05)
    return neutral(color), height, 0.74 + streaks * 0.04 + split * 0.15, 0.022


def stone(n=512):
    marks, _, _ = facets(n, 701, 8, 8, 1.0, jitter=0.95, warp=0.02, waves=6)
    pits = np.maximum(noise(n, 702, 10, 80, 1.0) - 1.9, 0.0) * 1.2
    line = cracks(n, 703, 3, 0.030, 0.45)
    height = 0.50 + blur(marks, 1.6) * 0.15 + noise(n, 704, 2, 12) * 0.07 + noise(n, 705, 40, 200, 0.8) * 0.012 - pits * 0.16 - line * 0.24
    height = blur(height, 0.7)
    color = mix(rgb("#918d8a"), rgb("#b3aca2"), unit(marks + noise(n, 706, 2, 9) * 0.35))
    color = mix(color, rgb("#8c8f9b"), step(0.2, 1.7, noise(n, 707, 1, 6)) * 0.45)
    color = mix(color, rgb("#a29f78"), step(1.0, 1.9, noise(n, 708, 5, 40)) * 0.50)
    color = mix(color, rgb("#d6cfc3"), step(0.4, 1.3, worn(height, 4)) * 0.38)
    color = color * (1.0 - pits * 0.30 - line * 0.50)[..., None]
    return neutral(color), height, 0.84 + noise(n, 709, 5, 50) * 0.04, 0.026


def plaster(n=512):
    sweep = noise(n, 801, 3, 26, 0.8, (0.8, 1.5))
    line = cracks(n, 802, 3, 0.018, 0.34)
    chips = step(1.95, 2.25, noise(n, 804, 2, 20, 1.1) + noise(n, 803, 20, 90, 0.8) * 0.12)
    height = 0.62 + sweep * 0.050 + noise(n, 805, 40, 220, 0.8) * 0.018 - line * 0.18 - chips * 0.22
    color = mix(rgb("#aaa292"), rgb("#c2baa8"), unit(sweep + noise(n, 806, 1, 5) * 0.8))
    stains = step(0.4, 1.9, noise(n, 807, 3, 30, 0.8, (1.0, 5.0)))
    color = mix(color, rgb("#8d7f68"), stains * 0.45)
    color = mix(color, rgb("#94745a"), chips * 0.75)
    color = color * (1.0 - line * 0.40)[..., None]
    return neutral(color), height, 0.90 - 0.06 * unit(sweep), 0.012


def tile(n=512):
    """One roof tile and its weather, not the pattern: each tile is a block."""
    streaks = noise(n, 901, 5, 60, 0.7, (1.0, 4.0))
    pits = np.maximum(noise(n, 902, 14, 120, 0.8) - 1.8, 0.0)
    height = 0.55 + noise(n, 903, 2, 12) * 0.08 + streaks * 0.045 + noise(n, 904, 60, 240, 0.6) * 0.02 - pits * 0.10
    color = mix(rgb("#9a8d86"), rgb("#bdb0a4"), unit(streaks * 0.6 + noise(n, 905, 2, 8)))
    color = mix(color, rgb("#80776f"), step(0.5, 1.7, noise(n, 906, 2, 16)) * 0.45)
    lichen = step(1.15, 1.7, noise(n, 907, 6, 46)) * step(-0.2, 0.8, noise(n, 908, 1, 5))
    color = mix(color, rgb("#a9ab84"), lichen * 0.70)
    color = color * (1.0 - pits * 0.35)[..., None]
    return neutral(color), height + lichen * 0.08, 0.80 + lichen * 0.12 - 0.08 * unit(streaks), 0.022


def cloth(n=512):
    u, v = grid(n)
    threads = 48
    a, b = np.sin(u * threads * 2 * np.pi), np.sin(v * threads * 2 * np.pi)
    over = np.sign(np.sin(u * threads * np.pi) * np.sin(v * threads * np.pi))
    weave = np.where(over > 0, np.abs(a) ** 0.6, np.abs(b) ** 0.6)
    folds = noise(n, 1001, 1, 6, 1.0, (0.6, 1.6))
    height = 0.45 + weave * 0.16 + folds * 0.11 + noise(n, 1002, 20, 90, 0.6) * 0.02
    color = mix(rgb("#a49c90"), rgb("#bcb5a8"), unit(weave * 0.6 + folds * 0.3 + noise(n, 1003, 3, 40) * 0.25))
    color = mix(color, rgb("#93866f"), step(0.7, 2.0, noise(n, 1004, 1, 9)) * 0.40)
    return neutral(color), height, 0.92 + 0.0 * folds, 0.012


def metal(n=512):
    brushed = noise(n, 1101, 20, 220, 0.4, (1.0, 12.0))
    scratches = step(2.0, 2.8, noise(n, 1102, 20, 200, 0.2, (16.0, 1.0))) + step(2.1, 2.9, noise(n, 1103, 20, 200, 0.2, (1.0, 14.0)))
    dents = noise(n, 1104, 3, 16)
    height = 0.55 + dents * 0.07 + brushed * 0.015 - np.clip(scratches, 0, 1) * 0.06
    dull = step(-1.0, 1.9, noise(n, 1105, 1, 30, 1.2))
    color = mix(rgb("#b7b0a6"), rgb("#8d8478"), dull * 0.8)
    color = mix(color, rgb("#d9d4c8"), np.clip(scratches, 0, 1) * 0.6)
    return neutral(color), height, 0.36 + dull * 0.30, 0.012


def moss(n=512):
    gap, _, _, _ = cells(n, 1201, 11, jitter=0.95, warp=0.02, waves=12, soft=0.14)
    fine, _, _, _ = cells(n, 1202, 34, jitter=0.95, soft=0.12)
    bump = np.sqrt(np.clip(gap / 0.55, 0, 1)) * 0.6 + np.sqrt(np.clip(fine / 0.55, 0, 1)) * 0.4
    height = 0.20 + bump * 0.55 + noise(n, 1203, 30, 160, 0.6) * 0.035
    color = mix(rgb("#59683a"), rgb("#a9b56a"), unit(height + noise(n, 1204, 2, 9) * 0.06))
    color = mix(color, rgb("#b8a868"), step(0.7, 2.0, noise(n, 1205, 3, 20)) * 0.35)
    return neutral(color), height, 0.95 + 0.0 * bump, 0.030


def bark(n=512):
    gap, name, dx, _ = cells(n, 1301, 8, 2, jitter=0.95, warp=0.030, waves=4)
    plates = step(0.02, 0.24, gap)
    fine = noise(n, 1303, 10, 140, 0.6, (1.0, 9.0))
    ridge = 1.0 - np.abs(noise(n, 1304, 4, 14, 0.7, (1.0, 4.5))) * 0.75
    height = 0.16 + plates * 0.42 + ridge * 0.22 + fine * 0.055
    height = blur(height, 0.7)
    across = cracks(n, 1305, 6, 0.05, 0.35) * plates
    height -= across * 0.10
    shade = rng(1306).uniform(-1, 1, name.max() + 1)[name]
    color = mix(rgb("#7c6655"), rgb("#a48c77"), unit(height * 1.3 + fine * 0.05 + shade * 0.08))
    color = mix(color, rgb("#8f9068"), step(0.8, 2.0, noise(n, 1307, 2, 18)) * 0.45)
    color = mix(color, rgb("#bda58c"), step(0.35, 1.1, worn(height, 5)) * 0.24)
    color = color * (0.64 + 0.36 * step(0.10, 0.52, height))[..., None]
    return neutral(color), height, 0.88 + 0.0 * plates, 0.048


def paint(n=512):
    """Painted wood. The grain shows through and corners have lost their paint."""
    grain, streaks = _fibers(n, 1401, 7, 0.022)
    gone = step(1.75, 2.05, noise(n, 1405, 3, 60, 1.1, (1.0, 4.0)) + streaks * 0.18)
    height = 0.60 + grain * 0.035 + streaks * 0.022 + noise(n, 1406, 2, 9) * 0.03 - gone * 0.16
    color = mix(rgb("#aaa7a0"), rgb("#bab7b0"), unit(noise(n, 1407, 1, 10) + streaks * 0.5))
    color = mix(color, rgb("#9a8a78"), step(0.5, 1.9, noise(n, 1408, 2, 14, 1.0, (1.0, 3.5))) * 0.35)
    color = mix(color, rgb("#8a6f55"), gone * 0.85)
    return neutral(color), height, 0.56 + gone * 0.30 + 0.05 * unit(grain), 0.014


def canopy(n=512):
    """The leaves that cover a crown, seen from outside."""
    colors, level = _strokes(n, 1501, 1500, _leaf(58, 19), _between("#39421f", "#c3c98a", 0.07))
    color = colors * (0.72 + 0.34 * unit(noise(n, 1502, 2, 7)))[..., None]
    return neutral(color), blur(level, 0.7), 0.74 - 0.10 * level, 0.085


# --- Leaves, sky and water ---

def leaves():
    """Four clusters: broad leaves, narrow leaves, needles and blossom."""
    n, scale = 512, 2
    sheet = Image.new("RGBA", (n * 2, n * 2))
    kinds = [
        (_leaf(104, 35), 52, 0.74, ("#4f5a2c", "#d0d692")),
        (_leaf(120, 17), 66, 0.80, ("#4a5a34", "#cbd8a0")),
        (_leaf(92, 5), 230, 0.86, ("#46583c", "#c4d3a6")),
        (_leaf(56, 25), 120, 0.72, ("#9a6a74", "#f7e6e4")),
    ]
    for index, (shape, count, spread, (low, high)) in enumerate(kinds):
        random = rng(1601 + index)
        size = n * scale
        cover = Image.new("L", (size, size))
        tint = Image.new("RGB", (size, size), tuple(int(c * 255) for c in (rgb(low) * 0.6 + rgb(high) * 0.4)))
        brush, mask = ImageDraw.Draw(tint), ImageDraw.Draw(cover)
        colors = _between(low, high, 0.07)
        for i in range(count):
            depth = i / count
            angle = random.uniform(0, 2 * np.pi)
            away = np.sqrt(random.random()) * spread * (1.0 - depth * 0.55)
            middle = np.array([np.cos(angle), np.sin(angle)]) * away * size * 0.36 + size * 0.5
            tone = colors(random, depth)
            state = random.bit_generator.state
            for points, light, _ in _pointing(shape, random, depth, angle + random.uniform(-0.7, 0.7)):
                where = [tuple(middle + p * scale) for p in points]
                brush.polygon(where, tuple(int(np.clip(c * light, 0, 1) * 255) for c in tone))
                mask.polygon(where, 255)
            random.bit_generator.state = state
            random.random(8)
        # Colors run out under the edge, so no dark rim appears in the distance.
        filled = np.asarray(tint, float)
        solid = np.asarray(cover, float)[..., None] / 255.0
        wide_c = np.asarray(Image.fromarray((filled * solid).astype(np.uint8)).filter(ImageFilter.GaussianBlur(14)), float)
        wide_a = np.asarray(cover.filter(ImageFilter.GaussianBlur(14)), float)[..., None] / 255.0
        filled = filled * solid + (wide_c / np.maximum(wide_a, 0.02)).clip(0, 255) * (1 - solid)
        picture = Image.fromarray(filled.clip(0, 255).astype(np.uint8)).resize((n, n), Image.LANCZOS)
        picture.putalpha(cover.resize((n, n), Image.LANCZOS))
        sheet.paste(picture, ((index % 2) * n, (index // 2) * n))
    return sheet


def _pointing(shape, random, depth, angle):
    """The same leaf, turned so that it points away from the middle."""
    parts = shape(random, depth)
    tip = parts[-1][0][1]
    turn = angle - np.arctan2(tip[1], tip[0])
    spin = np.array([[np.cos(turn), -np.sin(turn)], [np.sin(turn), np.cos(turn)]])
    return [(points @ spin.T, light, lift) for points, light, lift in parts]


def _billows(n, seed, sizes, warp):
    total = np.zeros((n, n))
    for i, columns in enumerate(sizes):
        _, _, dx, dy = cells(n, seed + i, columns, jitter=0.95, warp=warp, waves=8)
        total += np.sqrt(np.clip(1.0 - (dx * dx + dy * dy) / 0.72, 0, 1)) * 0.55 ** i
    return total


def sky_forms(n=1024):
    """Cloud masses, the smaller billows on their edges and high thin wisps."""
    billow = _billows(n, 1701, (7, 14, 28), 0.012)
    mass = noise(n, 1711, 1, 6, 1.0)
    cover = unit(blur(mass * 0.60 + (billow - billow.mean()) / billow.std() * 0.42, 2.2))
    small = _billows(n, 1721, (22, 44, 88), 0.006)
    edge = unit(blur(small, 1.2) + noise(n, 1712, 8, 60, 1.3) * 0.10)
    wisps = unit(bent(noise(n, 1713, 3, 110, 1.15, (1.5, 0.35)), 1714, 0.018, 4))
    return np.stack([cover, edge, wisps], -1)


def water_relief(n=512):
    broad = 1.0 - np.abs(noise(n, 1801, 2, 6, 0.6, (1.0, 0.8))) ** 0.9 * 0.55
    small = 1.0 - np.abs(noise(n, 1802, 7, 20, 0.8)) ** 0.9 * 0.55
    height = unit(blur(broad + small * 0.42 + noise(n, 1807, 20, 60, 1.0) * 0.05, 1.8))
    flat = normals(height, 0.060)
    gap, _, _, _ = cells(n, 1804, 9, jitter=0.95, warp=0.035, waves=10)
    fine, _, _, _ = cells(n, 1805, 22, jitter=0.95, warp=0.02, waves=16)
    foam = np.maximum(1.0 - step(0.0, 0.17, gap), (1.0 - step(0.0, 0.20, fine)) * 0.7)
    foam = np.clip(foam * (0.65 + 0.35 * unit(noise(n, 1806, 4, 40))), 0, 1)
    return np.dstack([flat, height, foam])


# --- Files ---

def picture(array):
    return Image.fromarray((np.clip(array, 0, 1) * 255.0 + 0.5).astype(np.uint8))


def stack(names, columns, title, wanted):
    """All layers of one kind side by side. Godot cuts them into an array."""
    color_file, relief_file = OUT / f"{title}_color.webp", OUT / f"{title}_relief.jpg"
    keep = wanted and not all(name in wanted for name in names) and color_file.exists()
    first = globals()[names[0]]
    size = first.__defaults__[0]
    rows = -(-len(names) // columns)
    if keep:
        colors, reliefs = Image.open(color_file).convert("RGBA"), Image.open(relief_file).convert("RGB")
    else:
        colors, reliefs = Image.new("RGBA", (columns * size, rows * size)), Image.new("RGB", (columns * size, rows * size))
    for index, name in enumerate(names):
        if keep and name not in wanted:
            continue
        color, height, rough, strength = globals()[name]()
        height = np.clip(height, 0, 1)
        flat = normals(height, strength)
        spot = (index % columns * size, index // columns * size)
        colors.paste(picture(np.dstack([color, height])), spot)
        reliefs.paste(picture(np.dstack([flat, np.broadcast_to(rough, height.shape)])), spot)
        print("made", name)
    colors.save(color_file, quality=90, alpha_quality=92, exact=True, method=5)
    reliefs.save(relief_file, quality=94, subsampling=0)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    asked = set(sys.argv[1:])
    if not asked or asked & set(LAND):
        stack(LAND, 3, "land", asked)
    if not asked or asked & set(CRAFT):
        stack(CRAFT, 5, "craft", asked)
    if not asked or "leaves" in asked:
        leaves().save(OUT / "leaves.webp", quality=90, alpha_quality=100, exact=True, method=5)
    if not asked or "sky_forms" in asked:
        picture(sky_forms()).save(OUT / "sky_forms.webp", quality=88, method=5)
    if not asked or "water_relief" in asked:
        picture(water_relief()).save(OUT / "water_relief.png")
