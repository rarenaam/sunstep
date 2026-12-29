"""Builds assets/characters/wizard.glb: the wizard of The Beyond, sitting.

Head, hood, shoulder cape and hands come from a hand-made Blender wizard, with
fewer polygons. The robe, the sleeves and the cloak are new, because the
original stands. Run it with Blender's Python (pip install bpy):

    python3 tools/wizard_game.py path/to/wizard.blend

Every point carries a tint in its color, how far it moves with the wind in UV.x,
its place along the cloth in UV.y, the kind of material in UV2.x and how open
its surroundings are in UV2.y. See shaders/beyond/wizard.gdshader.
"""
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

SOURCE = sys.argv[-1]
TARGET = Path(__file__).resolve().parent.parent / "assets/characters/wizard.glb"
UNIT = 0.14
CLOTH, SKIN, HAIR, TRIM, METAL, GEM, WOOD, EYE, IRIS = range(9)
SEAT = 0.88  # how far the torso comes down
rng = np.random.default_rng(5)

bpy.ops.wm.open_mainfile(filepath=SOURCE, load_ui=False)
graph = bpy.context.evaluated_depsgraph_get()


def tone(code):
    return np.array([int(code[i:i + 2], 16) / 255 for i in (0, 2, 4)])


NIGHT, PLUM, WINE, SILVER = tone("2c2440"), tone("4a2a58"), tone("47203f"), tone("b9b2d8")
SKINTONE, BEARD, BRASS, OAK, GEMTONE = tone("9a6a55"), tone("cfcbd6"), tone("8d85a0"), tone("4f3c33"), tone("b070ff")


class Part:
    """Loose triangles with everything the game needs to know per corner."""

    def __init__(self):
        self.v, self.f, self.c, self.k, self.s, self.u = [], [], [], [], [], []
        self.count = 0

    def add(self, v, f, tint, kind, sway=0.0, along=0.0):
        n = len(v)
        self.v.append(np.asarray(v, float))
        self.f.append(np.asarray(f, int) + self.count)
        self.c.append(np.broadcast_to(np.asarray(tint, float), (n, 3)).copy())
        self.k.append(np.full(n, float(kind)))
        self.s.append(np.broadcast_to(np.asarray(sway, float), (n,)).copy())
        self.u.append(np.broadcast_to(np.asarray(along, float), (n,)).copy())
        self.count += n

    def arrays(self):
        return (np.concatenate(self.v), np.concatenate(self.f), np.concatenate(self.c), np.concatenate(self.k),
                np.concatenate(self.s), np.concatenate(self.u))


