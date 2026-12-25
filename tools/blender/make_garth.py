"""
make_garth.py - the kitchen garden, the barn floor, the chapel's plain things and the bloomery (Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_garth.py -- <out_dir>

What was still blocks, balls and cylinders on the walk of 2026-12-25:

  GARDEN    Bed_A (9 x 8) and Bed_B (7 x 12) dug earth in ridges, 1.4 apart along X; Plant_1..5 what the winter left on them:
            a cabbage, a bolted stalk, onion tops, dry seed heads, turnip leaves; Beans (poles, cord, vine);
            Scarecrow (pole, coat, head, thread, straw, hat, rope): 9 studs, its face toward -Z
  GROUND    Straw_1..3 loose stalks; Bone_1 thigh, _2 rib, _3 shin (along Z); Ore_1..3; Spoil_1..2 thrown earth; Lime
  BARN      Truss_Hay + Truss_Rope: hay was cut from the stack in blocks and tied, 3.6 x 2.1 x 2.2
  YARD      Barrow (wood, iron), the wheel toward -Z; Bellows, the nozzle toward -Z: Wood and Iron stand still, Top and Tacks turn about
            the hinge (0, 2.30, -2.0), Fold_1..4 a quarter, half ... of the way (Client/Controllers/FixtureController)
  CHAPEL    Lectern + Tome (cover, pages, ink), the reader stands toward -Z; Volume (a shut book); Font (stone, water) + Lid;
            Candle_1..2 on the floor, Candle_3 + Stick for an altar, Flame
  BLOOMERY  Furnace (clay, stone, band, ember, slag), its mouth toward -Z

One unit is one stud, +Y up, origin on the ground. One object, one material; tools/DressGarth.luau gives it the game's own.
"""
import bpy, bmesh, sys, os, math, random
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from craft import *  # noqa

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else os.path.join(os.getcwd(), "garth_out"))
os.makedirs(OUT, exist_ok=True)
random.seed(1412)
bpy.ops.wm.read_factory_settings(use_empty=True)
M.update({
    "earth": material("earth", srgb(86, 68, 52), 0, 1.0),
    "leaf": material("leaf", srgb(126, 108, 72), 0, 0.9),
    "stalk": material("stalk", srgb(148, 124, 86), 0, 0.9),
    "wood": material("wood", srgb(122, 98, 74), 0, 0.8),
    "oak": material("oak", srgb(98, 74, 54), 0, 0.75),
    "iron": material("iron", srgb(70, 66, 62), 0.8, 0.55),
    "rope": material("rope", srgb(140, 116, 82), 0, 0.95),
    "stone": material("stone", srgb(128, 124, 118), 0, 0.9),
    "coat": material("coat", srgb(104, 88, 66), 0, 1.0),
    "sack": material("sack", srgb(158, 140, 110), 0, 1.0),
    "straw": material("straw", srgb(178, 150, 96), 0, 0.95),
    "bone": material("bone", srgb(188, 176, 148), 0, 0.7),
    "lime": material("lime", srgb(206, 204, 196), 0, 1.0),
    "leather": material("leather", srgb(80, 56, 40), 0, 0.75),
    "page": material("page", srgb(196, 178, 140), 0, 0.9),
    "ink": material("ink", srgb(46, 34, 26), 0, 0.9),
    "wax": material("wax", srgb(212, 198, 164), 0, 0.45),
    "flame": material("flame", srgb(255, 190, 110), 0, 0.5),
    "clay": material("clay", srgb(128, 96, 74), 0, 1.0),
    "ember": material("ember", srgb(255, 110, 30), 0, 0.8),
    "slag": material("slag", srgb(44, 40, 40), 0.2, 0.45),
    "water": material("water", srgb(20, 24, 28), 0, 0.1),
    "marker": material("marker", (1, 0, 1), 0, 1),
})
U = V((0, 1, 0))
uni = random.uniform


def flat_dir(a):
    return V((math.cos(a), 0, math.sin(a)))


# ======================================================================================================================
# THE GARDEN
# ======================================================================================================================
def ridge(x, z, w, l, seed):
    """height of dug earth: ridges along Z every 1.4, the sides let down to under the ground"""
    s = V((seed * 7.1, seed * 3.7, seed))
    q = V((x, 0, z))
    n0 = int(w / 1.4)
    phase = 0.0 if n0 % 2 else 0.7                                                    # an even number of ridges stands either side of the middle
    wob = noise.noise(q * 0.35 + s) * 0.22
    y = 0.34 + 0.17 * math.cos((x + wob - phase) / 1.4 * math.tau)
    y += noise.noise(q * 0.9 + s) * 0.12 + noise.noise(q * 2.6 + s) * 0.13 + noise.noise(q * 5.5 + s) * 0.08
    edge = min(w / 2 - abs(x), l / 2 - abs(z)) + noise.noise(q * 0.8 + s + V((9, 0, 0))) * 0.30
    k = max(0.0, min(1.0, edge / 0.85))
    return -0.3 + (y + 0.3) * (k * k * (3 - 2 * k))


def bed(name, w, l, seed):
    ow, ol = w + 0.7, l + 0.7
    nu, nv = int(ow / 0.235), int(ol / 0.36)
    bm = grid_surface(lambda u, v: V(((u - 0.5) * ow, ridge((u - 0.5) * ow, (0.5 - v) * ol, w, l, seed), (0.5 - v) * ol)), nu, nv)
    c = []
    for _ in range(int(w * l / 3.4)):
        x, z = uni(-w / 2, w / 2), uni(-l / 2, l / 2)
        r = uni(0.07, 0.17)
        c.append(rock((x, ridge(x, z, w, l, seed) + r * 0.25, z), r, (1, 0.75, uni(0.8, 1.3)), 1, 0.7))
    finish(name, merge([bm] + [each(merge(c))]), "earth", 26)


bed("Bed_A", 9, 8, 1)
bed("Bed_B", 7, 12, 2)


def leaf(base, a, length, width, rise, droop, curl=0.25, nv=5, stalk=0.2, roll=0.0, ragged=0.16, tip=0.0):
    """a withered leaf leaving `base` toward the angle a: a stalk, a fold along the rib, edges that have dried and curled.
    Two-sided: Roblox draws a face from the front only."""
    out = flat_dir(a)
    side = U.cross(out).normalized()
    s = V((uni(0, 60), uni(0, 60), uni(0, 60)))
    bend = uni(-0.35, 0.35)
    U6 = (-1, -0.45, 0, 0.45, 1, 0)

    def f(u, v):
        k = int(round(u * 6)) % 6
        t = v
        under = k == 5
        m = max(0.0, (t - stalk) / (1 - stalk))
        w = width / 2 * (max(0.0, math.sin(math.pi * min(1, m * 0.93 + 0.03))) ** 0.62 if m > 0 else 0) + 0.028 * (1 - 0.6 * t)
        x = U6[k]
        w *= 1 + noise.noise(V((t * 6, x * 3, 0)) + s) * ragged * 2
        p = V(base) + out * (length * (t - 0.22 * t * t * droop)) + U * (rise * t - droop * length * t * t * 0.9) + side * (bend * t * t * length * 0.6)
        p += side * (x * w)
        p += U * (abs(x) ** 1.4 * w * curl * (1 + 1.4 * noise.noise(V((t * 4, x, 5)) + s)) + (x * w) * roll)
        p += U * noise.noise(V((t * 5, x * 2.2, 11)) + s) * 0.07 * (t > 0.1)
        if under:
            p -= U * (0.022 + 0.03 * (1 - t))
        p.y = max(p.y, tip)
        return p
    return grid_surface(f, 6, nv, closed_u=True, cap=False)


def stem(p0, p1, r0, r1, wob=0.06, n=4, seg=5):
    p0, p1 = V(p0), V(p1)
    pts = [p0.lerp(p1, i / n) + V((uni(-wob, wob), 0, uni(-wob, wob))) * (0 < i) for i in range(n + 1)]
    return tube(pts, [r0 + (r1 - r0) * i / n for i in range(n + 1)], seg)


