"""Shapes the clouds: heaps of round billows with smaller billows on top.

Writes three pictures to assets/textures:
  cloud_deck.png   the sea of clouds from above, a tile of 256 meters
  cloud_heaps.png  four separate clouds from the side
  cloud_range.png  a row of clouds for the horizon, a tile in width
Red and green hold the slope, blue how open a place is. Alpha holds the height
of the deck, and how solid the others are.

Run it from the project folder: python3 tools/build_clouds.py
"""
import numpy as np
from PIL import Image

OUT = "assets/textures/"


def blur(picture, size, wrap_x, wrap_y):
    """A Gaussian blur. Sides that do not wrap repeat their last pixel."""
    pad = int(size * 4) + 1
    tall, wide = picture.shape
    full = np.pad(picture, ((0 if wrap_y else pad,) * 2, (0 if wrap_x else pad,) * 2), mode="edge").astype(np.float32)
    down = np.exp(-2 * (np.pi * size * np.fft.fftfreq(full.shape[0])) ** 2)
    along = np.exp(-2 * (np.pi * size * np.fft.rfftfreq(full.shape[1])) ** 2)
    full = np.fft.irfft2(np.fft.rfft2(full) * down[:, None] * along[None, :], full.shape)
    top, left = 0 if wrap_y else pad, 0 if wrap_x else pad
    return full[top:top + tall, left:left + wide].astype(np.float32)


def heap(random, parents, children, grandchildren, flat):
    """Spheres (x, y, z, r). z points to whoever looks at the cloud."""
    found = [parents]
    for count, low, high in ((children, 0.34, 0.66), (grandchildren, 0.24, 0.62)):
        last = found[-1]
        seat = np.repeat(last, count, axis=0)
        n = len(seat)
        turn = random.uniform(0, 2 * np.pi, n)
        up = random.uniform(flat, 1.0, n)
        side = np.sqrt(1 - up ** 2)
        size = seat[:, 3] * random.uniform(low, high, n)
        reach = seat[:, 3] * random.uniform(0.52, 0.92, n)
        found.append(np.stack([seat[:, 0] + np.cos(turn) * side * reach, seat[:, 1] + np.sin(turn) * side * reach,
                               seat[:, 2] + up * reach, size], 1))
    return np.concatenate(found)


def relief(spheres, wide, tall, wrap_x, wrap_y, floor):
    """The height of all spheres together, in pixels."""
    ground = np.full((tall, wide), floor, np.float32)
    for x, y, z, r in spheres:
        x0, x1 = int(np.floor(x - r)), int(np.ceil(x + r)) + 1
        y0, y1 = int(np.floor(y - r)), int(np.ceil(y + r)) + 1
        xs, ys = np.arange(x0, x1), np.arange(y0, y1)
        if not wrap_x:
            xs = xs[(xs >= 0) & (xs < wide)]
        if not wrap_y:
            ys = ys[(ys >= 0) & (ys < tall)]
        if len(xs) == 0 or len(ys) == 0:
            continue
        gap = r * r - (xs[None, :] - x) ** 2 - (ys[:, None] - y) ** 2
        dome = np.where(gap > 0, z + np.sqrt(np.maximum(gap, 0)), -1e9)
        where = np.ix_(ys % tall, xs % wide)
        ground[where] = np.maximum(ground[where], dome)
    return ground


def openness(height, wraps, sizes):
    """1 on top of a billow, 0 deep between two of them."""
    total = np.zeros_like(height)
    for size in sizes:
        total += np.clip(0.5 + (height - blur(height, size, *wraps)) / (size * 1.5), 0, 1)
    return total / len(sizes)


def slopes(height, wraps, soft):
    """Light goes deep into a cloud, so small billows show less than large ones."""
    right = np.zeros_like(height)
    down = np.zeros_like(height)
    for size, share in ((soft, 0.30), (soft * 3.5, 0.34), (soft * 10, 0.36)):
        smooth = blur(height, size, *wraps)
        x = (np.roll(smooth, -1, 1) - np.roll(smooth, 1, 1)) * 0.5
        y = (np.roll(smooth, -1, 0) - np.roll(smooth, 1, 0)) * 0.5
        long = np.sqrt(x ** 2 + y ** 2 + 1)
        right -= x / long * share
        down -= y / long * share
    return right, down


def sample(picture, rows, columns, wraps):
    """Reads between the pixels."""
    tall, wide = picture.shape
    r0, c0 = np.floor(rows).astype(int), np.floor(columns).astype(int)
    fr, fc = rows - r0, columns - c0
    seat = lambda r, c: picture[r % tall if wraps[1] else np.clip(r, 0, tall - 1), c % wide if wraps[0] else np.clip(c, 0, wide - 1)]
    return (seat(r0, c0) * (1 - fc) + seat(r0, c0 + 1) * fc) * (1 - fr) + (seat(r0 + 1, c0) * (1 - fc) + seat(r0 + 1, c0 + 1) * fc) * fr


def bend(shape, random, wraps, parts):
    """Where every pixel looks instead. No billow stays a perfect ball."""
    rows, columns = np.mgrid[0:shape[0], 0:shape[1]].astype(np.float32)
    for size, reach in parts:
        for way in (rows, columns):
            noise = blur(random.normal(size=shape), size, *wraps)
            way += noise / noise.std() * reach
    return rows, columns