def take(name, ratio=1.0):
    """The triangles of one object, as they show, with fewer of them."""
    source = bpy.data.objects[name]
    mesh = bpy.data.meshes.new_from_object(source.evaluated_get(graph))
    mesh.transform(source.matrix_world)
    copy = bpy.data.objects.new("copy", mesh)
    bpy.context.scene.collection.objects.link(copy)
    if ratio < 1.0:
        fewer = copy.modifiers.new("fewer", "DECIMATE")
        fewer.ratio = ratio
        bpy.context.view_layer.update()
        mesh = bpy.data.meshes.new_from_object(copy.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    mesh.calc_loop_triangles()
    v = np.empty(len(mesh.vertices) * 3)
    mesh.vertices.foreach_get("co", v)
    f = np.empty(len(mesh.loop_triangles) * 3, int)
    mesh.loop_triangles.foreach_get("vertices", f)
    bpy.data.objects.remove(copy)
    return v.reshape(-1, 3), f.reshape(-1, 3)


def moved(matrix, v):
    m = np.array(matrix)
    return v @ m[:3, :3].T + m[:3, 3]


def screen(px, py, d):
    # The camera of the original: pixels of its drawing and a depth.
    s = (40.0 - d) / 40.0
    return Vector(((px / 100 - 6.12 + 0.0) * s, -d, (7.68 - py / 100) * s))


# ---------------------------------------------------------------- head
eyes, _ = take("Ogen")
left, right = eyes[eyes[:, 0] < np.median(eyes[:, 0])].mean(0), eyes[eyes[:, 0] > np.median(eyes[:, 0])].mean(0)
turn = Matrix.Rotation(math.radians(9), 4, "Y") @ Matrix.Rotation(math.radians(16), 4, "Z") @ Matrix.Rotation(math.radians(4), 4, "X")
inner = np.array(turn)[:3, :3]
middle = (left + right) / 2 - inner @ np.array((0, 0.062 - 0.06, -0.004)) * UNIT
HEAD = Matrix.Translation(Vector(middle)) @ turn
NECK = np.array((0.0, 0.050, -0.150))
to_head = HEAD.inverted()


def head_piece(part, name, tint, kind, ratio=1.0, shape=None, sway=None):
    v, f = take(name, ratio)
    v = moved(to_head, v)
    if shape is not None:
        v = shape(v)
    s = sway(v) if sway is not None else 0.0
    part.add(v - NECK, f, tint, kind, s, v[:, 2])


def long_beard(v):
    v = v.copy()
    start = -0.072
    low = np.clip(start - v[:, 2], 0, None)
    v[:, 2] -= low * 2.5
    part = np.clip(low / 0.10, 0, 1.3)
    v[:, 0] *= 1.0 - 0.30 * part
    v[:, 1] -= 0.085 * part - 0.03 * part ** 2
    v[:, 0] += 0.010 * np.sin(v[:, 2] * 40) * part
    return v


head = Part()
head_piece(head, "Hoofd", SKINTONE, SKIN, 0.15)
head_piece(head, "Lippen", tone("7d4c48"), SKIN)
head_piece(head, "Littekens", tone("6b3f38"), SKIN)
head_piece(head, "Wenkbrauwen", tone("a9a4b2"), HAIR)
head_piece(head, "Ogen", tone("e8e2ea"), EYE)
head_piece(head, "Irissen", GEMTONE, IRIS)
head_piece(head, "Pupilgloed", tone("ffffff"), IRIS)
wind = lambda v: np.clip((-0.05 - v[:, 2]) * 3.0, 0, 0.9)
head_piece(head, "Baardvolume", BEARD * 0.86, HAIR, 0.3, long_beard, wind)
head_piece(head, "Baardlokken", BEARD, HAIR, 0.42, long_beard, wind)
head_piece(head, "Haarlokken", BEARD * 0.94, HAIR, 0.38, None, lambda v: np.clip((-0.02 - v[:, 2]) * 2.0, 0, 0.6))
hood = lambda v: np.clip((v[:, 1] - 0.10) * 1.2, 0, 0.3)
head_piece(head, "Kap", NIGHT, CLOTH, 0.45, None, hood)
head_piece(head, "Kap - bies top", SILVER, TRIM, 0.3)
head_piece(head, "Kap - borduursel", SILVER, TRIM)

# ---------------------------------------------------------------- torso
body = Part()
LOWER = np.array((0.02, 0.0, -SEAT))
for name, tint, kind, ratio in [
        ("Tuniek", NIGHT, CLOTH, 0.5), ("Mantel bovenlaag", NIGHT * 1.15, CLOTH, 0.5), ("Mantel bovenlaag - bies hem", SILVER, TRIM, 0.3),
        ("Mantel onderlaag", PLUM, CLOTH, 0.5), ("Mantel onderlaag - bies hem", SILVER, TRIM, 0.3), ("Schoudermantel achter", NIGHT * 1.1, CLOTH, 0.4),
        ("Schoudermantel achter - bies hem", SILVER, TRIM, 0.25), ("Kraagsjaal links", WINE, CLOTH, 0.4), ("Kraagsjaal links - bies hem", SILVER, TRIM, 1),
        ("Kraagsjaal rechts", WINE, CLOTH, 0.4), ("Kraagsjaal rechts - bies hem", SILVER, TRIM, 1), ("Kraag links", NIGHT, CLOTH, 1),
        ("Kraag links - bies top", SILVER, TRIM, 1), ("Kraag rechts", NIGHT, CLOTH, 1), ("Kraag rechts - bies top", SILVER, TRIM, 1),
        ("Voorpand mantel", NIGHT * 1.2, CLOTH, 1), ("Voorpand mantel - bies hem", SILVER, TRIM, 1), ("Voorpand mantel - bies left", SILVER, TRIM, 1),
        ("Voorpand mantel - bies right", SILVER, TRIM, 1), ("Voorpand - borduursel", SILVER, TRIM, 1), ("Rechterpand mantel", WINE, CLOTH, 1),
        ("Rechterpand mantel - bies left", SILVER, TRIM, 1), ("Stola", WINE, CLOTH, 1), ("Middelsjerp", WINE, CLOTH, 0.3),
        ("Broche", BRASS, METAL, 1), ("Brochesteen", GEMTONE, GEM, 1), ("Brochester", tone("ffffff"), GEM, 1), ("Schouderlap", PLUM, CLOTH, 0.4)]:
    v, f = take(name, ratio)
    v = v + LOWER
    body.add(v, f, tint, kind, np.clip((0.72 - v[:, 2]) * 0.25, 0, 0.06) if kind in (CLOTH, TRIM) else 0.0, v[:, 2])


def surface(part, grid, tint, kind, sway, closed=False, both=True):
    """A grid of points, rows down and columns across, as cloth with two sides."""
    rows, columns = grid.shape[:2]
    v = grid.reshape(-1, 3)
    f = []
    for r in range(rows - 1):
        for c in range(columns if closed else columns - 1):
            a, b = r * columns + c, r * columns + (c + 1) % columns
            f += [(a, a + columns, b), (b, a + columns, b + columns)]
    f = np.array(f)
    tints = tint.reshape(-1, 3) if tint.ndim == 3 else tint
    part.add(v, f, tints, kind, sway.reshape(-1), v[:, 2])
    if both:
        # The lining, a little inside.
        a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
        n = np.zeros_like(v)
        face = np.cross(b - a, c - a)
        for k in range(3):
            np.add.at(n, f[:, k], face)
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        part.add(v - n * 0.006, f[:, ::-1], np.asarray(tints) * 0.55, kind, sway.reshape(-1), v[:, 2])


def cord(part, points, radius, sway, tint=SILVER, kind=TRIM, closed=False, sides=5):
    p = np.asarray(points, float)
    n = len(p)
    ahead = np.roll(p, -1, 0) - np.roll(p, 1, 0) if closed else np.gradient(p, axis=0)
    ahead /= np.maximum(np.linalg.norm(ahead, axis=1, keepdims=True), 1e-9)
    side = np.cross(ahead, (0.0, 0.0, 1.0))
    side /= np.maximum(np.linalg.norm(side, axis=1, keepdims=True), 1e-9)
    up = np.cross(side, ahead)
    v = np.concatenate([p + (side * math.cos(a) + up * math.sin(a)) * radius for a in np.arange(sides) * 2 * math.pi / sides])
    f = []
    for i in range(n if closed else n - 1):
        j = (i + 1) % n
        for k in range(sides):
            m = (k + 1) % sides
            f += [(k * n + i, m * n + i, k * n + j), (k * n + j, m * n + i, m * n + j)]
    part.add(v, np.array(f), tint, kind, np.tile(np.broadcast_to(sway, (n,)), sides), v[:, 2])


def bump(x, wide):
    return np.exp(-(x / wide) ** 2)


# The robe over crossed legs. Seen from above every point of the cloth lies on
# whatever is highest there: the body, a thigh or a shin.
LEGS = [((0.10, 0.02, 0.15), (0.50, -0.20, 0.135), 0.125, 0.100), ((-0.10, 0.02, 0.15), (-0.50, -0.20, 0.135), 0.125, 0.100),
        ((0.50, -0.20, 0.115), (-0.20, -0.40, 0.055), 0.090, 0.070), ((-0.50, -0.20, 0.115), (0.24, -0.37, 0.060), 0.090, 0.070),
        ((0.0, 0.05, 0.12), (0.0, 0.14, 0.12), 0.24, 0.22)]


def legs(x, y):
    """How far outside the legs a point is, and how high they are below it."""
    away = np.full(np.shape(x), 9.0)
    high = np.full(np.shape(x), -1.0)
    for a, b, r0, r1 in LEGS:
        a, b = np.array(a), np.array(b)
        d = b[:2] - a[:2]
        t = np.clip(((x - a[0]) * d[0] + (y - a[1]) * d[1]) / max(d @ d, 1e-9), 0, 1)
        gap = np.hypot(x - a[0] - d[0] * t, y - a[1] - d[1] * t)
        r = r0 + (r1 - r0) * t
        away = np.minimum(away, gap - r)
        top = a[2] + (b[2] - a[2]) * t + np.sqrt(np.maximum(r * r - np.minimum(gap, r) ** 2, 0))
        soft = 0.03
        high = np.logaddexp(high / soft, np.where(gap < r, top, a[2] + (b[2] - a[2]) * t - (gap - r) * 1.2) / soft) * soft
    return away, high


def robe(columns=120, rows=24):
    turn = np.linspace(0, 2 * math.pi, columns, endpoint=False)  # 0 is the left side, pi/2 the back
    ways = np.stack([np.cos(turn), np.sin(turn)], 1)
    reach = np.zeros(columns)
    for far in np.arange(0.18, 0.9, 0.005):
        away, _ = legs(ways[:, 0] * far, ways[:, 1] * far)
        reach = np.where(away < 0.055, far, reach)
    for _ in range(4):
        reach = (np.roll(reach, 1) + reach * 2 + np.roll(reach, -1)) / 4
    folds = 0.5 * np.sin(turn * 17 + 1.3 * np.sin(turn * 3)) + 0.32 * np.sin(turn * 26 + 2) + 0.25 * np.sin(turn * 11 + 0.7)
    folds = np.sign(folds) * np.abs(folds) ** 0.8
    ragged = 0.35 * np.sin(turn * 23) + 0.35 * np.sin(turn * 41 + 1) + rng.normal(0, 0.25, columns)
    grid = np.zeros((rows, columns, 3))
    sway = np.zeros((rows, columns))
    tints = np.zeros((rows, columns, 3))
    last = rows - 6
    for r in range(rows):
        t = min(r / last, 1.0)
        over = max(r - last, 0) / (rows - 1 - last)
        far = 0.165 + (reach - 0.165) * t ** 0.9
        depth = 0.004 + 0.012 * t + 0.030 * over
        x = ways[:, 0] * (far + folds * depth + 0.075 * over ** 0.7)
        y = ways[:, 1] * (far + folds * depth + 0.075 * over ** 0.7)
        _, high = legs(x, y)
        cone = 0.40 - (far - 0.165) * 1.9
        z = np.logaddexp(cone / 0.03, (high + 0.018) / 0.03) * 0.03 + folds * depth * 0.9
        if over > 0:
            z = grid[last][:, 2] - 0.17 * over ** 1.15 * (1 + 0.30 * ragged * (r == rows - 1)) + 0.35 * (0.05 - grid[last][:, 2]) * over
        grid[r] = np.stack([x, y, z], 1)
        sway[r] = 0.75 * over ** 1.3
        tints[r] = (NIGHT * (1 - 0.35 * t) + PLUM * 0.35 * t) * (1.0 + 0.18 * folds[:, None])
    return grid, sway, tints


grid, sway, tints = robe()
surface(body, grid, tints, CLOTH, sway, closed=True)
for row, thick in ((-1, 0.0062), (-3, 0.0040)):
    cord(body, grid[row] * np.array((1.006, 1.006, 1)), thick, sway[row], closed=True)

# A panel with signs down the front, from the sash over the shins.
columns = grid.shape[1]
center = int(columns * 0.75)
span = np.arange(center - 6, center + 7)
panel = grid[1:-2, span].copy()
panel[..., 1] -= 0.016
panel[..., 2] += 0.010
smooth = panel.copy()
for c in range(panel.shape[1]):
    part = c / (panel.shape[1] - 1)
    smooth[:, c] = panel[:, 0] * (1 - part) + panel[:, -1] * part
    smooth[:, c, 1] -= 0.020 * math.sin(part * math.pi)
panel = smooth * 0.75 + panel * 0.25
surface(body, panel, WINE, CLOTH, sway[1:-2, span])
for c in (0, -1):
    cord(body, panel[:, c] + np.array((0, -0.004, 0.003)), 0.0055, sway[1:-2, span[c]])
cord(body, panel[-1] + np.array((0, -0.004, 0.0)), 0.0055, sway[-3, span])
middle_line = panel[:, 6] + np.array((0, -0.007, 0.005))
for i in range(4, len(middle_line) - 3, 5):
    p, q = middle_line[i], middle_line[i + 3]
    m = (p + q) / 2
    side = np.array((0.026, 0, 0))
    cord(body, [p, m + side, q, m - side, p], 0.0036, sway[i, center])
    cord(body, [m - side * 0.4, m + side * 0.4], 0.0036, sway[i, center])


# The cloak: from the shoulders over the back, wide and torn at the hem.
def cloak(columns=84, rows=24):
    turn = np.linspace(-0.62, math.pi + 0.62, columns)
    folds = 0.6 * np.sin(turn * 13 + 0.8 * np.sin(turn * 4)) + 0.4 * np.sin(turn * 21 + 1)
    grid = np.zeros((rows, columns, 3))
    sway = np.zeros((rows, columns))
    tints = np.zeros((rows, columns, 3))
    torn = np.abs(np.sin(turn * 9 + 1)) * 0.6 + rng.random(columns) * 0.5
    for r in range(rows):
        t = r / (rows - 1)
        spread = 0.165 + 0.25 * t ** 0.9 + 0.42 * np.clip((t - 0.55) / 0.45, 0, 1) ** 1.5
        z = 0.70 - 0.68 * min(t / 0.80, 1) ** 1.05
        z = z - 0.13 * np.clip((t - 0.80) / 0.20, 0, 1) * (1 + 0.55 * torn * (r >= rows - 2))
        depth = 0.012 + 0.042 * t
        out = spread * (1 + 0.0 * turn) + folds * depth
        grid[r] = np.stack([np.cos(turn) * out * 1.06, 0.015 + np.sin(turn) * out * 0.92, np.full(columns, 1.0) * z], 1)
        sway[r] = np.clip((t - 0.35) / 0.65, 0, 1) ** 1.5
        tints[r] = (PLUM * (1 - 0.4 * t) + NIGHT * 0.4 * t) * (1.0 + 0.16 * folds[:, None])
    return grid, sway, tints


grid, sway, tints = cloak()
surface(body, grid, tints, CLOTH, sway)
cord(body, grid[-1], 0.0058, sway[-1])
for c in (0, -1):
    cord(body, grid[:, c], 0.0058, sway[:, c])

# ---------------------------------------------------------------- arms
hand_v, hand_f = take("Rechterhand", 0.13)
ink_v, ink_f = take("Onderarmrunen")
strap_v, strap_f = take("Polsband rechts")
ring_v, ring_f = take("Ringen rechterhand", 0.6)
fingers = hand_v[:, 1].argsort()[:60]
tip = hand_v[fingers].mean(0)
elbow = hand_v[hand_v[:, 1].argsort()[-60:]].mean(0)
wrist = strap_v.mean(0)


def frame(origin, way, up):
    y = np.asarray(way, float)
    y /= np.linalg.norm(y)
    x = np.cross(y, up)
    x /= np.linalg.norm(x)
    z = np.cross(x, y)
    m = Matrix.Identity(4)
    for i, axis in enumerate((x, y, z)):
        for k in range(3):
            m[k][i] = axis[k]
    for k in range(3):
        m[k][3] = origin[k]
    return m


SHOULDER = np.array((-0.205, 0.02, 0.665))
ELBOW = np.array((-0.385, 0.030, 0.385))
WRIST = np.array((-0.475, -0.205, 0.300))
source = frame(wrist, wrist - elbow, (0, 0, 1))
goal = frame(WRIST, (WRIST - ELBOW) * np.array((1, 1, 0.4)), (0.10, 0.12, 1))
to_knee = goal @ source.inverted()


def curve(points, n):
    p = [np.asarray(q, float) for q in points]
    p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]
    out = []
    for u in np.linspace(0, len(p) - 3 - 1e-6, n):
        i = int(u)
        t = u - i
        a, b, c, d = p[i:i + 4]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out)