def shell_ball(c, r, squash, seed, ribs=5):
    """a dried cabbage heart: leaves folded over one another"""
    s = V((seed, seed * 2.1, 0))

    def f(u, v):
        a, e = u * math.tau, (v - 0.5) * math.pi
        k = 1 + 0.10 * abs(math.sin(a * ribs / 2 + v * 5 + noise.noise(V((v * 3, a, 0)) + s) * 2)) + noise.noise(V((math.cos(a), v * 3, math.sin(a))) * 1.4 + s) * 0.24
        q = V((math.cos(a) * math.cos(e) * squash[0], math.sin(e) * squash[1], math.sin(a) * math.cos(e) * squash[2])) * r * k
        return V(c) + q
    return grid_surface(f, 12, 7, closed_u=True, cap=False)


# 1: a cabbage that froze where it stood
l = [shell_ball((0.02, 0.30, 0), 0.28, (1, 0.9, 1), 3, 7)]
for i in range(9):
    a = i * 2.4 + uni(-0.25, 0.25)
    l.append(leaf((math.cos(a) * 0.12, 0.10 + 0.02 * i, math.sin(a) * 0.12), a, uni(0.72, 1.02), uni(0.46, 0.66), uni(0.25, 0.55), uni(0.35, 0.62), uni(0.3, 0.7), tip=0.03))
finish("Plant_1", merge(l), "leaf", 60)

# 2: a kale stalk picked bare, a few leaves hanging
l = [stem((0, -0.15, 0), (0.12, 1.55, 0.05), 0.085, 0.05, 0.07, 6, 6)]
for i in range(8):
    a, y = i * 2.4 + uni(-0.3, 0.3), 0.55 + i * 0.13
    l.append(leaf((0.10 * y / 1.6, y, 0.03), a, uni(0.5, 0.78), uni(0.24, 0.40), uni(0.12, 0.34), uni(0.9, 1.35), uni(0.4, 0.9), tip=0.03, ragged=0.24))
for i in range(5):                                                                     # the scars of leaves already gone
    a, y = i * 2.1, 0.18 + i * 0.09
    l.append(stem((0.02, y, 0), (math.cos(a) * 0.17, y + 0.07, math.sin(a) * 0.17), 0.03, 0.018, 0, 1, 4))
finish("Plant_2", merge(l), "leaf", 60)

# 3: onions left in the ground: the tops fallen over
l = [cyl((0.0, -0.05, 0.0), (0, 0.3, 0), [(0, 0.05), (0.10, 0.17), (0.19, 0.15), (0.28, 0.05)], 9)]
for i in range(9):                                                                     # most of them the way the wind went
    a = (0.4 + uni(-0.75, 0.75)) if i < 6 else uni(0, math.tau)
    d, n, side = flat_dir(a), uni(0.7, 1.2), flat_dir(a + 1.57) * uni(-0.22, 0.22)
    h = uni(0.22, 0.46)
    l.append(tube([V((0, 0.14, 0)), d * 0.07 * n + U * h, d * 0.28 * n + U * (h + 0.02) + side * 0.3, d * 0.52 * n + U * h * 0.42 + side * 0.8, d * 0.80 * n + U * 0.05 + side * 1.3, d * 1.10 * n + U * 0.03 + side],
                  [0.040, 0.038, 0.034, 0.030, 0.024, 0.006], 4))
finish("Plant_3", merge(l), "leaf", 50)

# 4: gone to seed and dried standing
l = []
for i in range(6):
    a = i * 1.05 + uni(-0.3, 0.3)
    top = flat_dir(a) * uni(0.18, 0.62) + U * uni(1.05, 1.95)
    foot = flat_dir(a) * 0.06 - U * 0.1
    l.append(stem(foot, top, 0.032, 0.018, 0.05, 4, 4))
    for k in range(6):
        t = 0.62 + k * 0.075
        p = foot.lerp(top, t)
        b = k * 2.4 + i
        l.append(rock(p + V((math.cos(b) * 0.075, 0.03, math.sin(b) * 0.075)), uni(0.035, 0.06), (1, 1.5, 1), 1, 0.2))
    if i % 2 == 0:
        l.append(leaf(foot.lerp(top, 0.3), a + 1, 0.5, 0.18, 0.12, 1.3, 0.5, 4, tip=0.03))
finish("Plant_4", merge(l), "stalk", 50)

# 5: turnip leaves flat on the ground round the shoulder of the root
l = [cyl((0, -0.2, 0), (0, 0.3, 0), [(0, 0.10), (0.18, 0.24), (0.34, 0.21), (0.44, 0.07)], 10)]
for i in range(8):
    a = i * 0.8 + uni(-0.3, 0.3)
    l.append(leaf((math.cos(a) * 0.05, 0.22, math.sin(a) * 0.05), a, uni(0.8, 1.15), uni(0.26, 0.42), uni(0.3, 0.55), uni(0.45, 0.65), uni(0.2, 0.7), 6, 0.42, tip=0.03, ragged=0.3))
finish("Plant_5", merge(l), "leaf", 60)

# bean poles: four sticks tied at the top, the vine dead on them
w, vn = [], []
apex = V((0.05, 5.0, 0.0))
for i in range(4):
    a = i * math.pi / 2 + 0.6
    foot = flat_dir(a) * 1.15 - U * 0.35
    d = (apex - foot).normalized()
    end = apex + d * uni(0.45, 0.95)
    w.append(stem(foot, end, 0.062, 0.042, 0.045, 7, 6))
    L = (apex - foot).length
    pts, turns = [], uni(2.6, 3.4)
    side = d.cross(U).normalized()
    oth = d.cross(side)
    n = 26
    for k in range(n + 1):
        t = k / n
        q = t * turns * math.tau
        r = 0.10 + 0.05 * noise.noise(V((t * 5, i, 0)))
        pts.append(foot + d * (0.4 + t * L * uni(0.80, 0.82)) + side * math.cos(q) * r + oth * math.sin(q) * r)
    vn.append(tube(pts, [0.026 - 0.012 * k / n for k in range(n + 1)], 4))
    for k in range(3, n, 3):
        vn.append(leaf(pts[k], uni(0, math.tau), uni(0.28, 0.46), uni(0.18, 0.30), uni(-0.02, 0.12), uni(0.9, 1.6), uni(0.4, 1.0), 4, 0.25))
        if k % 2:
            p = pts[k] + flat_dir(uni(0, 6)) * 0.08                                   # a pod left hanging
            vn.append(tube([p, p + V((0.02, -0.16, 0)), p + V((0.05, -0.34, 0.01)), p + V((0.05, -0.44, 0.02))], [0.012, 0.034, 0.030, 0.006], 4))
finish("Beans_Wood", merge(w), "wood", 50)
finish("Beans_Vine", merge(vn), "leaf", 60)
finish("Beans_Rope", coil(apex + V((0, -0.03, 0)), (0, 1, 0), 0.17, 0.20, 4, 0.03, 5, 12), "rope", 60)

# --- the scarecrow -----------------------------------------------------------------------------------------------------
finish("Scarecrow_Wood", each(merge([timber((0.05, -0.8, 0), (-0.04, 6.95, 0.02), 0.34, 0.30, 0.26, 0.24, up=(0, 0, 1), bev=0.07, n=10, worn=0.05),
                                     timber((-2.75, 5.02, 0.16), (2.75, 5.20, 0.16), 0.24, 0.22, 0.20, 0.18, up=(0, 1, 0), bev=0.06, n=9, worn=0.05)])), "wood", 40)
BARX = lambda x: 5.02 + (x + 2.75) / 5.5 * 0.18


def coat(u, v):
    """v 0 the neck, 1 the hem; torn, tied in at the waist, hanging in folds"""
    a = u * math.tau
    prof = ((0.0, 5.72, 0.30, 0.27), (0.10, 5.58, 0.62, 0.36), (0.20, 5.36, 1.02, 0.44), (0.30, 5.0, 1.04, 0.52), (0.45, 4.45, 0.92, 0.56), (0.60, 3.92, 0.72, 0.48), (0.66, 3.74, 0.70, 0.46), (0.80, 3.15, 0.95, 0.66), (1.0, 2.35, 1.22, 0.88))
    for (t0, y0, x0, z0), (t1, y1, x1, z1) in zip(prof, prof[1:]):
        if v <= t1 + 1e-6:
            k = (v - t0) / (t1 - t0)
            k = k * k * (3 - 2 * k)
            y, w, d = y0 + (y1 - y0) * k, x0 + (x1 - x0) * k, z0 + (z1 - z0) * k
            break
    fold = 0.0 if v < 0.25 else (0.035 + 0.13 * max(0, (v - 0.6) / 0.4)) * math.sin(a * 7 + noise.noise(V((math.cos(a), v * 2, math.sin(a)))) * 3)
    fold += noise.noise(V((math.cos(a) * 1.8, v * 5, math.sin(a) * 1.8))) * 0.10
    c, s = math.cos(a), math.sin(a)
    p = V((c * (w + fold), y, s * (d + fold)))
    if v > 0.97:
        p.y += abs(math.sin(a * 9.5 + 1.3 * math.sin(a * 3))) * 0.55 - 0.18 + noise.noise(V((c * 3, 7, s * 3))) * 0.3
    if 0.05 < v < 0.35:                                                                # shoulders lie along the bar
        p.y -= abs(c) ** 3 * 0.16
    return p