def save(name, right, down, open_, alpha):
    picture = np.stack([right * 0.5 + 0.5, down * 0.5 + 0.5, open_, alpha], 2)
    Image.fromarray((np.clip(picture, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(OUT + name, optimize=True)
    print(name, picture.shape)


def deck():
    size = 1024
    random = np.random.default_rng(11)
    # Large billows keep some distance, so valleys stay open between them.
    parents = []
    for attempt in range(4000):
        x, y = random.uniform(0, size, 2)
        r = random.choice([150, 110, 80, 56], p=[0.14, 0.26, 0.32, 0.28]) * random.uniform(0.85, 1.15)
        far = [np.hypot((x - p[0] + size / 2) % size - size / 2, (y - p[1] + size / 2) % size - size / 2) - 0.62 * (r + p[3]) for p in parents]
        if not far or min(far) > 0:
            parents.append([x, y, -r * random.uniform(0.25, 0.55), r])
        if len(parents) >= 54:
            break
    spheres = heap(random, np.array(parents), 13, 9, 0.12)
    height = relief(spheres, size, size, True, True, -60)
    both = (True, True)
    height = sample(height, *bend(height.shape, random, both, ((6, 1.0), (18, 3.0))), both)
    height = blur(height, 2.2, *both)
    right, down = slopes(height, both, 1.8)
    high = (height - height.min()) / (height.max() - height.min())
    print("deck: %.0f pixels high, %d heaps" % (height.max() - height.min(), len(parents)))
    save("cloud_deck.png", right, down, blur(openness(height, both, (14, 34, 80)), 3.0, *both), high)


def side_view(random, parents, wide, tall, base, wrap):
    """Clouds from the side. They are flat below and billow above."""
    spheres = heap(random, parents, 13, 9, -0.15)
    spheres[:, 1] = np.minimum(spheres[:, 1], base - spheres[:, 3] * 0.35)
    depth = relief(spheres, wide, tall, wrap, False, -4000)
    wraps = (wrap, False)
    rows, columns = bend(depth.shape, random, wraps, ((3, 1.2), (9, 4.0), (28, 8)))
    gone = sample((depth < -3000).astype(np.float32), rows, columns, wraps)
    depth = np.where(gone > 0.01, -4000, sample(depth, rows, columns, wraps))
    solid = (depth > -3000).astype(np.float32)
    lowest = depth[depth > -3000].min()
    depth = np.maximum(depth, lowest)
    near = blur(depth * solid, 3, *wraps) / np.maximum(blur(solid, 3, *wraps), 0.02)
    depth = np.where(solid > 0, depth, near)
    right, down = slopes(depth, wraps, 1.2)
    alpha = blur(solid, 1.3, *wraps) * 0.6 + blur(solid, 5, *wraps) * 0.4
    alpha = sample(alpha, *bend(alpha.shape, random, wraps, ((3, 2.0), (8, 3.5))), wraps)
    rows = np.arange(tall)[:, None]
    # The flat belly thins out.
    alpha = np.clip((alpha - 0.25) / 0.6, 0, 1) * np.clip((base + 8 - rows) / (tall * 0.16), 0, 1) ** 0.8
    open_ = blur(openness(depth, wraps, (7, 18, 44)), 1.5, *wraps) * 0.75 + np.clip((base - rows) / (tall * 0.6), 0, 1) * 0.25
    return right, down, open_, alpha


def heaps():
    wide, tall = 1024, 512
    sheet = [np.zeros((tall * 2, wide * 2), np.float32) for _ in range(4)]
    for i in range(4):
        random = np.random.default_rng(40 + i)
        parents = []
        count = [13, 11, 15, 9][i]
        for k in range(count):
            # Side by side along the belly, and a few on top around the middle.
            t = (k * 2 + 1) / count - 1 + random.uniform(-0.1, 0.1)
            r = (112 - 58 * abs(t)) * random.uniform(0.8, 1.15)
            lift = (1 - abs(t)) * random.uniform(0.0, 1.0) * [170, 220, 90, 130][i]
            parents.append([wide / 2 + t * [360, 300, 400, 270][i], 440 - r * 0.45 - lift, random.uniform(-40, 40), r])
        for layer, part in zip(sheet, side_view(random, np.array(parents), wide, tall, 440, False)):
            layer[(i // 2) * tall:(i // 2 + 1) * tall, (i % 2) * wide:(i % 2 + 1) * wide] = part
    save("cloud_heaps.png", *sheet)


def horizon():
    wide, tall = 2048, 384
    random = np.random.default_rng(5)
    parents = []
    for k in range(64):
        x = k * wide / 64 + random.uniform(-12, 12)
        rise = 0.5 + 0.5 * np.sin(x / wide * 2 * np.pi * 3 + 1.0) * np.sin(x / wide * 2 * np.pi * 2)
        r = random.uniform(30, 58) * (0.7 + 0.6 * rise)
        for story in range(1 + int(rise * 3 * random.uniform(0.3, 1.1))):
            parents.append([x + random.uniform(-20, 20) * story, 330 - r * 0.4 - story * r * 0.85, random.uniform(-30, 30), r * (1 - 0.18 * story)])
    save("cloud_range.png", *side_view(random, np.array(parents), wide, tall, 350, True))


if __name__ == "__main__":
    deck()
    heaps()
    horizon()