def arm(mirror):
    part = Part()
    flip = np.array((-1, 1, 1)) if mirror else np.ones(3)
    base = SHOULDER * flip

    def put(v, f, tint, kind, sway=0.0, along=0.0):
        part.add(v * flip - base, f[:, ::-1] if mirror else f, tint, kind, sway, along)

    v = moved(to_knee, hand_v)
    put(v, hand_f, SKINTONE, SKIN, 0.0, v[:, 2])
    put(moved(to_knee, ink_v), ink_f, GEMTONE, TRIM)
    put(moved(to_knee, strap_v), strap_f, tone("4a3a44"), WOOD)
    put(moved(to_knee, ring_v), ring_f, SILVER, METAL)
    # A wide sleeve that hangs down from the wrist.
    line = curve([SHOULDER + (0.05, 0, 0.03), (SHOULDER + ELBOW) / 2 + (-0.035, 0.02, 0.02), ELBOW, (ELBOW * 0.45 + WRIST * 0.55), WRIST * 0.92 + ELBOW * 0.08], 22)
    columns = 30
    turns = np.arange(columns) * 2 * math.pi / columns
    grid = np.zeros((len(line), columns, 3))
    sway = np.zeros((len(line), columns))
    tints = np.zeros((len(line), columns, 3))
    ahead = np.gradient(line, axis=0)
    ahead /= np.linalg.norm(ahead, axis=1, keepdims=True)
    for r in range(len(line)):
        t = r / (len(line) - 1)
        x = np.cross(ahead[r], (0, 0, 1))
        x /= np.linalg.norm(x)
        z = np.cross(x, ahead[r])
        wide = 0.088 + 0.012 * math.sin(t * 5) + 0.055 * max(0, (t - 0.55) / 0.45) ** 1.2
        fold = 0.011 * (0.3 + t) * np.sin(turns * 5 + t * 5) + 0.010 * np.sin(t * 34 + np.cos(turns) * 2) * bump(t - 0.52, 0.2) * 2
        round_ = np.cos(turns)[:, None] * x * (wide + fold)[:, None] + np.sin(turns)[:, None] * z * (wide + fold)[:, None]
        drop = np.clip(-np.sin(turns), 0, 1) ** 1.2 * 0.115 * max(0, (t - 0.6) / 0.4) ** 1.5
        grid[r] = line[r] + round_ - np.stack([0 * drop, 0 * drop, drop], 1)
        sway[r] = drop * 3.0
        tints[r] = NIGHT * (1.05 + 5.0 * fold[:, None])
    scratch = Part()
    surface(scratch, grid, tints, CLOTH, sway, closed=True)
    cord(scratch, grid[-1], 0.0060, sway[-1], closed=True)
    cord(scratch, grid[-3], 0.0038, sway[-3], closed=True)
    v, f, c, k, s, u = scratch.arrays()
    part.v.append(v * flip - base)
    part.f.append((f[:, ::-1] if mirror else f) + part.count)
    part.c.append(c)
    part.k.append(k)
    part.s.append(s)
    part.u.append(u)
    part.count += len(v)
    return part, base