bm = thicken(grid_surface(coat, 44, 20, closed_u=True, cap=False), 0.05)
sl = []
for s in (-1, 1):
    pts = [0.72, 1.0, 1.35, 1.7, 2.05, 2.32]
    rr = [0.44, 0.40, 0.36, 0.35, 0.38, 0.43]

    def sleeve(u, v, s=s):
        i = v * (len(pts) - 1)
        k = min(int(i), len(pts) - 2)
        fr = i - k
        x, r = pts[k] + (pts[k + 1] - pts[k]) * fr, rr[k] + (rr[k + 1] - rr[k]) * fr
        a = u * math.tau
        r += 0.035 * math.sin(x * 9 + math.sin(a) * 2) + noise.noise(V((x * 2, math.cos(a), math.sin(a) + s * 5))) * 0.09
        sag = 1.0 if math.sin(a) > 0 else 1.55                                         # the cloth hangs from the bar
        if v > 0.97:
            x += 0.12 * math.sin(a * 5) + 0.10 * noise.noise(V((math.cos(a) * 2, math.sin(a) * 2, s)))
        return V((s * x, BARX(s * x) + 0.10 + math.sin(a) * r * 0.72 * sag, 0.10 + math.cos(a) * r * 0.80))
    sl.append(thicken(grid_surface(sleeve, 14, 9, closed_u=True, cap=False), 0.04))
pocket = grid_surface(lambda u, v: coat((0.75 + 0.045 + (u - 0.5) * 0.115) % 1, 0.70 + v * 0.13) + V((0, 0, -0.055)), 5, 4)
patch = grid_surface(lambda u, v: coat((0.75 - 0.075 + (u - 0.5) * 0.10) % 1, 0.33 + v * 0.13) + V((0, 0, -0.05)), 5, 4)
finish("Scarecrow_Coat", merge([bm] + sl + [thicken(pocket, 0.05), thicken(patch, 0.04)]), "coat", 50)


def head(u, v):
    a, y = u * math.tau, v
    prof = ((0.0, 0.40), (0.10, 0.30), (0.17, 0.21), (0.26, 0.46), (0.42, 0.66), (0.62, 0.70), (0.80, 0.56), (0.93, 0.28), (1.0, 0.02))
    for (t0, r0), (t1, r1) in zip(prof, prof[1:]):
        if y <= t1 + 1e-6:
            k = (y - t0) / (t1 - t0)
            r = r0 + (r1 - r0) * (k * k * (3 - 2 * k))
            break
    c, s = math.cos(a), math.sin(a)
    r *= 1 + noise.noise(V((c * 1.2, y * 3, s * 1.2 + 4))) * 0.22
    r += (0.05 * math.sin(a * 9) if y < 0.3 else 0.018 * math.sin(a * 6 + y * 4))
    if y < 0.05:
        r += 0.06 * math.sin(a * 5)
    return V((-0.05 + c * r * 0.95 + (y - 0.3) * 0.10, 5.62 + y * 1.55, s * r * 0.92 - 0.05 * (y - 0.3)))


finish("Scarecrow_Head", grid_surface(head, 26, 20, closed_u=True, cap=False), "sack", 60)


def on_face(x, y):
    """a point just outside the sack, seen from the front"""
    best = min((head(0.75 + k / 400, y) for k in range(-60, 61)), key=lambda p: abs(p.x - x))
    return best + V((0, 0, -0.012))


th = []                                                                               # no face: a sack, sewn up the front with a farm hand's stitches
seam = [on_face(0.05 + 0.035 * math.sin(k * 0.7), 0.30 + k * 0.036) for k in range(17)]
th.append(tube(seam, [0.015] * 17, 4))
for k in range(1, 16):
    y, x, w = 0.30 + k * 0.036, 0.05 + 0.035 * math.sin(k * 0.7), uni(0.06, 0.10)
    th.append(tube([on_face(x - w, y - 0.012), on_face(x, y) + V((0, 0, -0.022)), on_face(x + w, y + 0.014)], [0.012, 0.018, 0.012], 4))
finish("Scarecrow_Thread", merge(th), "ink", 60)


def tuft(c, d, n, length, spread, r=0.022):
    """stalks out of a cuff, a collar, a split seam"""
    c, d = V(c), V(d).normalized()
    u = d.cross(U if abs(d.y) < 0.9 else V((1, 0, 0))).normalized()
    v = d.cross(u)
    out = []
    for _ in range(n):
        q = u * uni(-1, 1) * spread + v * uni(-1, 1) * spread
        k = length * uni(0.55, 1.15)
        e = c + q * 0.5 + d * k + q * 1.1 + V((0, -0.22 * k * k, 0))
        out.append(tube([c + q * 0.45 - d * 0.15, c + q * 0.8 + d * k * 0.55, e], [r, r * 0.9, r * 0.6], 3))
    return out


st = tuft((-2.25, BARX(-2.25) + 0.05, 0.10), (-1, -0.15, 0), 34, 0.75, 0.24) + tuft((2.25, BARX(2.25) + 0.05, 0.10), (1, -0.25, 0), 34, 0.75, 0.24)
for k in range(12):
    a = k / 12 * math.tau
    st += tuft((math.cos(a) * 0.24, 5.66, math.sin(a) * 0.22), (math.cos(a), 0.05, math.sin(a)), 4, 0.42, 0.07)
for k in range(9):
    a = k / 9 * math.tau + 0.2
    st += tuft((math.cos(a) * 0.6, 2.75, math.sin(a) * 0.42), (math.cos(a) * 0.3, -1, math.sin(a) * 0.3), 5, 0.75, 0.12)
st += tuft((0.30, 4.32, -0.50), (0.2, -0.2, -1), 9, 0.32, 0.10)                       # a seam has gone
finish("Scarecrow_Straw", merge(st), "straw", 60)


def hat(u, v):
    a = u * math.tau
    c, s = math.cos(a), math.sin(a)
    prof = ((0.0, 0.0, 0.60), (0.12, 0.28, 0.58), (0.26, 0.50, 0.46), (0.42, 0.63, 0.17), (0.50, 0.66, 0.08), (0.58, 0.88, 0.02), (0.80, 1.18, -0.05), (1.0, 1.50, -0.18))
    for (t0, r0, y0), (t1, r1, y1) in zip(prof, prof[1:]):
        if v <= t1 + 1e-6:
            k = (v - t0) / (t1 - t0)
            r, y = r0 + (r1 - r0) * k, y0 + (y1 - y0) * k
            break
    if v > 0.5:
        k = (v - 0.5) / 0.5
        y += -0.30 * k * k * (0.5 + 0.5 * c) + 0.10 * k * math.sin(a * 3 + 1) + 0.05 * k * noise.noise(V((c * 3, s * 3, 0)))
        r *= 1 + (0.05 * math.sin(a * 13) + 0.06 * noise.noise(V((c * 5, s * 5, 2)))) * (v > 0.97)
    y += 0.012 * math.sin(v * 80)                                                      # the plait goes round and round
    q = V((c * r, y, s * r))
    q = Matrix.Rotation(math.radians(-9), 3, "Z") @ (Matrix.Rotation(math.radians(8), 3, "X") @ q)
    return q + V((-0.02, 6.78, -0.04))


finish("Scarecrow_Hat", thicken(grid_surface(hat, 30, 30, closed_u=True, cap=False), 0.05), "straw", 50)
finish("Scarecrow_Rope", each(merge([coil((0.0, 3.80, 0), (0, 1, 0), 1.0, 0.14, 2, 0.045, 5, 24, (0.74, 0.50), hint=(1, 0, 0)), coil((-0.05, 5.90, 0), (0, 1, 0), 0.24, 0.10, 3, 0.032, 5, 14),
                                     tube([V((0.30, 3.80, -0.47)), V((0.34, 3.5, -0.56)), V((0.31, 3.1, -0.62)), V((0.36, 2.8, -0.70))], [0.045, 0.042, 0.04, 0.06], 5)])), "rope", 60)