arm_right, at_right = arm(False)
arm_left, at_left = arm(True)

# ---------------------------------------------------------------- staff
staff = Part()
FOOT = np.array((0.38, -0.12, 0.95))
for name, tint, kind, ratio in [("Stafschacht", OAK, WOOD, 1), ("Klauwen en ranken", OAK * 0.85, WOOD, 0.45), ("Kristal", GEMTONE, GEM, 1), ("Kristalribben", tone("ffffff"), GEM, 1)]:
    v, f = take(name, ratio)
    staff.add((v - FOOT) * 0.88, f, tint, kind, 0.0, v[:, 2])

# ---------------------------------------------------------------- eyelids
lids = Part()
for side in (-1, 1):
    center = np.array((side * 0.23, 0.062, -0.004)) * UNIT
    radius = 0.1125 * UNIT
    v, f = [], []
    n, m = 9, 14
    for i in range(n):
        for j in range(m):
            a = math.radians(-58 + 128 * i / (n - 1))
            b = math.radians(-82 + 164 * j / (m - 1))
            v.append((radius * math.cos(a) * math.sin(b), -radius * math.cos(a) * math.cos(b), radius * math.sin(a)))
    for i in range(n - 1):
        for j in range(m - 1):
            a = i * m + j
            f += [(a, a + 1, a + m), (a + 1, a + m + 1, a + m)]
    lids.add(np.array(v) + center * np.array((1, 0, 0)), np.array(f), SKINTONE * 0.86, SKIN, 0.0, 0.0)
LIDS = np.array((0.0, 0.062, -0.004)) * UNIT

# ---------------------------------------------------------------- out
for thing in list(bpy.data.objects):
    bpy.data.objects.remove(thing)
place = {"Body": np.zeros(3), "ArmR": at_right, "ArmL": at_left, "Staff": np.array((0.78, 0.10, 0.62))}
head_at = np.array((-0.022, -0.055, 0)) + (np.asarray(middle) + inner @ NECK) * np.array((0, 0, 1)) + np.array((0, 0, -SEAT))
head_at[1] = (np.asarray(middle) + inner @ NECK)[1]
place["Head"] = head_at
place["Lids"] = head_at + LIDS - NECK
parts = {"Body": body, "ArmR": arm_right, "ArmL": arm_left, "Staff": staff, "Head": head, "Lids": lids}

# How much of the sky every point sees, over the whole figure.
everything, faces, start = [], [], 0
for name, part in parts.items():
    if name in ("Staff", "Lids"):
        continue
    v, f, *_ = part.arrays()
    everything.append(v + place[name])
    faces.append(f + start)
    start += len(v)
tree = BVHTree.FromPolygons(np.concatenate(everything).tolist(), np.concatenate(faces).tolist())
rays = []
for i in range(20):
    z = 1 - (i + 0.5) / 20
    r = math.sqrt(1 - z * z)
    rays.append((r * math.cos(i * 2.39996), r * math.sin(i * 2.39996), z))