# ======================================================================================================================
# WHAT LIES ON THE GROUND
# ======================================================================================================================
for i, (n, w, d) in enumerate(((34, 0.95, 0.95), (30, 1.3, 0.7), (26, 0.7, 0.7)), 1):
    l = []
    for k in range(n):
        a, L = uni(0, math.pi), uni(0.5, 1.45)
        c = V((random.gauss(0, w * 0.45), 0.025 + 0.10 * abs(random.gauss(0, 0.5)) * (1 - k / n * 0.4), random.gauss(0, d * 0.45)))
        e = flat_dir(a) * L / 2
        t = uni(-0.05, 0.05)
        r = uni(0.018, 0.028)
        mid = c + flat_dir(a + 1.57) * uni(-0.10, 0.10) + U * uni(0, 0.03)
        pts = [c - e, mid, c + e] if k % 2 else [c - e, c + e]
        pts = [V((p.x, max(r * 0.6, p.y + (t if j else -t)), p.z)) for j, p in enumerate(pts)]
        l.append(tube(pts, [r] * len(pts), 3))
    finish(f"Straw_{i}", merge(l), "straw", 60)


def bone(pts, rad, seg=8):
    return tube([V(p) for p in pts], rad, seg)


b = [bone([(0.03, 0.10, -0.62), (0.01, 0.10, -0.42), (-0.015, 0.105, 0), (0.0, 0.10, 0.42), (0.02, 0.10, 0.60)], [0.115, 0.075, 0.062, 0.078, 0.13]),
     rock((-0.055, 0.105, 0.68), 0.115, (1, 0.9, 1.05), 2, 0.12), rock((0.095, 0.10, 0.68), 0.115, (0.95, 0.9, 1.05), 2, 0.12),       # the knee end
     rock((0.15, 0.12, -0.70), 0.115, (1, 1, 1), 2, 0.05), bone([(0.02, 0.10, -0.58), (0.09, 0.11, -0.66), (0.15, 0.12, -0.70)], [0.08, 0.07, 0.07], 7),   # the ball of the hip
     rock((-0.06, 0.10, -0.66), 0.095, (0.9, 0.9, 1.3), 2, 0.15)]
finish("Bone_1", each(merge(b)), "bone", 60)
pts, rad = [], []
for k in range(13):
    a = -0.25 + k / 12 * 2.15
    pts.append(V((math.cos(a) * 0.62 - 0.35, 0.045 + 0.16 * math.sin(k / 12 * math.pi), math.sin(a) * 0.62 - 0.32)))
    rad.append(0.050 + 0.016 * math.cos(k / 12 * math.pi * 2) - 0.012 * k / 12)
b = tube(pts, rad, 7)
finish("Bone_2", each(merge([b, rock(pts[0], 0.075, (1, 0.8, 1), 1, 0.15)])), "bone", 60)
b = [bone([(0, 0.075, -0.66), (0.012, 0.072, -0.4), (0.02, 0.07, 0.05), (0, 0.072, 0.45), (-0.005, 0.075, 0.62)], [0.105, 0.058, 0.046, 0.052, 0.075]),
     bone([(0.13, 0.05, -0.55), (0.155, 0.045, 0), (0.095, 0.05, 0.60)], [0.040, 0.026, 0.042], 6),
     rock((0.0, 0.08, -0.69), 0.115, (1.15, 0.75, 0.7), 2, 0.12), rock((0.01, 0.075, 0.67), 0.085, (1.1, 0.8, 0.8), 2, 0.12)]
finish("Bone_3", each(merge(b)), "bone", 60)


for i, (n, sq) in enumerate(((17, (1, 0.8, 1.1)), (20, (1.1, 0.75, 0.95)), (18, (0.9, 0.95, 1))), 1):
    finish(f"Ore_{i}", chunk(0.5, n, 40 + i, sq), "stone", 24)
random.seed(77)
for i in (1, 2):
    w, d, h = ((7.6, 5.0, 2.15), (7.0, 4.4, 1.75))[i - 1]
    finish(f"Spoil_{i}", each(merge([heap(w, d, h, 20 + i, 48, 17)] + lumps(w * 1.0, d * 1.02, 26, 0.12, 0.34) + onto(w, d, h, 70))), "earth", 24)


def lime(u, v):
    a, r = u * math.tau, v
    c, s = math.cos(a), math.sin(a)
    e = 1 + noise.noise(V((c * 1.6, s * 1.6, 3))) * 0.45 + noise.noise(V((c * 5, s * 5, 3))) * 0.22
    y = 0.11 * (1 - r ** 2) + noise.noise(V((c * r * 4, s * r * 4, 0))) * 0.05 * (1 - r)
    return V((c * r * e * 1.0, y if r < 0.97 else -0.06, s * r * e * 1.6))


finish("Lime", grid_surface(lime, 30, 8, closed_u=True, cap=False), "lime", 60)

# ======================================================================================================================
# THE BARN: a truss of hay
# ======================================================================================================================
TX, TY, TZ = 1.8, 1.05, 1.1


def hay(u, v):
    a, e = u * math.tau, (v - 0.5) * math.pi
    ca, sa, ce, se = math.cos(a), math.sin(a), math.cos(e), math.sin(e)
    d = V((ca * ce, se, sa * ce))
    p = 7.0
    k = (abs(d.x) ** p + abs(d.y) ** p + abs(d.z) ** p) ** (-1 / p)
    q = V((d.x * k * TX, d.y * k * TY, d.z * k * TZ))
    n = noise.noise(V((q.x * 1.1, q.y * 1.4, q.z * 1.4))) * 0.11 + noise.noise(V((q.x * 1.6, q.y * 7, q.z * 5))) * 0.07 + noise.noise(q * 6) * 0.05
    for bx in (-0.92, 0.92):                                                          # the cord bites in
        n -= 0.11 * math.exp(-((q.x - bx) / 0.12) ** 2)
    return q + d * n + V((0, TY, 0))


h = [grid_surface(hay, 40, 22, closed_u=True, cap=False)]
for _ in range(120):
    p = hay(uni(0, 1), 0.5 + uni(-0.45, 0.45))
    o = V((p.x * uni(-0.2, 0.6), (p.y - TY) * 1.2, p.z)).normalized()
    a = V((uni(-1, 1), uni(-0.35, 0.35), uni(-1, 1)))
    a = (a - o * a.dot(o)).normalized()
    L = uni(0.35, 0.8)
    q = [p - o * 0.05 - a * L * 0.5, p + o * uni(0.02, 0.07), p + o * uni(0.04, 0.26) + a * L * 0.5]
    q = [V((k.x, max(k.y, 0.02), k.z)) for k in q]
    h.append(tube(q, [0.022, 0.02, 0.012], 3))
finish("Truss_Hay", merge(h), "straw", 60)
rp = []
for bx in (-0.92, 0.92):
    pts = []
    n = 28
    for k in range(n):
        a = k / n * math.tau
        d = V((0, math.sin(a), math.cos(a)))
        p = 7.0
        q = (abs(d.y) ** p + abs(d.z) ** p) ** (-1 / p)
        pts.append(V((bx + 0.03 * math.sin(a * 2), TY + d.y * q * TY * 0.99, d.z * q * TZ * 0.99)))
    rp.append(tube(pts + pts[:2], [0.042] * (n + 2), 5))
    rp.append(rock((bx, 2 * TY + 0.02, 0.25), 0.10, (1, 0.8, 1), 1, 0.2))
    rp += [tube([V((bx, 2.12, 0.25)), V((bx + s * 0.16, 2.18, 0.30)), V((bx + s * 0.34, 2.10, 0.38))], [0.034, 0.032, 0.04], 5) for s in (-1, 1)]
finish("Truss_Rope", merge(rp), "rope", 60)

# ======================================================================================================================
# THE YARD: a barrow, a pair of bellows
# ======================================================================================================================
AX = V((0, 0.92, -2.45))
W = [hoop(AX, 0.68, 0.88, 0.12, 30, 0.02), cyl(AX - V((0.27, 0, 0)), AX + V((0.27, 0, 0)), [(0, 0.13), (0.06, 0.17), (0.27, 0.21), (0.48, 0.17), (0.54, 0.13)], 12)]
for k in range(8):
    a = k / 8 * math.tau + 0.2
    d = V((0, math.sin(a), math.cos(a)))
    W.append(timber(AX + d * 0.16, AX + d * 0.72, 0.11, 0.13, 0.09, 0.11, up=(1, 0, 0), bev=0.025, n=2, worn=0.01))
shy = lambda z: 0.92 + (z + 2.45) / 5.45 * 1.12
shx = lambda z: 0.44 + (z + 2.45) / 5.45 * 0.62
for s in (-1, 1):
    W.append(timber((s * shx(-2.72), shy(-2.72), -2.72), (s * shx(2.3), shy(2.3), 2.3), 0.22, 0.27, 0.19, 0.20, bev=0.045, n=8, worn=0.018))
    W.append(cyl((s * shx(2.25), shy(2.25), 2.25), (s * shx(3.05), shy(3.05), 3.05), [(0, 0.095), (0.1, 0.082), (0.6, 0.075), (0.76, 0.085), (0.81, 0.06)], 9))        # the grip, worn round
    W.append(timber((s * (shx(1.45) + 0.02), shy(1.45) + 0.05, 1.45), (s * (shx(1.45) + 0.16), 0.0, 1.62), 0.19, 0.17, 0.15, 0.15, up=(0, 0, 1), bev=0.035, n=4, worn=0.015))
W.append(timber((-shx(1.5) - 0.02, 0.62, 1.545), (shx(1.5) + 0.02, 0.62, 1.545), 0.13, 0.13, bev=0.03, n=4, worn=0.012))
for z in (-1.32, 0.05, 1.42):
    W.append(timber((-shx(z) - 0.06, shy(z) + 0.14, z), (shx(z) + 0.06, shy(z) + 0.14, z), 0.16, 0.11, bev=0.03, n=4, worn=0.012))
for k in range(4):
    f = (k - 1.5) / 1.5
    W.append(timber((f * 0.44, shy(-1.48) + 0.24, -1.48), (f * 0.66, shy(1.56) + 0.24, 1.56), 0.32, 0.075, 0.435, 0.075, bev=0.018, n=6, worn=0.014))
for s in (-1, 1):
    lean = V((s * 0.36, 1, 0)).normalized()
    for k in range(2):                                                                # the sides: two boards, leaning out
        o = lean * (0.24 + k * 0.43)
        a = V((s * (shx(-1.42) + 0.08), shy(-1.42) + 0.22, -1.42)) + o
        b = V((s * (shx(1.52) + 0.08), shy(1.52) + 0.22, 1.52)) + o
        W.append(timber(a, b, 0.075, 0.40, up=lean, bev=0.018, n=6, worn=0.016))
    for z in (-1.05, 1.10):                                                           # and the stakes that hold them
        p = V((s * (shx(z) + 0.14), shy(z) - 0.08, z))
        W.append(timber(p, p + lean * 1.22, 0.10, 0.15, up=(0, 0, 1), bev=0.025, n=3, worn=0.012))
for k in range(3):                                                                    # the board that keeps the load off the wheel
    y = 0.42 + k * 0.40
    z = -1.46 - y * 0.26
    half = 0.62 + 0.34 * (y - 0.22)
    W.append(timber((-half, shy(-1.4) + y, z), (half, shy(-1.4) + y, z), 0.075, 0.38, up=(0, 1, -0.26), bev=0.018, n=4, worn=0.016))
y, z = 0.42, 1.58
W.append(timber((-1.05, shy(1.5) + y, z), (1.05, shy(1.5) + y, z), 0.075, 0.38, up=(0, 1, 0.1), bev=0.018, n=4, worn=0.016))
finish("Barrow_Wood", each(merge(W)), "oak", 34)
I = [hoop(AX, 0.865, 0.915, 0.115, 34), cyl(AX - V((0.62, 0, 0)), AX + V((0.62, 0, 0)), [(0, 0.05), (0.02, 0.065), (1.22, 0.065), (1.24, 0.05)], 8)]
for s in (-1, 1):
    x = shx(-2.45)
    I += [hoop(AX + V((s * 0.23, 0, 0)), 0.175, 0.215, 0.035, 14), timber((s * (x + 0.13), shy(-2.72) + 0.02, -2.72), (s * (x + 0.16), shy(-2.1) + 0.02, -2.1), 0.03, 0.22, bev=0.008, n=1, worn=0)]
    for z in (-1.05, 1.10):
        p = V((s * (shx(z) + 0.14), shy(z) - 0.08, z)) + V((s * 0.36, 1, 0)).normalized() * 0.72
        I.append(peg(p + V((s * 0.05, 0, 0)), (s, -0.36, 0), 0.045, 0.04))
finish("Barrow_Iron", each(merge(I)), "iron", 50)


def pear(t):
    """half-width of the bellows' board: t 0 the nozzle, 1 the round end"""
    t = max(0.0, min(1.0, t))
    return 0.24 + 0.86 * math.sin(math.pi * min(1, t ** 0.9 * 0.62)) ** 1.25 * (1 if t < 0.72 else math.sqrt(max(0.02, 1 - ((t - 0.72) / 0.30) ** 2)))


def outline(n=11, k=1.0):
    s = [(pear(i / n) * k, -2.0 + 4.0 * i / n) for i in range(n + 1)]
    return [(x, z) for x, z in s] + [(-x, z) for x, z in reversed(s)]


HINGE = V((0, 0.30, -2.0))
tilt = math.radians(15)


def lifted(p, a):
    """turned up about the hinge by the nozzle"""
    q = V(p) - HINGE
    c, s = math.cos(a), math.sin(a)
    return HINGE + V((q.x, q.y * c + q.z * s, -q.y * s + q.z * c))


BASE = 2.0


def board(a, y):
    """one of the two boards, turned up by a about the hinge, with its battens"""
    b = prism(outline(), 0, 0.17, 0.04, 0.0)                                          # (x, z) drawn in the plate's own plane, then laid down
    out = [transform(b, lambda p: lifted((p.x, y + p.z, p.y), a) + U * BASE)]
    for z in (-0.6, 0.75):
        q = lifted((0, y + (0.21 if a else -0.05), z), a)
        d = V((pear((z + 2) / 4) * 0.86, 0, 0))
        out.append(timber(q - d + U * BASE, q + d + U * BASE, 0.20, 0.10, bev=0.025, n=3, worn=0.01))
    return out


wood = board(0.0, 0.0)
wood.append(timber((0, BASE + 0.16, -2.55), (0, BASE + 0.16, -1.75), 0.50, 0.46, 0.56, 0.50, bev=0.09, n=2, worn=0.01))                                                   # the block the nozzle goes into
for z in (-1.45, 1.35):                                                               # the trestle
    for s in (-1, 1):
        wood.append(timber((s * 0.55, BASE - 0.02, z), (s * 0.86, 0, z + (0.12 if z > 0 else -0.12)), 0.21, 0.21, bev=0.04, n=4, worn=0.016))
    wood.append(timber((-0.80, 0.55, z), (0.80, 0.55, z), 0.13, 0.16, bev=0.03, n=3, worn=0.012))
    wood.append(timber((-0.72, BASE - 0.10, z), (0.72, BASE - 0.10, z), 0.20, 0.16, bev=0.03, n=3, worn=0.012))
wood.append(timber((0, 0.55, -1.45), (0, 0.55, 1.35), 0.13, 0.15, up=(0, 1, 0), bev=0.03, n=4, worn=0.012))
finish("Bellows_Wood", each(merge(wood)), "oak", 34)
top = board(tilt, 0.30)                                                               # what goes up and down: it is built at the top of its breath
h0 = lifted((0, 0.55, 1.75), tilt) + U * BASE
top.append(timber(h0 - V((0, 0.12, 0.9)), h0 + V((0, 0.95, 2.1)), 0.17, 0.17, 0.12, 0.12, up=(0, 1, 0), bev=0.04, n=6, worn=0.02))          # the pole
finish("Bellows_Top", each(merge(top)), "oak", 34)
FOLDS = 4