def openness(v, f, offset):
    a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
    n = np.zeros_like(v)
    face = np.cross(b - a, c - a)
    for k in range(3):
        np.add.at(n, f[:, k], face)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    out = np.ones(len(v))
    for i in range(len(v)):
        normal = Vector(n[i])
        turned = normal.to_track_quat("Z", "Y")
        at = Vector(v[i] + offset) + normal * 0.004
        hit = 0.0
        for ray in rays:
            found = tree.ray_cast(at, turned @ Vector(ray), 0.22)
            if found[0] is not None:
                hit += (1 - found[3] / 0.22) ** 0.5
        out[i] = 1 - hit / len(rays)
    return out


def to_linear(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


total = 0
objects = {}
for name, part in parts.items():
    v, f, c, k, s, u = part.arrays()
    solid = np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1) > 1e-12
    f = f[solid]
    light = openness(v, f, place[name]) if name not in ("Staff", "Lids") else np.ones(len(v))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(v.tolist(), [], f.tolist())
    mesh.shade_smooth()
    loops = np.empty(len(mesh.loops), int)
    mesh.loops.foreach_get("vertex_index", loops)
    one = mesh.uv_layers.new(name="UVMap")
    one.data.foreach_set("uv", np.stack([s, 1 - u], 1)[loops].ravel())
    two = mesh.uv_layers.new(name="Kind")
    two.data.foreach_set("uv", np.stack([(k + 0.5) / 16, 1 - light], 1)[loops].ravel())
    paint = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    paint.data.foreach_set("color", np.concatenate([np.clip(to_linear(np.clip(c, 0, 1)), 0, 1), np.ones((len(c), 1))], 1).ravel())
    mesh.color_attributes.active_color = paint
    thing = bpy.data.objects.new(name, mesh)
    thing.location = Vector(place[name])
    bpy.context.scene.collection.objects.link(thing)
    objects[name] = thing
    total += len(f)
    print(name, len(v), len(f), np.round(v.min(0) + place[name], 2), np.round(v.max(0) + place[name], 2))
bpy.context.view_layer.update()
objects["Lids"].parent = objects["Head"]
objects["Lids"].matrix_parent_inverse = objects["Head"].matrix_world.inverted()
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=str(TARGET), export_format="GLB", use_selection=True, export_materials="NONE",
                          export_vertex_color="ACTIVE", export_yup=True, export_apply=False, export_animations=False)
print("triangles", total, "size", TARGET.stat().st_size)