def bag(u, v):
    out = outline(19)
    i = u * len(out)
    k = int(i) % len(out)
    fr = i - int(i)
    x0, z0 = out[k]
    x1, z1 = out[(k + 1) % len(out)]
    x, z = x0 + (x1 - x0) * fr, z0 + (z1 - z0) * fr
    pleat = 0.5 - 0.5 * math.cos(v * math.tau * FOLDS)                                # out between the ribs, in at them
    wide = min(1.0, (z + 2.2) / 2.6)
    k = 0.985 + (0.11 * pleat - 0.05) * wide + 0.02 * noise.noise(V((x * 3, z * 3, v * 4)))
    lo, hi = V((x * k, 0.10, z * k)), lifted((x * k, 0.38, z * k), tilt)
    return lo.lerp(hi, v) + U * BASE


for i in range(FOLDS):                                                                # each fold on its own: they close one into the other
    finish(f"Bellows_Fold_{i + 1}", grid_surface(lambda u, v, i=i: bag(u, (i + v) / FOLDS), 60, 6, closed_u=True, cap=False), "leather", 60)
finish("Bellows_Iron", cyl((0, BASE + 0.16, -2.45), (0, BASE - 0.02, -3.75), [(0, 0.24), (0.10, 0.25), (0.14, 0.19), (0.7, 0.13), (1.28, 0.095), (1.31, 0.07)], 12), "iron", 50)
I = []
for z in (-0.6, 0.75):
    for s in (-1, 1):
        I.append(peg(lifted((s * pear((z + 2) / 4) * 0.7, 0.55, z), tilt) + U * BASE, (0, 1, -0.2), 0.055, 0.05))
for k in range(26):                                                                   # the tacks that hold the leather
    x, z = outline(12)[k]
    q = lifted((x * 1.0, 0.385, z), tilt) + U * BASE
    d = V((x, 0, z * 0.6 + 0.2)).normalized()
    I.append(peg(q - d * 0.01, d, 0.035, 0.03))
finish("Bellows_Tacks", each(merge(I)), "iron", 50)

# ======================================================================================================================
# THE CHAPEL
# ======================================================================================================================
def octagon(x, z, r, y0, y1, r1=None):
    r1 = r1 or r
    return cyl((x, y0, z), (x, y1, z), [(0, r), (y1 - y0, r1)], 8, math.pi / 8)


TL = math.radians(27)
desk = lambda p: V((p[0], 3.98 + p[1] * math.cos(TL) + p[2] * math.sin(TL), p[2] * math.cos(TL) - p[1] * math.sin(TL)))     # p: across, off the board, up the board
L = [timber((-1.05, 0.14, 0), (1.05, 0.14, 0), 0.34, 0.28, bev=0.05, n=4, worn=0.012), timber((0, 0.14, -1.05), (0, 0.14, 1.05), 0.34, 0.27, bev=0.05, n=4, worn=0.012),
     cyl((0, 0.2, 0), (0, 3.55, 0), [(0, 0.30), (0.12, 0.30), (0.22, 0.20), (0.34, 0.24), (0.44, 0.165), (1.45, 0.155), (1.55, 0.21), (1.66, 0.21), (1.76, 0.155), (2.75, 0.15), (2.86, 0.22), (2.98, 0.27), (3.10, 0.30), (3.35, 0.30)], 8, math.pi / 8)]
for k in range(4):                                                                    # braces from the foot to the post
    d = flat_dir(k * math.pi / 2)
    L.append(timber(d * 0.86 + U * 0.24, d * 0.10 + U * 1.02, 0.12, 0.16, bev=0.03, n=3, worn=0.01))
for s in (-1, 1):                                                                     # the box under the board
    L.append(transform(prism([(-0.72, 3.50), (0.66, 3.50), (0.70, 4.20), (-0.74, 3.58)], -0.05, 0.05, 0.02), lambda p, s=s: V((s * 0.96 + p.z, p.y, p.x))))
L.append(timber((-1.0, 3.50, 0), (1.0, 3.50, 0), 1.34, 0.08, bev=0.02, n=3, worn=0.008))
for k in range(2):
    y = -0.40 + k * 0.82
    L.append(timber(desk((-1.16, 0, y)), desk((1.16, 0, y)), 0.80, 0.10, up=(0, math.cos(TL), -math.sin(TL)), bev=0.025, n=5, worn=0.010))
L.append(timber(desk((-1.16, 0.10, -0.78)), desk((1.16, 0.10, -0.78)), 0.11, 0.24, up=(0, math.cos(TL), -math.sin(TL)), bev=0.03, n=4, worn=0.008))
finish("Lectern_Wood", each(merge(L)), "oak", 34)


def leafpage(s, off=0.0, inset=0.0):
    """one side of an open book: s -1 the left, 1 the right; the paper climbs out of the fold and lies down"""
    def f(u, v):
        x = 0.03 + (0.90 - inset - 0.03) * u
        lift = 0.13 * math.sin(math.pi * min(1, (x / 0.90) ** 0.55)) * (1 - 0.35 * x) + 0.075 * (1 - x / 0.90) ** 0.5 + 0.055
        return desk((s * x, lift + off, (v - 0.5) * (1.24 - 2 * inset) + 0.0))
    return f


P = []
for s in (-1, 1):
    f = leafpage(s)

    def solid(u, v, f=f, s=s):
        """the top, the fore-edge down to the cover and back under"""
        if u <= 0.8:
            return f(u / 0.8, v)
        e = f(1.0, v)
        t = desk((s * 0.90, 0.045, (v - 0.5) * 1.24))
        return e.lerp(t, (u - 0.8) / 0.2)
    P.append(grid_surface(solid, 14, 4))
    for v0 in (0, 1):                                                                 # head and tail of the block
        P.append(grid_surface(lambda u, v, v0=v0, f=f, s=s: f(u, v0).lerp(desk((s * (0.03 + 0.87 * u), 0.045, (v0 - 0.5) * 1.24)), v), 10, 1))
bm = merge(P)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
finish("Tome_Pages", bm, "page", 40)
C = [timber(desk((s * 0.02, 0.035, 0)), desk((s * 0.97, 0.035, 0)), 1.36, 0.055, up=(0, math.cos(TL), -math.sin(TL)), bev=0.018, n=2, worn=0) for s in (-1, 1)]
C.append(tube([desk((0.02, 0.17, 0.62)), desk((0.02, 0.17, 0.2)), desk((0.025, 0.17, -0.3)), desk((0.03, 0.16, -0.66)), desk((0.05, 0.25, -0.80)), desk((0.06, 0.02, -0.92)), desk((0.07, -0.10, -0.98)) + V((0, -0.35, -0.02))], [0.026] * 7, 4))     # the ribbon
finish("Tome_Cover", each(merge(C)), "leather", 34)
K = []
random.seed(501)
for s in (-1, 1):
    f = leafpage(s, 0.004)
    for col in range(2):
        for k in range(12):
            if s == -1 and col == 0 and k < 3:
                continue                                                              # room for the big letter
            v = 0.10 + k * 0.069
            u0, u1 = (0.13 + col * 0.42), (0.13 + col * 0.42) + 0.33 * (uni(0.55, 1) if k in (4, 11) else uni(0.94, 1))
            K.append(grid_surface(lambda u, w, u0=u0, u1=u1, v=v, f=f: f(u0 + (u1 - u0) * u, 1 - v - 0.028 * w * (0.7 + 0.5 * noise.noise(V((u * 40, v * 9, s))))), 8, 1))
f = leafpage(-1, 0.004)
ini = lambda a, b: f(a, b)
K.append(grid_surface(lambda u, w: ini(0.88 - 0.02 - 0.26 * u, 0.93 - 0.16 * w), 3, 1))
bm = merge(K)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
for g in bm.faces:
    if R(g.normal).y < 0:
        g.normal_flip()
finish("Tome_Ink", bm, "ink", 60, False)

VC = [timber((0, 0.03, -0.33), (0, 0.03, 0.33), 0.92, 0.055, bev=0.015, n=2, worn=0.004), timber((0, 0.29, -0.33), (0, 0.29, 0.33), 0.92, 0.055, bev=0.015, n=2, worn=0.004),
      timber((-0.445, 0.16, -0.33), (-0.445, 0.16, 0.33), 0.06, 0.28, bev=0.02, n=2, worn=0.004)]
for z in (-0.22, 0.0, 0.22):
    VC.append(timber((-0.48, 0.05, z), (-0.48, 0.27, z), 0.05, 0.05, up=(0, 0, 1), bev=0.015, n=1, worn=0))
finish("Volume_Cover", each(merge(VC)), "leather", 34)
finish("Volume_Pages", box((0.0, 0.16, 0), (0.84, 0.215, 0.60)), "page", 34, False)

FP = [(0, 1.32), (0.26, 1.34), (0.30, 1.22), (0.52, 1.20), (0.60, 1.02), (0.74, 0.80), (0.90, 0.66), (1.9, 0.60), (2.05, 0.72), (2.14, 0.74), (2.24, 0.66), (2.44, 0.92), (2.78, 1.36), (2.90, 1.50), (3.70, 1.55), (3.78, 1.62), (3.98, 1.62), (4.06, 1.55),
      (4.06, 1.27), (4.0, 1.22), (3.3, 1.12), (3.05, 0.8)]
rows = []
bm = bmesh.new()
for y, r in FP:
    rows.append([bm.verts.new(B(V((math.cos((k + 0.5) / 8 * math.tau) * r + noise.noise(V((k, y, 1))) * 0.012, y + noise.noise(V((k * 2.0, y * 3, 5))) * 0.012, math.sin((k + 0.5) / 8 * math.tau) * r)))) for k in range(8)])
for a, b in zip(rows, rows[1:]):
    for k in range(8):
        bm.faces.new((a[k], a[(k + 1) % 8], b[(k + 1) % 8], b[k]))
bm.faces.new(rows[-1])
stone = [bm]
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
for g in bm.faces:                                                                    # open below: every face away from the middle of the wall
    pass
for k in range(8):                                                                    # a cross on every other face, a plain shield between
    a = k / 8 * math.tau + math.tau / 8
    m = Matrix.Rotation(-(a - math.pi / 2) + math.pi, 3, "Y")
    d = 1.53 * math.cos(math.pi / 8)
    if k % 2 == 0:
        ps = [prism([(-0.055, 3.0), (0.055, 3.0), (0.055, 3.62), (-0.055, 3.62)], -0.05, 0.05, 0.012), prism([(-0.24, 3.30), (0.24, 3.30), (0.24, 3.41), (-0.24, 3.41)], -0.05, 0.05, 0.012)]
    else:
        ps = [prism([(-0.22, 3.60), (-0.22, 3.25), (0, 3.0), (0.22, 3.25), (0.22, 3.60)], -0.045, 0.05, 0.02)]
    for q in ps:
        stone.append(transform(q, lambda p, m=m, d=d: m @ V((p.x, p.y, p.z - d + 0.01))))
finish("Font_Stone", merge(stone), "stone", 30)
finish("Font_Water", cyl((0, 3.55, 0), (0, 3.60, 0), [(0, 1.12), (0.05, 1.12)], 16), "water", 30)
B0 = [transform(prism([(math.cos((k + 0.5) / 8 * math.tau) * 1.6, math.sin((k + 0.5) / 8 * math.tau) * 1.6) for k in range(8)], 0, 0.14, 0.03), lambda p: V((p.x, p.z, p.y)))]
for x in (-0.82, 0.0, 0.82):
    r = math.sqrt(1.5 ** 2 - x * x) * 0.95
    B0.append(timber((x, 0.19, -r), (x, 0.19, r), 0.22, 0.10, bev=0.025, n=4, worn=0.01))
B0.append(cyl((0, 0.2, 0), (0, 0.62, 0), [(0, 0.12), (0.14, 0.09), (0.22, 0.16), (0.32, 0.17), (0.42, 0.06)], 10))
finish("Lid_Wood", each(merge(B0)), "oak", 34)


def candle(name, h, r, seed, drips=6, pool=0.0, base=0.0):
    """wax that has burnt a while: a hollow top, runs down the side, a skirt where they stopped"""
    s = V((seed * 3.3, seed, 0))
    ang = [(uni(0, math.tau), uni(0.25, 0.95), uni(0.016, 0.03)) for _ in range(drips)]
    prof = [(0.0, r + pool), (0.02, r + pool * 0.95), (0.05, r + pool * 0.35), (0.09, r * 1.04), (0.3, r), (0.5, r), (0.7, r * 0.99), (0.88, r * 0.985), (0.97, r * 0.97), (1.0, r * 0.86), (0.985, r * 0.62), (0.955, r * 0.30), (0.95, 0.0)]

    def f(u, v):
        i = v * (len(prof) - 1)
        k = min(int(round(i)), len(prof) - 1)
        y, q = prof[k]
        a = u * math.tau
        if q > r * 0.8:
            for d, low, wide in ang:
                dd = abs((a - d + math.pi) % math.tau - math.pi)
                if y > 1 - low:
                    q += wide * math.exp(-(dd / 0.26) ** 2) * (1.5 if y < 1 - low + 0.12 else 1)
        rim = 0.03 * noise.noise(V((math.cos(a), math.sin(a), 2)) + s) if y > 0.96 else 0
        if y < 0.06:
            q *= 1 + noise.noise(V((math.cos(a) * 1.5, math.sin(a) * 1.5, 7)) + s) * 0.5 * (pool > 0)
        return V((math.cos(a) * q, base + y * h + rim, math.sin(a) * q))
    finish(name + "_Wax", grid_surface(f, 18, len(prof) - 1, closed_u=True, cap=False), "wax", 60)
    finish(name + "_Wick", tube([V((0, base + h * 0.95 - 0.01, 0)), V((0.005, base + h + 0.02, 0)), V((0.02, base + h + 0.075, 0.01))], [0.016, 0.014, 0.012], 5), "ink", 60)


candle("Candle_1", 1.0, 0.155, 1, 7, 0.10)
candle("Candle_2", 0.52, 0.175, 2, 8, 0.16)
candle("Candle_3", 0.86, 0.125, 3, 5, 0.0, 0.76)
finish("Stick_Iron", cyl((0, 0, 0), (0, 0.95, 0), [(0, 0.30), (0.035, 0.31), (0.06, 0.27), (0.11, 0.13), (0.20, 0.07), (0.30, 0.055), (0.36, 0.105), (0.42, 0.105), (0.48, 0.055), (0.62, 0.06), (0.68, 0.16), (0.72, 0.21), (0.76, 0.215), (0.765, 0.14), (0.77, 0.03)], 14), "iron", 34)


def flame(u, v):
    a = u * math.tau
    r = 0.085 * math.sin(math.pi * v ** 0.62) ** 0.9 * (1 - 0.35 * v) + 0.002
    return V((math.cos(a) * r + 0.03 * v * v, v * 0.40, math.sin(a) * r))


finish("Flame", grid_surface(flame, 10, 9, closed_u=True, cap=False), "flame", 60)

# ======================================================================================================================
# THE BLOOMERY
# ======================================================================================================================
FR = [(-0.4, 3.25), (0.0, 3.2), (0.9, 3.08), (2.0, 2.92), (3.5, 2.62), (5.0, 2.28), (6.5, 1.98), (7.7, 1.76), (8.35, 1.70), (8.6, 1.60), (8.62, 1.42), (8.4, 1.22), (7.6, 1.12), (7.3, 1.0)]


def fr(y):
    for (y0, r0), (y1, r1) in zip(FR[:9], FR[1:9]):
        if y <= y1:
            return r0 + (r1 - r0) * (y - y0) / (y1 - y0)
    return FR[8][1]


AW, AH = 0.98, 0.95


def clay(u, v):
    a = u * math.tau                                                                  # 0 toward -Z, the mouth
    # more rows low down, where the mouth is
    if v < 0.42:
        y, r = -0.4 + v / 0.42 * 2.9, None
    elif v < 0.86:
        y, r = 2.5 + (v - 0.42) / 0.44 * 5.85, None
    else:
        i = (v - 0.86) / 0.14 * 5
        k = min(int(i), 4)
        (y0, r0), (y1, r1) = FR[8 + k], FR[9 + k]
        y, r = y0 + (y1 - y0) * (i - k), r0 + (r1 - r0) * (i - k)
    rr = fr(y) if r is None else r
    c, s = math.cos(a), math.sin(a)
    q = V((s * 2.2, y * 0.9, c * 2.2))
    lump = noise.noise(q) * 0.16 + noise.noise(q * 2.7) * 0.10 + 0.045 * math.sin(y * 5.2 + noise.noise(q * 0.7) * 3)                                           # laid in rolls, smoothed by hand
    crack = noise.noise(V((s * 3.1, y * 0.55, c * 3.1)) + V((4, 4, 4)))
    lump -= 0.20 * math.exp(-(crack / 0.035) ** 2) * (1 if y > 0.6 else 0)
    rr += lump * (1 if r is None else 0.5)
    x = s * rr
    if c > 0 and y < 2.6:
        top = AH + math.sqrt(max(0, AW * AW - x * x))
        d = min(AW - abs(x), top - y)
        k = max(0.0, min(1.0, (d + 0.10) / 0.20))
        rr -= k * 1.25 / max(0.5, c)
        x = s * rr
    return V((x, y, -c * rr))


finish("Furnace_Clay", grid_surface(clay, 110, 52, closed_u=True, cap=False), "clay", 50)
S = []
n = 9
for k in range(n):                                                                    # the arch of the mouth
    a0, a1 = math.pi * k / n + 0.02, math.pi * (k + 1) / n - 0.02
    pts = [(math.cos(t) * r, AH + math.sin(t) * r) for r, t in ((AW - 0.02, a0), (AW + uni(0.36, 0.52), a0 + 0.02), (AW + uni(0.36, 0.52), a1 - 0.02), (AW - 0.02, a1))]
    S.append(prism(pts, -3.30 + uni(-0.05, 0.05), -2.60, 0.05, 0.015))
for s in (-1, 1):
    for k, (y0, y1) in enumerate(((-0.35, 0.42), (0.46, 0.93))):
        S.append(prism([(s * (AW - 0.02), y0), (s * (AW + uni(0.42, 0.6)), y0), (s * (AW + uni(0.42, 0.56)), y1), (s * (AW - 0.02), y1)], -3.36, -2.6, 0.05, 0.02))
for k in range(17):                                                                   # field stones round the foot
    a = 0.62 + (math.tau - 1.24) * k / 16
    r = uni(0.36, 0.60)
    S.append(rock((math.sin(a) * (3.2 + uni(-0.05, 0.14)), r * 0.28, -math.cos(a) * (3.2 + uni(-0.05, 0.14))), r, (1.1, uni(0.65, 0.9), 0.9), 2, 0.28))
finish("Furnace_Stone", each(merge(S)), "stone", 34)
finish("Furnace_Band", each(merge([coil((0, y, 0), (0, 1, 0), fr(y) + 0.06, 0.24, 3, 0.055, 5, 34) for y in (3.3, 5.6, 7.5)])), "rope", 60)          # withies, so that it does not burst
E = []
random.seed(88)
for _ in range(34):
    x, z = uni(-0.8, 0.8), uni(-2.55, -1.95)
    E.append(rock((x, 0.12 + uni(0, 0.55) * (1 - abs(x)) + (z + 2.55) * 0.5, z), uni(0.12, 0.24), (1, 0.8, 1), 1, 0.5))
for _ in range(26):
    a, r = uni(0, math.tau), uni(0, 0.95)
    E.append(rock((math.cos(a) * r, 7.72 + uni(0, 0.2), math.sin(a) * r), uni(0.14, 0.27), (1, 0.8, 1), 1, 0.5))
finish("Furnace_Ember", each(merge(E)), "ember", 34)


def slag(u, v):
    """what ran out of the mouth and set: lobes, one over the other"""
    a, r = u * math.tau, v
    c, s = math.cos(a), math.sin(a)
    e = 1 + 0.28 * noise.noise(V((c * 1.5, s * 1.5, 1))) + 0.14 * math.sin(a * 5 + 1)
    x, z = c * r * e * 1.35, s * r * e * 2.3
    y = 0.36 * (1 - r ** 2.4) + 0.06 * math.sin(r * 16 + noise.noise(V((x, z, 0))) * 3) * (1 - r) + noise.noise(V((x * 2.2, z * 2.2, 4))) * 0.12 * (1 - r)
    return V((x, y if r < 0.97 else -0.08, z - 4.2))


SL = [grid_surface(slag, 34, 12, closed_u=True, cap=False)]
for _ in range(11):
    a = uni(0, math.tau)
    SL.append(rock((math.cos(a) * uni(1.2, 2.3), 0.10, -4.4 + math.sin(a) * uni(1.6, 2.7)), uni(0.16, 0.36), (1, 0.6, uni(0.8, 1.2)), 2, 0.5))
finish("Furnace_Slag", merge(SL), "slag", 50)

markers("Garth", M["marker"])
tris = {}
for ob in made:
    ob.data.calc_loop_triangles()
    tris[ob.name] = len(ob.data.loop_triangles)
print(" ".join(f"{k}:{v}" for k, v in tris.items()))
print("TOTAL", sum(tris.values()), "MAX", max(tris.values()))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "garth.glb"), export_format="GLB", export_apply=True, export_animations=False)

# ----------------------------------------------------------------------------------------------------------------------
# the sheets
# ----------------------------------------------------------------------------------------------------------------------
photograph = sheets(OUT, ("Garth_M0", "Garth_MX", "Garth_MY"))


def show(name, *a, **k):
    if len(argv) < 2 or name in argv[1].split(","):                                   # a second argument names the sheets wanted
        photograph(name, *a, **k)


row = lambda z, *n: [(k, (x, 0, z), t) for k, x, t in n]
G = [("Bed_A", (0, 0, 0), 0)]
random.seed(5)
for ix in range(6):
    for iz in range(5):
        x, z = -3.5 + ix * 1.4 + uni(-0.1, 0.1), -3.2 + iz * 1.6 + uni(-0.15, 0.15)
        G.append((f"Plant_{(ix * 2 + iz * 3) % 5 + 1}" if uni(0, 1) < 0.85 else "Plant_1", (x, ridge(x, z, 9, 8, 1) - 0.04, z), uni(0, 360)))
show("garden", G + [("Beans", (-6.4, 0, 1.0), 0), ("Scarecrow", (7.2, 0, 0.5), 0), ("Barrow", (12.0, 0, -0.5), 35)], (3, 6.5, -14), (2.6, 2.6, 0), lens=26)
show("plants", [(f"Plant_{k}", (-3.4 + 1.7 * (k - 1), 0, 0), 20) for k in range(1, 6)], (0, 2.2, -7.5), (0, 0.6, 0), lens=36)
show("scarecrow", [("Scarecrow", (0, 0, 0), 0)], (3.0, 5.6, -10.5), (0, 4.6, 0), (900, 1100), lens=42)
show("ground", [("Straw_1", (-6, 0, 0), 0), ("Straw_2", (-3.6, 0, 0), 0), ("Straw_3", (-1.4, 0, 0), 0), ("Bone_1", (0.3, 0, 0), 30), ("Bone_2", (1.7, 0, 0), 0), ("Bone_3", (3.0, 0, 0), -30),
                ("Ore_1", (4.4, 0, 0), 0), ("Ore_2", (5.6, 0, 0), 0), ("Ore_3", (6.8, 0, 0), 0), ("Truss", (-4.5, 0, 4.2), 15), ("Spoil_1", (3.0, 0, 6.5), 0), ("Lime", (-0.8, 0, 3.4), 0)], (0, 5.0, -8.5), (0.2, 0.6, 1.6), lens=28)
show("yard", [("Barrow", (-3.6, 0, 0), 150), ("Bellows", (3.6, 0, 0), 60)], (0, 5.4, -10), (0, 1.5, 0), lens=34)
show("chapel", [("Lectern", (-4.6, 0, 0), 35), ("Tome", (-4.6, 0, 0), 35), ("Font", (0, 0, 0), 0), ("Lid", (2.6, 0, -0.6), 20), ("Volume", (3.0, 0, -2.6), 20), ("Candle_1", (4.4, 0, -1.6), 0), ("Candle_2", (5.3, 0, -1.6), 0),
                ("Stick", (6.2, 0, -1.6), 0), ("Candle_3", (6.2, 0, -1.6), 0), ("Flame", (4.4, 1.03, -1.6), 0), ("Flame", (6.2, 1.66, -1.6), 0)], (0.4, 5.8, -10), (0.4, 2.0, 0), lens=30)
show("tome", [("Lectern", (0, 0, 0), 0), ("Tome", (0, 0, 0), 0)], (0.6, 6.6, -3.2), (0, 4.1, 0), (1100, 850), lens=38)
show("bloomery", [("Furnace", (0, 0, 0), 0), ("Bellows", (5.3, 0, 1.6), 65)], (-5, 6.0, -15), (0.8, 3.8, 0), (1300, 1000), lens=34)
print("DONE", len(made))
